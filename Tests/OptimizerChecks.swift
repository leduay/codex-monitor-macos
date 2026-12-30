import Foundation

func optimizerChecks(_ root: URL) throws {
    let base = root.appendingPathComponent("optimizer")
    let storage = LogStorage(home: base.path)
    let engine = Optimizer(storage: storage)
    let fm = FileManager.default
    let folder = URL(fileURLWithPath: storage.source).appendingPathComponent("2024/01/01")
    try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    let stamp = Date(timeIntervalSince1970: 1000)
    func log(_ key: String, _ data: Data) throws -> URL {
        let url = folder.appendingPathComponent("codex-desktop-\(key).log")
        try data.write(to: url)
        try fm.setAttributes([.modificationDate: stamp], ofItemAtPath: url.path)
        return url
    }
    func scan() -> Audit {
        var a = Scanner(base.path).run(system: false)
        a.jobs = []
        return a
    }
    let a = Data(repeating: 23, count: 768 * 1024)
    let b = Data(repeating: 33, count: 512 * 1024)
    let first = try log("one", a)
    let second = try log("two", b)
    let unknown = folder.appendingPathComponent("unknown.log")
    try b.write(to: unknown)
    let initial = scan()
    let plan = OptimizationPlan(initial, protected: false)
    precondition(plan.canApply && plan.items.count == 2 && plan.bytes == a.count + b.count)
    let protected = OptimizationPlan(initial, protected: true)
    precondition(!protected.canApply && engine.run(plan: protected, mode: .compress).stopped)
    var partial = initial
    partial.sample.issues = 1
    precondition(!OptimizationPlan(partial, protected: false).canApply)
    var busy = initial
    busy.jobs = nil
    let missing = OptimizationPlan(busy, protected: false)
    precondition(engine.run(plan: missing, mode: .compress).stopped && storage.saved().isEmpty)
    busy.jobs = [Job(id: 2, parent: 1, rss: 0, cpu: 0, path: "codex")]
    let live = OptimizationPlan(busy, protected: false)
    precondition(!live.canApply && engine.run(plan: live, mode: .compress).stopped)
    let preview = engine.run(plan: live, mode: .simulate)
    precondition(
        preview.complete && preview.done == 2 && preview.after < preview.before && storage.saved().isEmpty)
    let measure = SavingsPreview(preview, for: live)!
    let excluded = OptimizationPlan(initial, protected: false, excluding: [plan.items[1].reference])
    precondition(excluded.items.count == 1 && !measure.matches(excluded) && measure.matches(plan))
    let suite = "monitor.test." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    prefs.set(try JSONEncoder().encode(measure), forKey: "logPreview")
    let bridge = MonitorBridge(
        defaults: prefs,
        store: AssistantStore(
            directory: URL(fileURLWithPath: "/private/tmp").appendingPathComponent(UUID().uuidString))
    ) { initial }
    func request(_ data: String) -> String {
        String(decoding: bridge.receive(Data(data.utf8)) ?? Data(), as: UTF8.self)
    }
    _ = request(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#)
    _ = request(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#)
    let ask = #"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"simulate_optimization"}}"#
    let report = request(ask)
    precondition(
        report.contains(String(measure.savings)) && !report.contains("desktop-one")
            && !report.contains(measure.fingerprint))
    prefs.set([plan.items[1].reference], forKey: "logExclusions")
    precondition(request(ask).contains("null"))
    var history = OptimizationHistory()
    history.record(preview)
    precondition(history.runs.isEmpty)
    var stop = false
    let cut = engine.run(
        plan: plan, mode: .compress, cancelled: { stop },
        progress: { run in
            history.record(run)
            stop = true
        })
    history.record(cut)
    precondition(cut.stopped && cut.done == 1 && cut.diskAfter < cut.diskBefore)
    precondition(
        history.runs.count == 1 && !fm.fileExists(atPath: first.path) && fm.fileExists(atPath: second.path))
    let encoded = try JSONEncoder().encode(history)
    let text = String(decoding: encoded, as: UTF8.self)
    precondition(!text.contains("desktop-one") && !text.contains(base.path))
    let saved = try JSONDecoder().decode(OptimizationHistory.self, from: encoded).runs[0]
    precondition(saved.id == cut.id && saved.restorable(storage.saved()).count == 1)
    try b.write(to: first)
    let collision = OptimizationPlan(scan(), protected: false)
    let refused = engine.run(plan: collision, mode: .restore, undo: saved)
    let existing = try Data(contentsOf: first)
    precondition(refused.failed == 1 && existing == b && storage.saved().count == 1)
    try fm.removeItem(at: first)
    let undo = engine.run(plan: collision, mode: .restore, undo: saved)
    let identical = try Data(contentsOf: first)
    precondition(undo.done == 1 && identical == a && storage.saved().isEmpty)
    let stale = engine.run(plan: plan, mode: .compress)
    precondition(stale.stopped && stale.done == 0)
    let fresh = OptimizationPlan(scan(), protected: false)
    let completed = engine.run(plan: fresh, mode: .compress)
    precondition(
        completed.done == 2 && completed.complete && completed.before - completed.after == measure.savings)
    precondition(completed.diskAfter < completed.diskBefore && completed.restorable(storage.saved()).count == 2)
    let restored = engine.run(plan: OptimizationPlan(scan(), protected: true), mode: .restore, undo: completed)
    let one = try Data(contentsOf: first)
    let two = try Data(contentsOf: second)
    let other = try Data(contentsOf: unknown)
    precondition(restored.done == 2 && one == a && two == b && other == b && storage.saved().isEmpty)
    let noisy = try log("noise", Data((0..<131072).map { _ in UInt8.random(in: 0...255) }))
    let noisePlan = OptimizationPlan(
        scan(), protected: false, excluding: Set(scan().candidates.filter { $0.bytes > 131072 }.map(\.reference)))
    let skip = engine.run(plan: noisePlan, mode: .compress)
    precondition(skip.unchanged == 1 && skip.done == 0 && fm.fileExists(atPath: noisy.path))
    let changed = OptimizationPlan(scan(), protected: false)
    try a.dropLast().write(to: first)
    precondition(engine.run(plan: changed, mode: .compress).failed == 1)
    for _ in 0..<25 { history.record(OptimizationRun(mode: .compress, total: 1)) }
    precondition(history.runs.count == 20)
    print(
        "OK · Plan, exclusiones, simulación local y MCP, actividad, pausa, historial, colisiones, ahorro y deshacer por lote"
    )
}
