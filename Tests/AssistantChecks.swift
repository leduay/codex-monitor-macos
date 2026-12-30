import Foundation

func assistantChecks(_ root: URL) throws {
    let home = root.appendingPathComponent("temporary codex home")
    let fm = FileManager.default
    try fm.createDirectory(at: home, withIntermediateDirectories: true)
    let store = AssistantStore(directory: home.appendingPathComponent("test-state"))
    let suite = "monitor.tests." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    let work = root.appendingPathComponent("assistant-fixture")
    let logs = LogStorage(home: work.path)
    let log = URL(fileURLWithPath: logs.source).appendingPathComponent("2025/02/01/codex-desktop-hidden.log")
    try fm.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
    let payload = Data(repeating: 42, count: 256 * 1024)
    try payload.write(to: log)
    try fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1000)], ofItemAtPath: log.path)
    var audit = Scanner(work.path).run(system: false)
    audit.jobs = []
    let plan = OptimizationPlan(audit, protected: false)
    precondition(plan.items.count == 1)
    var reads = 0
    let bridge = MonitorBridge(defaults: prefs, store: store) {
        reads += 1
        return audit
    }
    func send(_ method: String, _ params: [String: Any] = [:], notify: Bool = false) -> [String: Any] {
        var req: [String: Any] = ["jsonrpc": "2.0", "method": method, "params": params]
        if !notify { req["id"] = 1 }
        guard let response = bridge.receive(try! JSONSerialization.data(withJSONObject: req)) else { return [:] }
        let text = String(decoding: response, as: UTF8.self)
        precondition(
            !text.contains("desktop-hidden") && !text.contains(plan.fingerprint) && !text.contains(root.path))
        return try! JSONSerialization.jsonObject(with: response) as! [String: Any]
    }
    func call(_ name: String) -> [String: Any] {
        let reply = send("tools/call", ["name": name])
        let result = reply["result"] as! [String: Any]
        let content = result["content"] as! [[String: Any]]
        return try! JSONSerialization.jsonObject(with: Data((content[0]["text"] as! String).utf8))
            as! [String: Any]
    }
    _ = send("initialize", ["protocolVersion": "2025-06-18"])
    _ = send("notifications/initialized", notify: true)
    let offer = "propose_optimization"
    let status = "verify_results"
    precondition(send("tools/call", ["name": offer])["error"] != nil && reads == 0)
    try store.change { $0.access.proposals = true }
    precondition(call(status)["status"] as? String == "none")
    precondition(send("tools/call", ["name": offer, "arguments": ["path": "ignored"]])["error"] != nil)
    let request = call(offer)
    precondition(
        request["status"] as? String == "pending"
            && call(offer)["proposalID"] as? String == request["proposalID"] as? String)
    let first = try store.read().proposal!
    let before = try Data(contentsOf: log)
    precondition(before == payload && logs.saved().isEmpty)
    try store.review(first.id, plan: plan, approve: false)
    precondition(call(status)["status"] as? String == "rejected")
    reject("replay") { try store.review(first.id, plan: plan, approve: true) }
    let new = try store.offer(plan)
    let locked = OptimizationPlan(audit, protected: true)
    reject("stale proposal") { try store.review(new.id, plan: locked, approve: true) }
    precondition(call(status)["status"] as? String == "outdated")
    let expired = try store.offer(plan, now: Date(timeIntervalSinceNow: -90000))
    reject("expired") { try store.review(expired.id, plan: plan, approve: true) }
    precondition(call(status)["status"] as? String == "expired")
    let accepted = try store.offer(plan)
    try store.review(accepted.id, plan: plan, approve: true)
    reject("double approval") { try store.review(accepted.id, plan: plan, approve: true) }
    let result = Optimizer(storage: logs).run(plan: plan, mode: .compress)
    try store.record(accepted.id, run: result, finished: true)
    let verified = call(status)
    precondition(
        verified["status"] as? String == "completed" && (verified["verifiedBlockSavingsBytes"] as? Int ?? 0) > 0)
    let undo = Optimizer(storage: logs).run(plan: plan, mode: .restore, undo: result)
    try store.recordRestore(undo.references)
    try store.recordRestore(undo.references)
    precondition(call(status)["restoredFiles"] as? Int == 1)
    let bytes = try Data(contentsOf: log)
    precondition(undo.done == 1 && bytes == payload)
    try store.change { $0.setAccess(AssistantAccess(paused: true)) }
    let n = reads
    for tool in MonitorBridge.names { precondition(send("tools/call", ["name": tool])["error"] != nil) }
    precondition(n == reads)
    try store.change { $0.setAccess(AssistantAccess(metrics: false, planning: true, proposals: false)) }
    precondition(send("tools/call", ["name": "analyze_memory"])["error"] != nil)
    precondition(call("simulate_optimization")["applied"] as? Bool == false)
    try store.change { $0.setAccess(AssistantAccess()) }
    print(
        "OK · Permisos en vivo, propuesta, duplicados, rechazo, caducidad, confirmación local, verificación y recuperación"
    )
    if let cliPath = ProcessInfo.processInfo.environment["MONITOR_TEST_CODEX"] {
        let config = home.appendingPathComponent("config.toml")
        let other = "[mcp_servers.example]\ncommand = \"/usr/bin/true\"\n"
        try Data(other.utf8).write(to: config)
        let connection = CodexConnection(
            cli: URL(fileURLWithPath: cliPath), home: home,
            binary: URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL,
            resources: URL(fileURLWithPath: "Resources/Skills/codex-monitor"), store: store)
        func expect(_ action: LinkAction, _ expected: LinkState) throws {
            let state = try connection.perform(action)
            precondition(state == expected, "Unexpected state: " + state.title)
        }
        try expect(.check, .available)
        try expect(.connect, .verified(4))
        try store.change { $0.access.proposals = true }
        try expect(.check, .verified(6))
        let skill = home.appendingPathComponent("skills/codex-monitor/SKILL.md")
        precondition(fm.fileExists(atPath: skill.path))
        try expect(.disconnect, .available)
        precondition(!fm.fileExists(atPath: skill.path))
        let text = try String(contentsOf: config, encoding: .utf8)
        precondition(text.contains("mcp_servers.example") && !text.contains("codex-monitor"))
        try Data((other + "[mcp_servers.codex-monitor]\ncommand = \"/usr/bin/true\"\n").utf8).write(to: config)
        try expect(.connect, .conflict)
        try expect(.disconnect, .conflict)
        let untouched = try String(contentsOf: config, encoding: .utf8)
        precondition(untouched.contains("mcp_servers.codex-monitor"))
        try Data(other.utf8).write(to: config)
        try expect(.connect, .verified(4))
        try Data("custom".utf8).write(to: skill)
        reject("edited skill") { _ = try connection.perform(.disconnect) }
        let preserved = try String(contentsOf: skill, encoding: .utf8)
        precondition(preserved == "custom")
        print(
            "OK · CLI real aislada, alta, protocolo stdio, comprobación, baja y conservación de configuraciones y Skills ajenas"
        )
    }
}
