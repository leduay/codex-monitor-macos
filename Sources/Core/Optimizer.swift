import CryptoKit
import Foundation

extension LogItem {
    // Opaque local reference to a specific version. Never reconstruct a path from history.
    var reference: String {
        let i = identity
        let key = "\(relative)|\(i.device)|\(i.inode)|\(i.size)|\(i.seconds)|\(i.nanos)"
        return Data(SHA256.hash(data: Data(key.utf8))).base64EncodedString()
    }
}

struct OptimizationPlan {
    static let maxFiles = 100
    let items: [LogItem]
    let protected: Bool
    let idle: Bool
    let partial: Bool
    let deferred: Int
    let collisions: Int
    let excluded: Int
    let fingerprint: String
    var bytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
    var canApply: Bool { idle && !partial && !items.isEmpty && !protected }
    var explanation: String {
        if protected { return "Los registros están protegidos en Mi plan. Se conservarán tal como están." }
        if partial { return "Faltan datos del inventario. Vuelve a medir antes de optimizar." }
        if items.isEmpty && (excluded > 0 || collisions > 0) {
            return "Los registros están excluidos o ya tienen copia. Revisa las exclusiones o abre Mantenimiento."
        }
        if items.isEmpty { return "No hay registros antiguos disponibles. No hace falta cambiar nada." }
        if !idle {
            return
                "Puedes calcular el ahorro mientras trabajas. Para comprimir, termina tu trabajo en Codex y ChatGPT, ciérralos y vuelve a medir."
        }
        return "Puedes reducir el tamaño de registros de diagnóstico antiguos y restaurarlos después."
    }
    init(_ audit: Audit, protected: Bool, excluding: Set<String> = []) {
        self.protected = protected
        idle = audit.jobs?.isEmpty == true
        partial = audit.sample.issues > 0
        let existing = Set(audit.stored.map(\.relative))
        var seen = Set<String>()
        let distinct = audit.candidates.filter {
            !existing.contains($0.relative) && seen.insert($0.relative).inserted
        }
        .sorted { $0.bytes == $1.bytes ? $0.id < $1.id : $0.bytes > $1.bytes }
        let available = distinct.filter { !excluding.contains($0.reference) }
        excluded = distinct.count - available.count
        items = protected || partial ? [] : Array(available.prefix(Self.maxFiles))
        collisions = audit.candidates.count - distinct.count
        deferred = max(0, available.count - Self.maxFiles)
        fingerprint = Data(SHA256.hash(data: Data(items.map(\.reference).joined().utf8))).base64EncodedString()
    }
}

enum OptimizationMode: String, Codable { case simulate, compress, restore }

struct OptimizationRun: Codable, Identifiable {
    private(set) var id = UUID()
    var date = Date()
    let mode: OptimizationMode
    let total: Int
    var references = Set<String>()
    var done = 0
    var unchanged = 0
    var failed = 0
    var stopped = false
    var before: Int64 = 0
    var after: Int64 = 0
    var diskBefore: Int64 = 0
    var diskAfter: Int64 = 0
    var note = ""
    var processed: Int { done + unchanged + failed }
    var complete: Bool { !stopped && processed == total && failed == 0 }
    func restorable(_ stored: [LogItem]) -> [LogItem] {
        guard mode == .compress else { return [] }
        return stored.filter { references.contains($0.reference) }
    }
}

struct OptimizationHistory: Codable {
    var runs = [OptimizationRun]()
    mutating func record(_ run: OptimizationRun) {
        guard run.mode != .simulate else { return }
        runs.removeAll { $0.id == run.id }
        runs.insert(run, at: 0)
        runs = Array(runs.prefix(20))
    }
}

struct SavingsPreview: Codable {
    let fingerprint: String
    let savings: Int64
    let count: Int
    init?(_ run: OptimizationRun, for plan: OptimizationPlan) {
        guard run.mode == .simulate, run.complete, run.total == plan.items.count, run.total > 0 else { return nil }
        fingerprint = plan.fingerprint
        savings = run.before - run.after
        count = run.done
    }
    func matches(_ plan: OptimizationPlan) -> Bool {
        !plan.items.isEmpty && fingerprint == plan.fingerprint && count >= 0 && count <= plan.items.count
            && savings >= 0 && savings <= plan.bytes
    }
}

struct Optimizer {
    let storage: LogStorage
    init(storage: LogStorage = LogStorage()) { self.storage = storage }

    func run(
        plan: OptimizationPlan, mode: OptimizationMode, undo: OptimizationRun? = nil,
        cancelled: () -> Bool = { false }, progress: (OptimizationRun) -> Void = { _ in }
    ) -> OptimizationRun {
        let list = mode == .restore ? undo?.restorable(storage.saved()) ?? [] : plan.items
        var run = OptimizationRun(mode: mode, total: list.count)
        guard !list.isEmpty, mode == .simulate || (mode == .restore ? plan.idle : plan.canApply) else {
            run.stopped = true
            run.note = mode == .restore ? "Sin copias coincidentes o aplicaciones en uso." : plan.explanation
            return run
        }
        for item in list {
            if cancelled() {
                run.stopped = true
                run.note = "Detenido entre archivos. Se conservan las operaciones verificadas."
                break
            }
            do {
                try autoreleasepool {
                    if mode == .simulate {
                        run.after += try storage.preview(item)
                    } else {
                        let change = try storage.change(item, restore: mode == .restore)
                        run.after += change.output.bytes
                        run.diskBefore += change.beforeBlocks
                        run.diskAfter += change.afterBlocks
                        run.references.insert(mode == .compress ? change.output.reference : item.reference)
                    }
                    run.before += item.bytes
                    run.done += 1
                }
            } catch StorageIssue.saving {
                run.unchanged += 1
            } catch {
                run.failed += 1
                run.note =
                    (error as? StorageIssue)?.rawValue ?? (error as? ReadFailure)?.rawValue
                    ?? "No se pudo completar la operación. Revisa los permisos y el espacio disponible."
                run.stopped = true
            }
            progress(run)
            if run.stopped { break }
        }
        return run
    }
}
