import CZstd
import Foundation

enum ReadFailure: String, LocalizedError {
    case changed = "El archivo cambió o tiene enlaces. Actualiza la medición y vuelve a intentarlo."
    case unsafe = "Este archivo queda fuera del área permitida."
    case limit = "El archivo supera el límite de memoria de esta operación."
    case corrupt =
        "El archivo está incompleto o usa una variante de compresión no compatible. Conserva el original."
    case cancelled = "Lectura cancelada."
    case archive = "No se pudo abrir la copia. Comprueba la contraseña y la integridad del archivo."
    case write = "No se pudo guardar la copia. Elige una ubicación nueva con espacio disponible."
    var errorDescription: String? { rawValue }
}

struct Identity: Equatable {
    let device: dev_t
    let inode: ino_t
    let size: Int64
    let seconds: Int
    let nanos: Int
    init(_ s: stat) {
        device = s.st_dev
        inode = s.st_ino
        size = s.st_size
        seconds = s.st_mtimespec.tv_sec
        nanos = s.st_mtimespec.tv_nsec
    }
}

struct LocalInput {
    let handle: FileHandle
    let identity: Identity
    let path: String
    init(_ path: String, expected: Identity? = nil) throws {
        guard !path.utf8.contains(0) else { throw ReadFailure.unsafe }
        let fd = open(path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW_ANY | O_NONBLOCK)
        guard fd >= 0 else { throw ReadFailure.changed }
        handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        self.path = path
        var s = stat()
        guard fstat(fd, &s) == 0, s.st_mode & S_IFMT == S_IFREG, s.st_nlink == 1, s.st_uid == getuid() else {
            throw ReadFailure.changed
        }
        identity = Identity(s)
        if let expected, identity != expected { throw ReadFailure.changed }
    }

    func check() throws {
        var s = stat()
        guard lstat(path, &s) == 0, Identity(s) == identity, s.st_nlink == 1 else { throw ReadFailure.changed }
    }

    func bytes(limit: Int) throws -> Data {
        guard identity.size <= limit else { throw ReadFailure.limit }
        let data = try handle.read(upToCount: Int(identity.size) + 1) ?? Data()
        guard data.count == identity.size else { throw ReadFailure.changed }
        try check()
        return data
    }
}

extension SessionFile {
    var compressed: Bool { path.hasSuffix(".jsonl.zst") }
    var shortID: String {
        let name = URL(fileURLWithPath: path).lastPathComponent.components(separatedBy: ".jsonl")[0]
        return String(name.suffix(8))
    }
    func openSession(home: String = NSHomeDirectory()) throws -> LocalInput {
        let base = home + "/.codex/" + (archived ? "archived_sessions/" : "sessions/")
        guard path.hasPrefix(base), absolutePath(path),
            path.hasSuffix(".jsonl") || compressed
        else { throw ReadFailure.unsafe }
        return try LocalInput(path, expected: identity)
    }
}

struct Excerpt: Identifiable {
    let id: Int
    let user: Bool
    let text: String
}
struct Reading {
    var expanded: Int64 = 0
    var rows = 0
    var skipped = 0
    var messages = 0
    var calls = 0
    var excerpts: [Excerpt] = []
    var partial = false
    private var line = Data()
    private var discard = false

    private mutating func finishLine() {
        defer {
            line.removeAll(keepingCapacity: true)
            discard = false
        }
        if discard {
            skipped += 1
            return
        }
        guard !line.isEmpty else { return }
        guard let item = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else {
            skipped += 1
            return
        }
        rows += 1
        guard item["type"] as? String == "response_item", let payload = item["payload"] as? [String: Any] else {
            return
        }
        let type = payload["type"] as? String
        if type == "function_call" || type == "custom_tool_call" { calls += 1 }
        guard type == "message", let role = payload["role"] as? String, role == "user" || role == "assistant",
            let content = payload["content"] as? [[String: Any]]
        else { return }
        messages += 1
        guard excerpts.count < 40 else { return }
        let texts = content.compactMap { event -> String? in
            guard let kind = event["type"] as? String, ["input_text", "output_text"].contains(kind) else {
                return nil
            }
            return event["text"] as? String
        }
        let value = texts.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        excerpts.append(
            Excerpt(
                id: rows, user: role == "user", text: String(value.prefix(1200)) + (value.count > 1200 ? "…" : ""))
        )
    }

