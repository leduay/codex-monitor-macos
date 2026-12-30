import Foundation

struct AssistantAccess: Codable, Equatable {
    var paused = false
    var metrics = true
    var planning = true
    var proposals = false

    func allows(_ tool: String) -> Bool {
        guard !paused else { return false }
        switch tool {
        case "codex_resource_summary", "analyze_memory": return metrics
        case "get_recommendations", "simulate_optimization": return planning
        case "propose_optimization", "verify_results": return planning && proposals
        default: return false
        }
    }
}

struct Registration: Codable {
    let id: UUID
    let binary: String
    let skillDigest: String
    let profile: String
    var arguments: [String] { ["--mcp", "--monitor-id=" + id.uuidString] }
}

struct AssistantProposal: Codable, Identifiable {
    enum Status: String, Codable {
        case pending, rejected, expired, outdated, running, completed, partial, interrupted, noSavings
        var label: String {
            switch self {
            case .pending: return "Pendiente de revisión"
            case .rejected: return "Descartada"
            case .expired: return "Caducada"
            case .outdated: return "El lote cambió"
            case .running: return "En curso"
            case .completed: return "Completada"
            case .partial: return "Resultado parcial"
            case .interrupted: return "Interrumpida"
            case .noSavings: return "Sin ahorro"
            }
        }
    }
    let id: UUID
    let created: Date
    let fingerprint: String
    let files: Int
    let inputBytes: Int64
    var status = Status.pending
    var verified = 0
    var reduction: Int64 = 0
    var archives = Set<String>()
    var restored = 0
    var finished: Date?

    init(_ plan: OptimizationPlan, now: Date) {
        id = UUID()
        created = now
        fingerprint = plan.fingerprint
        files = plan.items.count
        inputBytes = plan.bytes
    }

    func matches(_ plan: OptimizationPlan) -> Bool {
        fingerprint == plan.fingerprint && !plan.items.isEmpty && plan.items.count == files
            && plan.bytes == inputBytes
    }

    mutating func validate(now: Date, plan: OptimizationPlan? = nil) {
        guard status == .pending else { return }
        if now < created || now.timeIntervalSince(created) >= 86400 {
            status = .expired
        } else if let plan, !matches(plan) {
            status = .outdated
        }
    }

    // Only this explicit subset crosses the MCP boundary.
    func report() throws -> Data {
        var fields: [String: Any] = [
            "proposalID": id.uuidString, "status": status.rawValue,
            "candidateFiles": files, "inputBytes": inputBytes, "verifiedFiles": verified,
            "restoredFiles": restored,
            "verifiedBlockSavingsBytes": reduction, "requiresLocalConfirmation": true,
            "createdAt": ISO8601DateFormatter().string(from: created),
        ]
        if let finished { fields["finishedAt"] = ISO8601DateFormatter().string(from: finished) }
        return try JSONSerialization.data(withJSONObject: fields)
    }
}

struct AssistantData: Codable {
    var access = AssistantAccess()
    var registration: Registration?
    var proposal: AssistantProposal?
    mutating func setAccess(_ value: AssistantAccess) {
        access = value
        if !access.planning { access.proposals = false }
        if !access.allows("propose_optimization"), proposal?.status == .pending { proposal?.status = .rejected }
    }
}

enum AssistantError: String, LocalizedError {
    case state = "No se pudo verificar el estado local. Se ha bloqueado la conexión."
    case denied = "Este permiso está desactivado en Asistente."
    case stale = "La propuesta ya no coincide. Vuelve a medir y solicita una nueva."
    case missing = "No se detectó la herramienta de línea de comandos de Codex."
    case conflict = "Ya existe una configuración distinta o editada. Se conserva sin cambios."
    case cli = "Codex no pudo comprobar la configuración. Revisa la instalación o los permisos."
    case probe = "El servidor no respondió como se esperaba. Comprueba los permisos y vuelve a intentarlo."
    case skill = "La Skill falta o fue editada. No se reemplazó ningún archivo ajeno."
    var errorDescription: String? { rawValue }
}

/// Short, serialized transactions shared by the app and all local stdio servers.
struct AssistantStore {
    let directory: URL
    init(
        directory: URL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(
            "Library/Application Support/CodexMonitor/Assistant")
    ) {
        self.directory = directory
    }
    private var file: URL { directory.appendingPathComponent("assistant-v1.json") }

    func read() throws -> AssistantData {
        var info = stat()
        if lstat(file.path, &info) != 0 {
            if errno == ENOENT { return AssistantData() }
            throw AssistantError.state
        }
        let bytes = try LocalInput(file.path).bytes(limit: 65536)
        return try JSONDecoder().decode(AssistantData.self, from: bytes)
    }

    @discardableResult
    func change(_ body: (inout AssistantData) throws -> Void) throws -> AssistantData {
        guard canonicalParent(directory) else { throw AssistantError.state }
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let fd = open(directory.path, O_DIRECTORY | O_RDONLY | O_NOFOLLOW_ANY | O_CLOEXEC)
        guard fd >= 0 else { throw AssistantError.state }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_uid == getuid(), info.st_mode & 0o077 == 0,
            flock(fd, LOCK_EX) == 0
        else { throw AssistantError.state }
        var state = try read()
        try body(&state)
        let encoded = try JSONEncoder().encode(state)
        guard encoded.count <= 65536 else { throw AssistantError.state }
        try encoded.write(to: file, options: .atomic)
        return state
    }

    func offer(_ plan: OptimizationPlan, now: Date = Date()) throws -> AssistantProposal {
        let state = try change { state in
            guard state.access.allows("propose_optimization") else { throw AssistantError.denied }
            state.proposal?.validate(now: now, plan: plan)
            if state.proposal?.status == .running || state.proposal?.status == .pending { return }
            guard !plan.items.isEmpty, !plan.partial, !plan.protected else { throw AssistantError.stale }
            state.proposal = AssistantProposal(plan, now: now)
        }
        guard let item = state.proposal else { throw AssistantError.state }
        return item
    }

    func review(_ id: UUID, plan: OptimizationPlan, approve: Bool, now: Date = Date()) throws {
        let state = try change { state in
            guard state.access.allows("propose_optimization"), state.proposal?.id == id,
                state.proposal?.status == .pending
            else { throw AssistantError.stale }
            if !approve {
                state.proposal?.status = .rejected
                return
            }
            state.proposal?.validate(now: now, plan: plan)
            if state.proposal?.status == .pending && plan.canApply { state.proposal?.status = .running }
        }
        if approve && state.proposal?.status != .running { throw AssistantError.stale }
    }

    func recordRestore(_ references: Set<String>) throws {
        guard let current = try read().proposal, !current.archives.isDisjoint(with: references) else { return }
        try change { state in
            guard var item = state.proposal, item.id == current.id else { return }
            item.archives.subtract(references)
            item.restored = item.verified - item.archives.count
            state.proposal = item
        }
    }

    func record(_ id: UUID, run: OptimizationRun, finished: Bool) throws {
        try change { state in
            guard var item = state.proposal, item.id == id, item.status == .running, run.mode == .compress,
                run.total == item.files
            else { throw AssistantError.stale }
            item.verified = run.done
            item.archives = run.references
            item.reduction = max(0, run.diskBefore - run.diskAfter)
            if finished {
                item.finished = Date()
                item.status =
                    run.complete
                    ? (run.done == 0 ? .noSavings : .completed) : (run.done > 0 ? .partial : .interrupted)
            }
            state.proposal = item
        }
    }
}
