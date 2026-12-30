import Foundation

func activityChecks() throws {
    let t = Date(timeIntervalSince1970: 1_800_000_000)
    func sample(_ i: Int, _ value: Int64) -> Sample {
        let renderer = Job(
            id: 11, parent: 1, rss: value, cpu: 0, path: "/Codex.app/Contents/MacOS/Codex Helper (Renderer)",
            started: "secret-start")
        return Sample(
            id: t.addingTimeInterval(Double(i)), capacity: 100 * GiB, free: 50 * GiB - value,
            swap: value, rss: value + GiB, codexRenderers: RendererStats([renderer]),
            totals: [Kind.browserCache.rawValue: GiB])
    }
    let start = sample(0, GiB)
    var live = ActivityRun(kind: .browsing, start: start)
    precondition(live.count == 1 && live.points.first?.render == GiB)
    precondition(!live.record(Pulse(start)) && live.finish(start) == nil)
    precondition(live.allowsAutomatic(at: t.addingTimeInterval(3599)))
    precondition(!live.allowsAutomatic(at: t.addingTimeInterval(3600)))
    precondition(!live.allowsAutomatic(at: t.addingTimeInterval(-1)))
    live.record(Pulse(sample(1, 5 * GiB)))
    for i in 2...155 { live.record(Pulse(sample(i, GiB))) }
    var end = sample(156, 2 * GiB)
    end.totals[Kind.browserCache.rawValue] = GiB + GiB / 2
    let result = live.finish(end)!
    precondition(live.points.count == 120 && result.count == 157 && result.peakRender == 5 * GiB)
    precondition(result.peakGroup == 6 * GiB && result.peakSwap == 5 * GiB && result.minimumFree == 45 * GiB)
    precondition(result.renderChange == GiB && result.swapChange == GiB)
    precondition(result.comparison?.disk == GiB && result.comparison?.residual == GiB / 2)
    precondition(Set(result.advice.map(\.id)) == ["rss", "swap", "growth", "outside"])
    var coincident = ActivityRun(kind: .mixed, start: start)
    let signal = coincident.finish(sample(2, 2 * GiB))!
    precondition(signal.advice.map(\.id).contains("swapDisk"))
    precondition(!signal.advice.map(\.id).contains("outside"))
    var unmatched = sample(3, 2 * GiB)
    unmatched.swap = GiB
    precondition(StorageComparison(previous: start, current: unmatched)?.swapCoincidence == nil)
    unmatched.swap = nil
    precondition(StorageComparison(previous: start, current: unmatched)?.swapCoincidence == nil)
    var partial = ActivityRun(kind: .agents, start: start)
    partial.record(Pulse(sample(1, 3 * GiB)))
    var missing = sample(2, GiB)
    missing.capacity = 101 * GiB
    missing.swap = nil
    missing.issues = 1
    let item = partial.finish(missing)!
    precondition(item.minimumFree == nil && item.comparison == nil && item.incomplete == 1)
    precondition(Set(item.advice.map(\.id)) == ["partial", "missing", "peak"])
    var unavailable = ActivityRun(kind: .mixed, start: Sample(id: t))
    let absent = unavailable.finish(Sample(id: t.addingTimeInterval(1)))!
    precondition(absent.renderChange == nil && absent.peakRender == nil && absent.swapChange == nil)
    var archive = ActivityArchive(data: Data([0]))
    precondition(archive.entries.isEmpty)
    for i in 1...12 {
        var r = ActivityRun(kind: .tools, start: start)
        archive.insert(r.finish(sample(i, GiB))!)
    }
    precondition(archive.entries.count == 10 && archive.entries.last?.end.id == t.addingTimeInterval(3))
    archive.insert(result)
    archive.insert(result)
    let data = try archive.data()
    var restored = ActivityArchive(data: data)
    precondition(restored.entries.count == 10 && restored.entries.first?.id == result.id)
    restored.remove(result.id)
    precondition(restored.entries.count == 9 && !restored.entries.contains { $0.id == result.id })
    let encoded = String(decoding: data, as: UTF8.self)
    for secret in ["secret-start", "Helper (Renderer)", "https://", "IndexedDB", "path", "pid", "projects"] {
        precondition(!encoded.contains(secret))
    }
    var quick = Audit()
    let cost = ScanCost.measure { quick.measureSystem(home: "/private/tmp", system: false) }
    precondition(cost.elapsed >= 0 && (cost.cpu ?? 0) >= 0)
    precondition(quick.sample.free != nil && quick.sample.totals.isEmpty && quick.buckets.isEmpty)
    print(
        "OK · Actividades, lecturas ligeras, picos, inventarios parciales, pausa automática, historial y privacidad"
    )
}

