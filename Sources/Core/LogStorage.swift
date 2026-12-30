import Compression
import CryptoKit
import Foundation

struct LogItem: Identifiable {
    let relative: String
    let identity: Identity
    var id: String { relative }
    var bytes: Int64 { identity.size }
    var date: Date { Date(timeIntervalSince1970: Double(identity.seconds)) }
    var day: String { String(relative.prefix(10)) }
}
struct LogChange {
    let output: LogItem
    let beforeBlocks: Int64
    let afterBlocks: Int64
}

enum StorageIssue: String, LocalizedError {
    case space = "No se pudo confirmar espacio suficiente para escribir una copia segura."
    case busy =
        "Hay procesos de ChatGPT o Codex, o no se puede comprobar su estado. Espera hasta que termines tu trabajo."
    case existing = "Ya hay un archivo en destino. No se reemplazó."
    case corrupt = "No se pudo verificar la copia. Conserva ambos archivos."
    case saving = "El registro no reduce suficientes bytes o bloques. Se conserva el original."
    var errorDescription: String? { rawValue }
}

struct LogStorage {
    let home: String
    var source: String { home + "/Library/Logs/com.openai.codex" }
    var store: String { home + "/Library/Application Support/CodexMonitor/Logs" }
    static let cap = 16 * 1024 * 1024
    init(home: String = NSHomeDirectory()) { self.home = home }

