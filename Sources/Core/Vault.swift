import CZstd
import CryptoKit
import Foundation

/// A portable backup of one rollout. Does not contain a profile or reinsert threads into the index.
enum Vault {
    private static let magic = Data("CMVAULT1".utf8)
    static let maxBytes = 16 * GiB
    private static let chunk = 65536
    private static let overhead = crypto_secretstream_xchacha20poly1305_abytes()

    static func archiveBytes(_ length: Int64) -> Int64 {
        precondition(length > 0 && length <= maxBytes)
        let blocks = length / Int64(chunk) + 1  // First block includes a format byte.
        let prefix = magic.count + 16 + crypto_secretstream_xchacha20poly1305_headerbytes()
        return Int64(prefix) + 1 + length + blocks * Int64(overhead)
    }

    static func checkArchive(_ url: URL, password: String) throws {
        _ = try verify(url, password: password)
    }

    private static func key(_ password: String, _ salt: Data) throws -> SymmetricKey {
        guard sodium_init() >= 0, password.count >= 12 && password.utf8.count <= 1024 else {
            throw ReadFailure.archive
        }
        var bytes = [UInt8](repeating: 0, count: 32)
        let code = password.withCString { pass in
            salt.withUnsafeBytes { s in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2), pass, password.utf8.count,
                    s.bindMemory(to: UInt8.self).baseAddress, s.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    600_000, &bytes, 32)
            }
        }
        guard code == kCCSuccess else { throw ReadFailure.archive }
        return SymmetricKey(data: bytes)
    }

    static func validateDestination(_ url: URL, extension suffix: String, home: String) throws {
        let path = url.path
        guard url.isFileURL, url.pathExtension == suffix, absolutePath(path),
            !path.utf8.contains(0), canonicalParent(url)
        else { throw ReadFailure.unsafe }
        let parts = url.pathComponents.map { $0.lowercased() }
        guard !parts.contains(".codex"), !parts.contains(".git"), !parts.contains("library"),
            !parts.contains("codex-runtimes"), !parts.contains(where: { $0.hasSuffix(".app") })
        else { throw ReadFailure.unsafe }
    }

    private static func writeNew(_ url: URL, body: (FileHandle) throws -> Void) throws {
        let temp = url.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).partial")
        let fd = open(temp.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW_ANY, 0o600)
        guard fd >= 0 else { throw ReadFailure.write }
        let output = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var published = false
        defer { if !published { unlink(temp.path) } }
        try body(output)
        try output.synchronize()
        try output.close()
        guard renamex_np(temp.path, url.path, UInt32(RENAME_EXCL)) == 0 else { throw ReadFailure.write }
        published = true
    }

    static func save(_ file: SessionFile, to url: URL, password: String, home: String = NSHomeDirectory()) throws {
        try validateDestination(url, extension: "cmvault", home: home)
        let input = try file.openSession(home: home)
        guard input.identity.size <= maxBytes && input.identity.size > 0 else { throw ReadFailure.limit }
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let secret = try key(password, salt)
        var header = [UInt8](repeating: 0, count: crypto_secretstream_xchacha20poly1305_headerbytes())
        var state = crypto_secretstream_xchacha20poly1305_state()
        defer { sodium_memzero(&state, MemoryLayout.size(ofValue: state)) }
        let code = secret.withUnsafeBytes { raw in
            crypto_secretstream_xchacha20poly1305_init_push(
                &state, &header, raw.bindMemory(to: UInt8.self).baseAddress!)
        }
        guard code == 0 else { throw ReadFailure.archive }
        let prefix = magic + salt + Data(header)
        var hash = SHA256()
        try writeNew(url) { output in
            try output.write(contentsOf: prefix)
            var left = input.identity.size
            var first = true
            repeat {
                try autoreleasepool {
                    var data = Data()
                    if first {
                        data.append(file.compressed ? 1 : 0)
                        first = false
                    }
                    let wanted = Int(min(left, Int64(chunk - data.count)))
                    guard let block = try input.handle.read(upToCount: wanted), block.count == wanted else {
                        throw ReadFailure.changed
                    }
                    hash.update(data: block)
                    left -= Int64(wanted)
                    data.append(block)
                    var out = [UInt8](repeating: 0, count: data.count + overhead)
                    let tag =
                        left == 0
                        ? crypto_secretstream_xchacha20poly1305_tag_final()
                        : crypto_secretstream_xchacha20poly1305_tag_message()
                    let code = data.withUnsafeBytes { raw in
                        crypto_secretstream_xchacha20poly1305_push(
                            &state, &out, nil, raw.bindMemory(to: UInt8.self).baseAddress, UInt64(raw.count), nil,
                            0, tag)
                    }
                    guard code == 0 else { throw ReadFailure.archive }
                    try output.write(contentsOf: out)
                }
            } while left > 0
            try input.check()
        }
        let (compressed, verified) = try verify(url, password: password)
        guard hash.finalize() == verified, compressed == file.compressed else { throw ReadFailure.write }
    }

    private final class Stream {
        let file: LocalInput
        var state = crypto_secretstream_xchacha20poly1305_state()
        var left: Int64
        var compressed = false
        var first = true
        init(_ url: URL, _ password: String) throws {
            guard url.pathExtension == "cmvault" else { throw ReadFailure.archive }
            file = try LocalInput(url.path)
            let count = 24 + crypto_secretstream_xchacha20poly1305_headerbytes()
            left = file.identity.size - Int64(count)
            guard left > overhead, left <= maxBytes + (maxBytes / Int64(chunk) + 1) * Int64(overhead) + 1,
                let prefix = try file.handle.read(upToCount: count), prefix.count == count,
                prefix.starts(with: magic)
            else { throw ReadFailure.archive }
            let secret = try key(password, prefix.subdata(in: 8..<24))
            let header = Array(prefix.dropFirst(24))
            guard
                secret.withUnsafeBytes({ raw in
                    crypto_secretstream_xchacha20poly1305_init_pull(
                        &state, header, raw.bindMemory(to: UInt8.self).baseAddress!)
                }) == 0
            else { throw ReadFailure.archive }
        }
        deinit { sodium_memzero(&state, MemoryLayout.size(ofValue: state)) }
        func next() throws -> Data? {
            if left == 0 {
                try file.check()
                return nil
            }
            let count = min(Int(left), chunk + overhead)
            guard count > overhead, let block = try file.handle.read(upToCount: count), block.count == count else {
                throw ReadFailure.archive
            }
            left -= Int64(count)
            var tag: UInt8 = 0
            var data = [UInt8](repeating: 0, count: count - overhead)
            let code = block.withUnsafeBytes { raw in
                crypto_secretstream_xchacha20poly1305_pull(
                    &state, &data, nil, &tag, raw.bindMemory(to: UInt8.self).baseAddress, UInt64(count), nil, 0)
            }
            let expected =
                left == 0
                ? crypto_secretstream_xchacha20poly1305_tag_final()
                : crypto_secretstream_xchacha20poly1305_tag_message()
            guard code == 0 && tag == expected else { throw ReadFailure.archive }
            if first {
                guard data.count > 1 && data[0] < 2 else { throw ReadFailure.archive }
                compressed = data[0] == 1
                first = false
                return Data(data.dropFirst())
            }
            return Data(data)
        }
    }

    private static func verify(_ url: URL, password: String, output: FileHandle? = nil) throws -> (
        Bool, SHA256.Digest
    ) {
        let stream = try Stream(url, password)
        var digest = SHA256()
        while let block = try autoreleasepool(invoking: { try stream.next() }) {
            try output?.write(contentsOf: block)
            digest.update(data: block)
        }
        return (stream.compressed, digest.finalize())
    }

    static func preview(_ url: URL, password: String) throws -> Reading {
        let stream = try Stream(url, password)
        var initial = try stream.next()
        let result = try Reading.decode(compressed: stream.compressed) {
            if let first = initial {
                initial = nil
                return first
            }
            return try stream.next()
        }
        while try autoreleasepool(invoking: { try stream.next() != nil }) {}
        return result
    }
    static func extract(_ url: URL, password: String, to folder: URL, home: String = NSHomeDirectory()) throws
        -> URL
    {
        let (compressed, digest) = try verify(url, password: password)
        let name = "session-\(UUID().uuidString).jsonl" + (compressed ? ".zst" : "")
        let path = folder.appendingPathComponent(name)
        try validateDestination(path, extension: compressed ? "zst" : "jsonl", home: home)
        try writeNew(path) { output in
            let (same, verified) = try verify(url, password: password, output: output)
            guard same == compressed, verified == digest else { throw ReadFailure.changed }
        }
        let file = try LocalInput(path.path)
        var hash = SHA256()
        while let block = try autoreleasepool(invoking: { try file.handle.read(upToCount: chunk) }), !block.isEmpty
        { hash.update(data: block) }
        guard hash.finalize() == digest else { throw ReadFailure.write }
        return path
    }
}
