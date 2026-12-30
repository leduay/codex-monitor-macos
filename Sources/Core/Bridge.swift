import Foundation

let monitorVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.3.2"

/// Opt-in local MCP transport. No API for paths, prompts, process control or maintenance.
final class MonitorBridge {
    private enum Phase { case start, negotiated, ready }
    private var phase = Phase.start
    private let fetch: () throws -> Data
    private var cached: (at: TimeInterval, text: String)?
    init(fetch: @escaping () throws -> Data = { try Scanner().run().report() }) { self.fetch = fetch }

    func receive(_ data: Data) -> Data? {
        var id: Any = NSNull()
        func response(_ result: [String: Any]) -> Data? {
            try? JSONSerialization.data(
                withJSONObject: result.merging(["id": id, "jsonrpc": "2.0"]) { _, rhs in rhs })
        }
        func error(_ code: Int, _ message: String) -> Data? {
            response(["error": ["code": code, "message": message]])
        }
        guard data.count <= 65536, let obj = try? JSONSerialization.jsonObject(with: data) else {
            return error(-32700, "Parse error")
        }
        guard let request = obj as? [String: Any], request["jsonrpc"] as? String == "2.0",
            let method = request["method"] as? String
        else { return error(-32600, "Invalid request") }
        if request["id"] == nil {
            if method == "notifications/initialized" && phase == .negotiated { phase = .ready }
            return nil
        }
        guard let value = request["id"], value is NSString || value is NSNumber else {
            return error(-32600, "Invalid identifier")
        }
        id = value
        let params = request["params"] as? [String: Any] ?? [:]
        if method == "ping" { return response(["result": [String: Any]()]) }
        if method == "initialize" && phase == .start {
            guard params["protocolVersion"] is String else { return error(-32602, "Expected protocol version") }
            phase = .negotiated
            return response([
                "result": [
                    "protocolVersion": "2025-06-18", "capabilities": ["tools": ["listChanged": false]],
                    "serverInfo": ["name": "codex-monitor", "version": monitorVersion],
                ]
            ])
        }
        guard phase == .ready else { return error(-32002, "Not initialized") }
        switch method {
        case "tools/list":
            let tool: [String: Any] = [
                "name": "codex_resource_summary",
                "description":
                    "Get aggregate local byte counts for Codex resources, system swap and estimated process RSS. Up to 30 seconds old. No paths or conversation text. Sizes are not reclaimable space.",
                "inputSchema": ["type": "object", "properties": [String: Any](), "additionalProperties": false],
                "annotations": [
                    "readOnlyHint": true, "destructiveHint": false, "openWorldHint": false, "idempotentHint": true,
                ],
            ]
            return response(["result": ["tools": [tool]]])
        case "tools/call":
            guard params["name"] as? String == "codex_resource_summary",
                params["arguments"] == nil || (params["arguments"] as? [String: Any])?.isEmpty == true
            else { return error(-32602, "Expected codex_resource_summary with no arguments") }
            let now = ProcessInfo.processInfo.systemUptime
            if cached == nil || now - (cached?.at ?? 0) >= 30 {
                guard let report = try? fetch() else { return error(-32603, "Measurement unavailable") }
                cached = (now, String(decoding: report, as: UTF8.self))
            }
            return response([
                "result": ["content": [["type": "text", "text": cached?.text ?? "{}"]], "isError": false]
            ])
        default: return error(-32601, "Method not found")
        }
    }

    func serve() {
        let input = FileHandle.standardInput
        let output = FileHandle.standardOutput
        var line = Data()
        while true {
            let bytes = input.availableData
            if bytes.isEmpty { return }
            for byte in bytes {
                if byte == 10 {
                    if var result = autoreleasepool(invoking: { receive(line) }) {
                        result.append(10)
                        do { try output.write(contentsOf: result) } catch { return }
                    }
                    line.removeAll(keepingCapacity: true)
                } else if line.count <= 65536 {
                    line.append(byte)
                }
            }
        }
    }
}
