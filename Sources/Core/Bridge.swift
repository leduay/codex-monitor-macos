import Foundation

let monitorVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.7.0"

/// Opt-in local MCP transport. No API for paths, prompts, process control or maintenance.
final class MonitorBridge {
    private enum Phase { case start, negotiated, ready }
    private var phase = Phase.start
    private let fetch: () throws -> Audit
    private let defaults: UserDefaults
    private let store: AssistantStore
    private let registrationID: String?
    private var previousAccess: AssistantAccess?
    private var cached:
        (at: TimeInterval, locked: Bool, exclusions: Set<String>, preview: Data?, reports: [String: Data])?
    static var names: [String] { tools.map { $0.0 } }
    private static let tools = [
        ("codex_resource_summary", "Aggregate resource usage. Sizes are not reclaimable space."),
        ("analyze_memory", "Group and renderer RSS, system swap. Shared RAM may be counted more than once."),
        ("get_recommendations", "Local recommendations for the current inventory and log protections."),
        (
            "simulate_optimization",
            "Old diagnostic logs only. Returns eligible bytes and an optional matching estimate calculated in the app. Never reads log contents or performs cleanup."
        ),
        (
            "propose_optimization",
            "Queue the current eligible old-log batch for local review in Codex Monitor. Does not apply it. Only on explicit user request."
        ),
        (
            "verify_results",
            "Status and historical verified savings of the latest proposal. Check its proposalID before attributing results."
        ),
    ]
    init(
        defaults: UserDefaults = .standard, store: AssistantStore = AssistantStore(),
        registrationID: String? = nil, fetch: @escaping () throws -> Audit = { Scanner().run() }
    ) {
        self.defaults = defaults
        self.store = store
        self.registrationID = registrationID
        self.fetch = fetch
    }

    private func access() throws -> AssistantAccess {
        let state = try store.read()
        if let registrationID, state.registration?.id.uuidString != registrationID { throw AssistantError.denied }
        if previousAccess != state.access { cached = nil }
        previousAccess = state.access
        return state.access
    }
    private func report(_ name: String) throws -> Data? {
        let policy = try access()
        guard policy.allows(name) else { throw AssistantError.denied }
        if name == "verify_results" {
            guard var item = try store.read().proposal else {
                return Data(#"{"status":"none"}"#.utf8)
            }
            item.validate(now: Date())
            return try item.report()
        }
        let now = ProcessInfo.processInfo.systemUptime
        let locked = defaults.stringArray(forKey: "locks")?.contains(Kind.logs.rawValue) == true
        let exclusions = Set(defaults.stringArray(forKey: "logExclusions") ?? [])
        if name == "propose_optimization" {
            let audit = try fetch()
            let plan = OptimizationPlan(audit, protected: locked, excluding: exclusions)
            guard !plan.items.isEmpty else { return Data(#"{"status":"unavailable"}"#.utf8) }
            guard try access().allows(name) else { throw AssistantError.denied }
            cached = nil
            return try store.offer(plan).report()
        }
        let preview = defaults.data(forKey: "logPreview")
        if let cached, now - cached.at < 30, cached.locked == locked, cached.exclusions == exclusions,
            cached.preview == preview
        {
            return cached.reports[name]
        }
        let audit = try fetch()
        let plan = OptimizationPlan(audit, protected: locked, excluding: exclusions)
        var simulation: [String: Any] = [
            "candidateFiles": plan.items.count, "inputBytes": plan.bytes, "blockedByProtection": locked,
            "incomplete": plan.partial, "clientsConfirmedIdle": plan.idle, "applied": false,
            "estimatedLogicalSavingsBytes": NSNull(), "requiresLocalConfirmation": true,
            "guidance": plan.explanation,
        ]
        if let preview, let measure = try? JSONDecoder().decode(SavingsPreview.self, from: preview),
            measure.matches(plan)
        {
            simulation["estimatedLogicalSavingsBytes"] = measure.savings
        }
        var tips = [plan.explanation]
        if !plan.items.isEmpty && simulation["estimatedLogicalSavingsBytes"] is NSNull {
            tips.append(
                "En Resumen abre Optimizar ahora y pulsa Calcular ahorro. El tamaño de los registros es solo el punto de partida."
            )
        }
        if policy.metrics, let swap = audit.sample.swap, swap > 0 {
            tips.append(
                "El intercambio ocupa disco y pertenece a todo el sistema. Compara su evolución con la memoria del navegador antes de intervenir."
            )
        }
        if policy.metrics && audit.sum([.browserCache, .mcpCache, .appCache]) > 0 {
            tips.append(
                "Las cachés pueden contener recursos necesarios sin conexión. Se excluyen de la optimización.")
        }
        struct Memory: Encodable {
            let groupRSSBytes, rendererRSSBytes, systemSwapBytes: Int64?
            let rendererCount: Int?
        }
        let memory = Memory(
            groupRSSBytes: audit.sample.rss, rendererRSSBytes: audit.sample.codexRenderers?.rss,
            systemSwapBytes: audit.sample.swap, rendererCount: audit.sample.codexRenderers?.count)
        let reports = [
            "codex_resource_summary": try audit.report(),
            "analyze_memory": try JSONEncoder().encode(memory),
            "get_recommendations": try JSONEncoder().encode(tips),
            "simulate_optimization": try JSONSerialization.data(withJSONObject: simulation),
        ]
        cached = (now, locked, exclusions, preview, reports)
        return reports[name]
    }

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
            guard let policy = try? access() else { return error(-32603, "Access unavailable") }
            let definitions: [[String: Any]] = Self.tools.filter { policy.allows($0.0) }.map { name, description in
                let writing = name == "propose_optimization"
                return [
                    "name": name,
                    "description": description + (writing ? "" : " Read-only. Up to 30 seconds old."),
                    "inputSchema": [
                        "type": "object", "properties": [String: Any](), "additionalProperties": false,
                    ],
                    "annotations": [
                        "readOnlyHint": !writing, "destructiveHint": false, "openWorldHint": false,
                        "idempotentHint": !writing,
                    ],
                ]
            }
            return response(["result": ["tools": definitions]])
        case "tools/call":
            guard let name = params["name"] as? String, Self.tools.contains(where: { $0.0 == name }),
                params["arguments"] == nil || (params["arguments"] as? [String: Any])?.isEmpty == true
            else { return error(-32602, "Expected a supported tool without arguments") }
            guard let policy = try? access(), policy.allows(name) else {
                return error(-32602, "Tool disabled in Codex Monitor")
            }
            guard let data = try? report(name), (try? access()) == policy else {
                return error(-32603, "Measurement unavailable")
            }
            return response([
                "result": [
                    "content": [["type": "text", "text": String(decoding: data, as: UTF8.self)]], "isError": false,
                ]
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
