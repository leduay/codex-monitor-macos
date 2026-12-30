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
enum StorageIssue: String, LocalizedError {
    case busy =
        "Hay procesos de ChatGPT o Codex, o no se puede comprobar su estado. Espera hasta que termines tu trabajo."
    case existing = "Ya hay un archivo en destino. No se reemplazó."
    case corrupt = "No se pudo verificar la copia. Conserva ambos archivos."
    case saving = "El ahorro sería inferior a 64 KiB. Se conserva el registro original."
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
    /// Operate on a single old diagnostic log. Only retire its source after re-reading and comparing both files.
    func change(_ item: LogItem, restore: Bool) throws {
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
        let result: Data
        if restore {
            result = try Self.expand(sourceBytes)
        } else {
            result =
                Data(SHA256.hash(data: sourceBytes))
                + (try (sourceBytes as NSData).compressed(using: .lzfse) as Data)
        }
        if !restore {
            guard result.count + 65536 < sourceBytes.count else { throw StorageIssue.saving }
            guard try Self.expand(result) == sourceBytes else { throw StorageIssue.corrupt }
        }
        try folder((to as NSString).deletingLastPathComponent, create: true)
        let fd = open(to, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW_ANY, 0o600)
        guard fd >= 0 else { throw StorageIssue.existing }
        let output = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        try output.write(contentsOf: result)
        var stamp = [info.st_atimespec, info.st_mtimespec]
        guard futimens(fd, &stamp) == 0 else { throw ReadFailure.write }
        try output.synchronize()
        try output.close()
        let saved = try LocalInput(to)
        guard try saved.bytes(limit: Self.cap) == result else { throw StorageIssue.corrupt }
        try checkIdle()
        try input.check()
        try saved.check()
        guard unlink(from) == 0 else { throw ReadFailure.write }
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