    static func valid(_ path: String) -> Bool {
        path.range(
            of: #"^[0-9]{4}/[0-9]{2}/[0-9]{2}/codex-desktop-[a-zA-Z0-9_-]{1,180}\.log\z"#,
            options: .regularExpression) != nil
    }
    static func candidate(_ relative: String, _ info: stat, now: Date = Date()) -> LogItem? {
        guard valid(relative), info.st_size <= cap, info.st_size >= 131072, info.st_nlink == 1,
            info.st_uid == getuid(),
            info.st_mode & S_IFMT == S_IFREG,
            Double(info.st_mtimespec.tv_sec) < now.timeIntervalSince1970 - 7 * 86400
        else { return nil }
        return LogItem(relative: relative, identity: Identity(info))
    }
    private func folder(_ path: String, create: Bool) throws {
        let url = URL(fileURLWithPath: path)
        guard absolutePath(path), canonicalParent(url) else { throw ReadFailure.unsafe }
        if create {
            try FileManager.default.createDirectory(
                atPath: path, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
        let dir = open(path, O_DIRECTORY | O_RDONLY | O_NOFOLLOW_ANY)
        guard dir >= 0 else { throw ReadFailure.unsafe }
        defer { close(dir) }
        var info = stat()
        guard fstat(dir, &info) == 0, info.st_uid == getuid(), info.st_mode & 0o022 == 0 else {
            throw ReadFailure.unsafe
        }
    }
    func saved() -> [LogItem] {
        guard (try? folder(store, create: false)) != nil,
            let entries = try? FileManager.default.contentsOfDirectory(atPath: store)
        else { return [] }
        return entries.compactMap { name in
            guard name.hasSuffix(".lzfse") else { return nil }
            let relative = name.dropLast(6).replacingOccurrences(of: "~", with: "/")
            var info = stat()
            guard Self.valid(relative), lstat(store + "/" + name, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
                info.st_nlink == 1
            else { return nil }
            return LogItem(relative: relative, identity: Identity(info))
        }.sorted { $0.id < $1.id }
    }
    private func checkIdle() throws {
        #if TESTING
            if home != NSHomeDirectory(), home.hasPrefix("/private/tmp/") { return }
        #endif
        guard processes()?.isEmpty == true else { throw StorageIssue.busy }
    }
    private static func compress(_ data: Data) throws -> Data {
        let packed = Data(SHA256.hash(data: data)) + (try (data as NSData).compressed(using: .lzfse) as Data)
        guard packed.count + 65536 < data.count else { throw StorageIssue.saving }
        guard try expand(packed) == data else { throw StorageIssue.corrupt }
        return packed
    }

    /// Simulation never opens the destination for writing. Busy clients may continue working.
    func preview(_ item: LogItem) throws -> Int64 {
        guard Self.valid(item.relative) else { throw ReadFailure.unsafe }
        let path = source + "/" + item.relative
        try folder((path as NSString).deletingLastPathComponent, create: false)
        let input = try LocalInput(path, expected: item.identity)
        var info = stat()
        guard fstat(input.handle.fileDescriptor, &info) == 0,
            Self.candidate(item.relative, info) != nil
        else { throw ReadFailure.changed }
        let result = try Self.compress(input.bytes(limit: Self.cap))
        try input.check()
        return Int64(result.count)
    }

    /// Operate on a single old diagnostic log. Only retire its source after re-reading and comparing both files.
    @discardableResult
    func change(_ item: LogItem, restore: Bool) throws -> LogChange {
        try checkIdle()
        guard Self.valid(item.relative) else { throw ReadFailure.unsafe }
        let original = source + "/" + item.relative
        let archive = store + "/" + item.relative.replacingOccurrences(of: "/", with: "~") + ".lzfse"
        let from = restore ? archive : original
        let to = restore ? original : archive
        try folder((from as NSString).deletingLastPathComponent, create: false)
        let input = try LocalInput(from, expected: item.identity)
        var info = stat()
        guard fstat(input.handle.fileDescriptor, &info) == 0,
            flock(input.handle.fileDescriptor, LOCK_EX | LOCK_NB) == 0
        else { throw StorageIssue.busy }
        if !restore && Self.candidate(item.relative, info) == nil { throw ReadFailure.unsafe }
        let sourceBytes = try input.bytes(limit: Self.cap)
        let result = try restore ? Self.expand(sourceBytes) : Self.compress(sourceBytes)
        let parent = (to as NSString).deletingLastPathComponent
        try folder(parent, create: true)
        guard
            let capacity = try URL(fileURLWithPath: parent).resourceValues(forKeys: [.volumeAvailableCapacityKey])
                .volumeAvailableCapacity,
            capacity >= result.count + 16 * 1024 * 1024
        else { throw StorageIssue.space }
        let temp = parent + "/." + UUID().uuidString + ".partial"
        let fd = open(temp, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW_ANY, 0o600)
        guard fd >= 0 else { throw ReadFailure.write }
        var published = false
        defer { if !published { unlink(temp) } }
        let output = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        try output.write(contentsOf: result)
        var stamp = [info.st_atimespec, info.st_mtimespec]
        guard futimens(fd, &stamp) == 0 else { throw ReadFailure.write }
        try output.synchronize()
        try output.close()
        let saved = try LocalInput(temp)
        guard try saved.bytes(limit: Self.cap) == result else { throw StorageIssue.corrupt }
        var written = stat()
        guard fstat(saved.handle.fileDescriptor, &written) == 0 else { throw ReadFailure.write }
        let before = Int64(info.st_blocks) * 512
        let after = Int64(written.st_blocks) * 512
        guard restore || after < before else { throw StorageIssue.saving }
        try checkIdle()
        try input.check()
        try saved.check()
        guard renamex_np(temp, to, UInt32(RENAME_EXCL)) == 0 else {
            if errno == EEXIST { throw StorageIssue.existing }
            throw ReadFailure.write
        }
        published = true
        let final = try LocalInput(to, expected: saved.identity)
        guard try final.bytes(limit: Self.cap) == result else { throw StorageIssue.corrupt }
        try checkIdle()
        try input.check()
        try input.handle.seek(toOffset: 0)
        guard try input.bytes(limit: Self.cap) == sourceBytes else { throw ReadFailure.changed }
        try final.check()
        try input.check()
        guard unlink(from) == 0 else { throw ReadFailure.write }
        return LogChange(
            output: LogItem(relative: item.relative, identity: final.identity),
            beforeBlocks: before, afterBlocks: after)
    }
    private static func expand(_ data: Data) throws -> Data {
        var dest = Data(count: cap + 1)
        guard data.count > 32 else { throw StorageIssue.corrupt }
        let count = dest.withUnsafeMutableBytes { output in
            data.dropFirst(32).withUnsafeBytes { input in
                guard let dst = output.bindMemory(to: UInt8.self).baseAddress,
                    let src = input.bindMemory(to: UInt8.self).baseAddress
                else { return 0 }
                return compression_decode_buffer(dst, output.count, src, input.count, nil, COMPRESSION_LZFSE)
            }
        }
        guard count >= 131072, count <= cap else { throw StorageIssue.corrupt }
        guard Data(SHA256.hash(data: dest.prefix(count))) == data.prefix(32) else { throw StorageIssue.corrupt }
        return dest.prefix(count)
    }
}
