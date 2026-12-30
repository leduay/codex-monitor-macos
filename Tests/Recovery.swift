import CZstd
import Foundation

func reject(_ label: String, _ action: () throws -> Void) {
    do {
        try action()
        fatalError("Expected rejection: \(label)")
    } catch {}
}
func recoveryChecks(_ root: URL) throws {
    let fm = FileManager.default
    let payload = Data(
        """
        {"type":"response_item","payload":{"type":"message","role":"user","content":[{"type":"input_text","text":"Ejemplo 🧭"}]}}
        {"type":"response_item","payload":{"type":"function_call","arguments":"PRIVATE"}}
        {"type":"response_item","payload":{"type":"message","role":"developer","content":[{"type":"input_text","text":"PRIVATE"}]}}
        invalid
        {"type":"response_item","payload":{"type":"message","role":"assistant","content":[{"type":"output_text","text":"Hola"}]}}
        """.utf8)
    var zipped = Data(count: ZSTD_compressBound(payload.count))
    let count = zipped.withUnsafeMutableBytes { target in
        payload.withUnsafeBytes { src in
            ZSTD_compress(target.baseAddress, target.count, src.baseAddress, src.count, 3)
        }
    }
    precondition(ZSTD_isError(count) == 0)
    zipped = zipped.prefix(count)
    func decode(_ bytes: Data, compressed: Bool = true, limit: Int = 50000) throws -> Reading {
        var i = 0
        return try Reading.decode(compressed: compressed, limit: limit) {
            if i >= bytes.count { return nil }
            let start = i
            i = min(bytes.count, i + 7)
            return bytes.subdata(in: start..<i)
        }
    }
    for example in [try decode(payload, compressed: false), try decode(zipped)] {
        precondition(example.messages == 2 && example.calls == 1 && example.skipped == 1 && example.rows == 4)
        precondition(example.excerpts.map(\.text) == ["Ejemplo 🧭", "Hola"] && example.expanded == payload.count)
    }
    let short = try decode(zipped, limit: 100)
    precondition(short.partial)
    reject("truncated") { _ = try decode(zipped.dropLast(2)) }
    reject("corrupt") { _ = try decode(payload) }
    let area = root.appendingPathComponent(".codex/sessions")
    let input = area.appendingPathComponent("safe.jsonl.zst")
    try zipped.write(to: input)
    let file = Scanner(root.path).run(system: false).ranked.flatMap(\.files).first { $0.path == input.path }!
    let password = UUID().uuidString
    let out = root.appendingPathComponent("example.cmvault")
    let view = try Reading.read(file, home: root.path)
    precondition(view.messages == 2)
    try Vault.save(file, to: out, password: password, home: root.path)
    let opened = try Vault.preview(out, password: password)
    precondition(opened.messages == 2)
    reject("wrong password") { _ = try Vault.preview(out, password: UUID().uuidString) }
    reject("overwrite") { try Vault.save(file, to: out, password: password, home: root.path) }
    reject("live path") { _ = try Vault.extract(out, password: password, to: area, home: root.path) }
    let raw = try Vault.extract(out, password: password, to: root, home: root.path)
    let bytes = try Data(contentsOf: raw)
    precondition(bytes == zipped)
    var corrupt = try Data(contentsOf: out)
    corrupt[30] ^= 1
    try corrupt.write(to: out)
    reject("modified") { _ = try Vault.preview(out, password: password) }
    try fm.removeItem(at: input)
    try fm.createSymbolicLink(at: input, withDestinationURL: raw)
    reject("swapped link") { _ = try Reading.read(file, home: root.path) }
    print(
        "OK · Streaming Zstandard, texto visible, límites, cifrado, verificación, restauración y sustitución de ruta"
    )
}
func logChecks(_ root: URL) throws {
    let logs = LogStorage(home: root.path)
    let relative = "2025/02/10/codex-desktop-example.log"
    let original = URL(fileURLWithPath: logs.source + "/" + relative)
    let fm = FileManager.default
    try fm.createDirectory(at: original.deletingLastPathComponent(), withIntermediateDirectories: true)
    let data = Data(repeating: 77, count: 512 * 1024)
    try data.write(to: original)
    precondition(Scanner(root.path).run(system: false).candidates.isEmpty)
    try fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1000)], ofItemAtPath: original.path)
    let first = Scanner(root.path).run(system: false).candidates.first!
    precondition(!LogStorage.valid("../" + relative))
    try logs.change(first, restore: false)
    precondition(!fm.fileExists(atPath: original.path))
    let compressed = logs.saved().first!
    precondition(compressed.bytes < first.bytes)
    try data.write(to: original)
    reject("restore over original") { try logs.change(compressed, restore: true) }
    try fm.removeItem(at: original)
    try logs.change(compressed, restore: true)
    let restored = try Data(contentsOf: original)
    precondition(data == restored && logs.saved().isEmpty)
    let stale = Scanner(root.path).run(system: false).candidates.first!
    try data.dropLast().write(to: original)
    reject("changed log") { try logs.change(stale, restore: false) }
    precondition(fm.fileExists(atPath: original.path))
    print(
        "OK · Rechaza registros recientes, modificados y colisiones. Compresión y restauración exacta en carpeta de prueba."
    )
}

func largeBackup(_ root: URL) throws {
    let testURL = root.appendingPathComponent(".codex/sessions/big.jsonl")
    let block = Data(repeating: 65, count: 65536)
    FileManager.default.createFile(atPath: testURL.path, contents: nil)
    let output = try FileHandle(forWritingTo: testURL)
    for _ in 0..<540 { try output.write(contentsOf: block) }
    try output.close()
    let f = Scanner(root.path).run(system: false).ranked.flatMap(\.files).first { $0.path == testURL.path }!
    let vault = root.appendingPathComponent("big.cmvault")
    let pass = UUID().uuidString
    try Vault.save(f, to: vault, password: pass, home: root.path)
    let target = try Vault.extract(vault, password: pass, to: root, home: root.path)
    precondition(FileManager.default.contentsEqual(atPath: testURL.path, andPath: target.path))
    let out = try FileHandle(forWritingTo: vault)
    let length = try out.seekToEnd()
    try out.truncate(atOffset: length - 1)
    try out.close()
    reject("truncated backup") { _ = try Vault.preview(vault, password: pass) }
    print("OK · Copia de 33,75 MiB por bloques, extracción idéntica y rechazo de truncamiento")
}