    private mutating func feed(_ data: Data) {
        expanded += Int64(data.count)
        var start = data.startIndex
        while start < data.endIndex {
            let end = data[start...].firstIndex(of: 10) ?? data.endIndex
            if line.count + end - start > 1_048_576 { discard = true }
            if !discard { line.append(data[start..<end]) }
            if end == data.endIndex { break }
            autoreleasepool { finishLine() }
            start = end + 1
        }
    }

    static func read(_ file: SessionFile, home: String = NSHomeDirectory()) throws -> Reading {
        let input = try file.openSession(home: home)
        let result = try decode(compressed: file.compressed) { try input.handle.read(upToCount: 65536) }
        try input.check()
        return result
    }
    static func decode(compressed: Bool, limit: Int = 128 * 1024 * 1024, next: () throws -> Data?) throws
        -> Reading
    {
        var result = Reading()
        let stream = ZSTD_createDStream()
        defer { ZSTD_freeDStream(stream) }
        guard let stream, ZSTD_isError(ZSTD_initDStream(stream)) == 0,
            ZSTD_isError(ZSTD_DCtx_setParameter(stream, ZSTD_d_windowLogMax, 25)) == 0
        else { throw ReadFailure.corrupt }
        var buffer = [UInt8](repeating: 0, count: 65536)
        var remaining = 1
        var inputBytes = 0
        while let chunk = try next(), !chunk.isEmpty {
            if Task.isCancelled { throw ReadFailure.cancelled }
            inputBytes += chunk.count
            if inputBytes > limit {
                result.partial = true
                return result
            }
            if !compressed {
                result.feed(chunk)
                continue
            }
            try chunk.withUnsafeBytes { raw in
                var source = ZSTD_inBuffer(src: raw.baseAddress, size: raw.count, pos: 0)
                repeat {
                    if Task.isCancelled { throw ReadFailure.cancelled }
                    let previous = source.pos
                    var produced = 0
                    try buffer.withUnsafeMutableBytes { out in
                        var sink = ZSTD_outBuffer(dst: out.baseAddress, size: out.count, pos: 0)
                        remaining = ZSTD_decompressStream(stream, &sink, &source)
                        guard ZSTD_isError(remaining) == 0 else { throw ReadFailure.corrupt }
                        produced = sink.pos
                    }
                    if Int(result.expanded) + produced > limit {
                        result.partial = true
                        return
                    }
                    if produced > 0 { result.feed(Data(buffer.prefix(produced))) }
                    if source.pos == previous && produced == 0 { throw ReadFailure.corrupt }
                } while source.pos < source.size
            }
            if result.partial { return result }
        }
        if compressed && remaining != 0 { throw ReadFailure.corrupt }
        result.finishLine()
        return result
    }
}

func canonicalParent(_ file: URL) -> Bool {
    var url = file.deletingLastPathComponent()
    while !FileManager.default.fileExists(atPath: url.path) {
        guard url.path != "/" && !url.path.isEmpty else { return false }
        url.deleteLastPathComponent()
    }
    guard let actual = realpath(url.path, nil) else { return false }
    defer { free(actual) }
    return String(cString: actual) == url.path
}
func absolutePath(_ path: String) -> Bool {
    path.hasPrefix("/") && !path.utf8.contains(0)
        && path.dropFirst().split(separator: "/", omittingEmptySubsequences: false).allSatisfy {
            !$0.isEmpty && $0 != "." && $0 != ".."
        }
}
