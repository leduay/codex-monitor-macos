import Foundation

func bridgeChecks() throws {
    var count = 0
    let suite = "monitor.tests." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    let bridge = MonitorBridge(
        defaults: prefs,
        store: AssistantStore(
            directory: URL(fileURLWithPath: "/private/tmp").appendingPathComponent(UUID().uuidString))
    ) {
        count += 1
        var audit = Audit()
        audit.sample.swap = 1234
        audit.jobs = []
        audit.projects["DO_NOT_SHARE"] = Project(id: "DO_NOT_SHARE")
        return audit
    }
    func ask(_ method: String, _ params: [String: Any] = [:], notify: Bool = false) -> String {
        var request: [String: Any] = ["jsonrpc": "2.0", "method": method, "params": params]
        if !notify { request["id"] = 7 }
        let data = try! JSONSerialization.data(withJSONObject: request)
        return String(decoding: bridge.receive(data) ?? Data(), as: UTF8.self)
    }
    precondition(ask("tools/list").contains("error"))
    precondition(ask("initialize", ["protocolVersion": "2025-06-18"]).contains("serverInfo"))
    precondition(ask("notifications/initialized", notify: true).isEmpty)
    precondition(ask("tools/list").contains("readOnlyHint"))
    let tool = "codex_resource_summary"
    precondition(ask("tools/call", ["name": "delete"]).contains("error"))
    precondition(ask("tools/call", ["name": tool, "arguments": ["path": "wrong"]]).contains("error"))
    precondition(count == 0)
    for _ in 1...2 { precondition(ask("tools/call", ["name": tool]).contains("content")) }
    for name in ["analyze_memory", "get_recommendations", "simulate_optimization"] {
        let output = ask("tools/call", ["name": name])
        precondition(output.contains("content") && !output.contains("DO_NOT_SHARE"))
        precondition(ask("tools/call", ["name": name, "arguments": ["command": "bad"]]).contains("error"))
    }
    precondition(count == 1)
    precondition(ask("tools/call", ["name": "apply_optimization"]).contains("error"))
    prefs.set([Kind.logs.rawValue], forKey: "locks")
    let locked = ask("tools/call", ["name": "simulate_optimization"])
    precondition(count == 2 && locked.contains("protegidos") && locked.contains("estimatedLogicalSavingsBytes"))
    print("OK · MCP de solo lectura, negociación, límites de argumentos y caché")
}
