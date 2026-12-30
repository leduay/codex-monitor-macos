import CZstd
import Foundation

func sessionChecks(_ root: URL) throws {
    let fm = FileManager.default
    let base = root.appendingPathComponent("batch")
    let sessions = base.appendingPathComponent(".codex/sessions")
    let archived = base.appendingPathComponent(".codex/archived_sessions")
    let folder = base.appendingPathComponent("backups")
    for url in [sessions, archived, folder] { try fm.createDirectory(at: url, withIntermediateDirectories: true) }
    let jsonl = sessions.appendingPathComponent("example-a.jsonl")
    let zst = archived.appendingPathComponent("example-b.jsonl.zst")
    let payload = Data(String(repeating: "{\"type\":\"test\"}\n", count: 32768).utf8)
    var zipped = Data(count: ZSTD_compressBound(payload.count))
    let n = zipped.withUnsafeMutableBytes { dest in
        payload.withUnsafeBytes { source in
            ZSTD_compress(dest.baseAddress, dest.count, source.baseAddress, source.count, 3)
        }
    }
    precondition(ZSTD_isError(n) == 0)
    zipped = zipped.prefix(n)
    try payload.write(to: jsonl)
    try zipped.write(to: zst)
    let now = Date(timeIntervalSince1970: 1_750_000_000)
    for url in [jsonl, zst] {
        try fm.setAttributes([.modificationDate: now.addingTimeInterval(-86400 * 30)], ofItemAtPath: url.path)
    }
    let audit = Scanner(base.path).run(system: false)
    let items = audit.ranked.flatMap(\.files).sorted { $0.identity.size > $1.identity.size }
    precondition(items.count == 2 && items.last!.compressed)
    let a = items[0]
    let b = items[1]
    func fake(_ path: String, age: TimeInterval, safe: Bool = true) -> SessionFile {
        SessionFile(
            path: path, bytes: a.bytes, modified: now.addingTimeInterval(-age), archived: false,
            identity: a.identity, eligibleSource: safe)
    }
    let recent = fake("recent.jsonl", age: 7 * 86400 - 1)
    let edge = fake("border.jsonl", age: 7 * 86400)
    let future = fake("future.jsonl", age: -30)
    let restricted = fake("linked.jsonl", age: 90 * 86400, safe: false)
    let groups = [
        Project(id: "/alpha", files: [a, recent, edge, future, restricted]),
        Project(id: "/beta", files: [b]),
        Project(id: "", files: [fake("unknown.jsonl", age: 60 * 86400)]),
    ]
    let catalog = ReviewCatalog(groups, at: now)
    var plan = SessionPlan()
    var query = ReviewQuery()
    func summary() -> ReviewSummary { ReviewSummary(catalog, query: query, plan: plan) }
    precondition(summary().rows.count == 4 && summary().selectable == 2 && summary().groups == 2)
    precondition(summary().zstCount == 1 && summary().zstBytes == b.bytes)
    query.oldest = true
    precondition(summary().rows.first?.id == restricted.id)
    query.wholeProject = true
    precondition(summary().rows.map(\.id) == [b.path])
    query = ReviewQuery(days: 0, search: "ALPHA", filter: .eligible)
    precondition(summary().selectable == 2)
    query = ReviewQuery(days: 0)
    plan.select(catalog.rows, on: true)
    precondition(summary().selected.count == 3)
    query = ReviewQuery(compressed: true, archived: true)
    precondition(summary().visibleSelected == 1 && summary().hidden == 2)
    let pin = catalog.rows.first { $0.id == a.path }!.sessionPin
    plan.togglePin(pin, in: catalog)
    plan.togglePin(ReviewEntry.folderKey("/beta"), in: catalog)
    query = ReviewQuery(days: 0, filter: .pinned)
    precondition(summary().rows.count == 2 && summary().selected.map(\.path) == [edge.path])
    precondition(plan.pins.allSatisfy { !$0.contains("example") && !$0.contains("beta") })
    let after = ReviewCatalog(
        [Project(id: "/other", files: [fake("moved/example-a.jsonl.zst", age: 31 * 86400)])], at: now)
    precondition(after.rows[0].exclusion(plan.pins) != nil)
    plan.reconcile(after)
    precondition(plan.chosen.isEmpty)
    plan = SessionPlan()
    plan.select(catalog.rows, on: true)
    plan.reconcile(
        ReviewCatalog(
            [
                Project(
                    id: "/alpha",
                    files: [
                        SessionFile(
                            path: a.path, bytes: b.bytes, modified: a.modified, archived: false,
                            identity: b.identity)
                    ])
            ], at: now))
    precondition(plan.chosen.isEmpty)
    let batch = try BatchProjection(items)
    let before = try fm.contentsOfDirectory(atPath: sessions.path)
    let result = try batch.simulate(home: base.path)
    let afterFiles = try fm.contentsOfDirectory(atPath: sessions.path)
    precondition(before == afterFiles && result > zipped.count && result < payload.count)
    let onlyZst = try BatchProjection([b]).simulate(home: base.path)
    precondition(onlyZst == b.identity.size)
    reject("stop during compression") {
        var ticks = 0
        _ = try batch.simulate(
            home: base.path,
            cancelled: {
                ticks += 1
                return ticks == 3
            })
    }
    reject("duplicate source") { _ = try BatchProjection([a, a]) }
    reject("no headroom") { try batch.requireCapacity(batch.destination) }
    let pass = UUID().uuidString
    reject("live area") { try batch.save(to: sessions, password: pass, home: base.path) }
    let link = base.appendingPathComponent("alias")
    try fm.createSymbolicLink(at: link, withDestinationURL: folder)
    reject("linked destination") { try batch.save(to: link, password: pass, home: base.path) }
    var done = 0
    var dir = folder
    try batch.save(
        to: folder, password: pass, home: base.path,
        progress: { count, area in
            done = count
            dir = area
        })
    let copies = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil).sorted { $0.path < $1.path }
    precondition(done == 2 && copies.map(\.lastPathComponent) == ["00001.cmvault", "00002.cmvault"])
    var sum: Int64 = 0
    for (i, url) in copies.enumerated() {
        let count = try LocalInput(url.path).identity.size
        precondition(count == Vault.archiveBytes(items[i].identity.size))
        sum += count
        try Vault.checkArchive(url, password: pass)
        let restored = try Vault.extract(url, password: pass, to: folder, home: base.path)
        let bytes = try Data(contentsOf: restored)
        let original = try Data(contentsOf: URL(fileURLWithPath: items[i].path))
        precondition(bytes == original && bytes == (i == 0 ? payload : zipped))
    }
    precondition(sum == batch.destination)
    reject("wrong passphrase") { try Vault.checkArchive(copies[0], password: UUID().uuidString) }
    done = 0
    reject("cancel after one complete item") {
        try batch.save(to: folder, password: pass, home: base.path, cancelled: { done == 1 }) { count, area in
            done = count
            dir = area
        }
    }
    let partial = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
    precondition(done == 1 && partial.count == 1)
    try Vault.checkArchive(partial[0], password: pass)
    let corrupt = try Data(contentsOf: copies[0]).dropLast()
    try corrupt.write(to: copies[0])
    reject("truncated archive") { try Vault.checkArchive(copies[0], password: pass) }
    try payload.dropLast().write(to: jsonl)
    reject("stale simulation") { _ = try batch.simulate(home: base.path) }
    reject("stale batch") { try batch.save(to: folder, password: pass, home: base.path) }
    print(
        "OK · Antigüedad, asignación, filtros, protecciones, cambios, simulación, capacidad, lotes, corte y recuperación exacta"
    )
    try rankingChecks(a)
}

func rankingChecks(_ file: SessionFile) throws {
    var fixture = Audit()
    for i in 0..<2000 {
        let name = "/demo-\(i)"
        fixture.projects[name] = Project(id: name, files: [file], bytes: Int64((i * 17) % 2000))
    }
    fixture.rankProjects()
    let cached = fixture.ranked
    precondition(cached.count == 2000 && cached.first?.bytes == 1999)
    func repeatLookup(_ rank: () -> [Project]) -> Int64 {
        var total: Int64 = 0
        for i in 0..<30 { total += rank()[i].bytes }
        return total
    }
    let old = ScanCost.measure { repeatLookup { fixture.projects.values.sorted { $0.bytes > $1.bytes } } }
    let current = ScanCost.measure { repeatLookup { fixture.ranked } }
    precondition(old.value == current.value)
    print(
        "OK · 2 000 proyectos ficticios × 30 consultas · orden repetido \(Int(old.elapsed*1e6)) µs · precalculado \(Int(current.elapsed*1e6)) µs"
    )
}
