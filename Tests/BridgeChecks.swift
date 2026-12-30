import Foundation

func bridgeChecks() throws {
    var count = 0
    let bridge = MonitorBridge {
        count += 1
        return Data("{}".utf8)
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
    precondition(count == 1)
    print("OK · MCP de solo lectura, negociación, límites de argumentos y caché")
}