func siteChecks(_ root: URL) throws {
    let db = "https_a.example_0.indexeddb.leveldb"
    let blob = "https_a.example_0.indexeddb.blob"
    let second = "http_b.example_8080.indexeddb.leveldb"
    precondition(WebStorage.origin(db) == "https://a.example")
    precondition(WebStorage.origin(blob) == WebStorage.origin(db))
    precondition(WebStorage.origin(second) == "http://b.example:8080")
    for bad in [
        "file__0", "https__0", "https_A@B_0", "https_a_65536", "https_a_-1", "https_a..example_0", "https_a/b_0",
        "https_a.example_000", "https_x\n.test_0", "https_💡_0",
    ] {
        precondition(WebStorage.origin(bad + ".indexeddb.leveldb") == nil)
    }
    let prefix = "Library/Application Support/Codex/Default/Partitions/"
    let folder = prefix + "codex-browser-app/IndexedDB/"
    func file(_ path: String) throws -> URL {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 7, count: 16384).write(to: url)
        return url
    }
    let a = try file(folder + db + "/a")
    _ = try file(folder + blob + "/blobs/1")
    let b = try file(folder + second + "/b")
    _ = try file(folder + "opaque/file")
    _ = try file(prefix + "codex-mcp-app-sandbox1/IndexedDB/" + db + "/mcp")
    _ = try file("Library/Caches/Codex/Default/Partitions/codex-browser-app/IndexedDB/" + db + "/cache")
    try FileManager.default.linkItem(at: a, to: a.deletingLastPathComponent().appendingPathComponent("duplicate"))
    try FileManager.default.createSymbolicLink(
        at: a.deletingLastPathComponent().appendingPathComponent("link"), withDestinationURL: b)
    let first = Scanner(root.path).run(system: false, sites: true)
    precondition(first.sites.sites.count == 2 && first.sites.sites["https://a.example"]?.files == 2)
    precondition(first.sites.attributed < first.buckets[.browser]!.bytes)
    let hidden = Scanner(root.path).run(system: false)
    precondition(hidden.sites.sites.isEmpty && first.sample.totals == hidden.sample.totals)
    let report = String(decoding: try first.report(), as: UTF8.self)
    precondition(!report.contains("a.example") && !report.contains("IndexedDB"))
    try FileManager.default.removeItem(at: b)
    _ = try file(folder + db + "/c")
    let current = Scanner(root.path).run(system: false, sites: true)
    let rows = current.sites.rows(since: first.sites, byGrowth: true)
    precondition(rows.count == 2 && rows.first!.change! > 0 && rows.last!.change! < 0)
    precondition(
        rows.first!.label(reveal: false).hasPrefix("Sitio ")
            && rows.first!.label(reveal: true) == "https://a.example")
    precondition(rows.reduce(0) { $0 + ($1.change ?? 0) } == current.sites.attributed - first.sites.attributed)
    precondition(current.sites.rows(since: nil, byGrowth: false).allSatisfy { $0.change == nil })
    print(
        "OK · Orígenes en disco, nombres ocultos, aislamiento de perfiles, enlaces, cambios y exclusión de informes"
    )
}
