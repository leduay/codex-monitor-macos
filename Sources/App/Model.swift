import Charts
import Combine
import SwiftUI

class Model: ObservableObject {
    @Published var audit = Audit()
    @Published var scanning = false
    @Published var scanSeconds: TimeInterval?
    @Published var period: ComparisonPeriod = .reference
    @Published var includeUnchanged = false
    @Published var expandedCategory: Kind?
    @Published var samples: [Sample] = []
    @Published var baseline: Sample?
    @Published var selected: Set<Kind> = []
    @Published var page: Page? = .home
    @Published var focused: Kind?
    @Published var query = ""
    @Published var filter = "Todos"
    @Published var project: String?
    @Published var byIncrease = false
    private var startingSizes: [String: Int64]?
    func increase(_ p: Project) -> Int64 { p.bytes - (startingSizes?[p.id] ?? 0) }
    @Published var fileFilter = "Todas"
    @Published var sheet: SessionAction?
    @Published var logPending: LogItem?
    @Published var logRestoring = false
    @Published var working = false
    @Published var status = ""
    @Published var locked: Set<Kind> = []
    func setLock(_ kind: Kind) {
        guard kind.review else { return }
        if locked.contains(kind) {
            locked.remove(kind)
        } else {
            locked.insert(kind)
            selected.remove(kind)
        }
        defaults.set(locked.map(\.rawValue), forKey: "locks")
        defaults.set(selected.map(\.rawValue), forKey: "plan")
    }
    func inspect(_ kind: Kind) {
        filter = "Todos"
        focused = kind
        page = .disk
    }
    func applyLog(_ item: LogItem, restore: Bool) {
        guard !working && !scanning && (restore || !locked.contains(.logs)) else { return }
        working = true
        status = ""
        DispatchQueue.global(qos: .utility).async {
            let response: String
            do {
                try LogStorage().change(item, restore: restore)
                response = restore ? "Registro restaurado y verificado." : "Registro comprimido y verificado."
            } catch { response = error.localizedDescription }
            DispatchQueue.main.async {
                self.status = response
                self.working = false
                self.refresh()
            }
        }
    }
    @Published var sortByGrowth = false
    @Published var processWatch = ProcessWatch()
    @Published var measuringProcesses = false
    @Published var orderByChange = false
    @Published var onlyCodexRenderers = false
    @Published var metric = "Libre"
    let defaults = UserDefaults.standard
    init() {
        if let data = defaults.data(forKey: "samples") {
            samples = (try? JSONDecoder().decode([Sample].self, from: data)) ?? []
        }
        if let data = defaults.data(forKey: "baseline") {
            baseline = try? JSONDecoder().decode(Sample.self, from: data)
        }
        locked = Set((defaults.stringArray(forKey: "locks") ?? []).compactMap(Kind.init(rawValue:)))
        selected = Set(
            (defaults.stringArray(forKey: "plan") ?? []).compactMap(Kind.init(rawValue:)).filter(\.review)
        ).subtracting(locked)
    }
    var rendererTrend: RendererTrend { RendererTrend(samples) }
    var referenceSample: Sample? { period.select(in: samples, pinned: baseline) }
    var changes: StorageComparison? { StorageComparison(previous: referenceSample, current: audit.sample) }
    var before: Sample? { changes?.previous }
    var comparisonHint: String {
        if audit.sample.issues > 0 { return "La medición actual está incompleta. Vuelve a medir." }
        guard let ref = referenceSample else {
            if period == .reference { return "Se necesitan dos mediciones para comparar." }
            return "Falta una medición completa para el intervalo de \(period.rawValue). Elige otro período."
        }
        if ref.issues > 0 { return "La referencia está incompleta. Elige otra en Evolución." }
        if ref.id == audit.sample.id { return "Referencia fijada. Vuelve a medir para ver los cambios." }
        return "Las mediciones no son comparables. Elige otra referencia en Evolución."
    }
    func pin(_ value: Sample?) {
        period = .reference
        baseline = value
        if let value {
            defaults.set(try? JSONEncoder().encode(value), forKey: "baseline")
        } else {
            defaults.removeObject(forKey: "baseline")
        }
    }
    func toggle(_ k: Kind) {
        guard k.review && !locked.contains(k) else { return }
        if selected.contains(k) { selected.remove(k) } else { selected.insert(k) }
        defaults.set(selected.map(\.rawValue), forKey: "plan")
    }
    func refreshProcesses() {
        guard !scanning && !working && !measuringProcesses else { return }
        measuringProcesses = true
        DispatchQueue.global(qos: .utility).async {
            let date = Date()
            let jobs = processes(trackingStarts: true)
            DispatchQueue.main.async {
                if !self.scanning && date > self.audit.sample.id {
                    self.processWatch.record(jobs, at: date)
                }
                self.measuringProcesses = false
            }
        }
    }

    func refresh() {
        guard !scanning && !working else { return }
        scanning = true
        DispatchQueue.global(qos: .utility).async {
            let start = ProcessInfo.processInfo.systemUptime
            let result = Scanner().run(trackingStarts: true)
            let elapsed = ProcessInfo.processInfo.systemUptime - start
            DispatchQueue.main.async {
                if self.startingSizes == nil && result.indexOK {
                    self.startingSizes = result.projects.mapValues(\.bytes)
                }
                self.scanSeconds = elapsed
                self.processWatch.record(result.jobs, at: result.sample.id)
                self.audit = result
                self.scanning = false
                self.samples = SampleHistory.adding(result.sample, to: self.samples)
                self.defaults.set(try? JSONEncoder().encode(self.samples), forKey: "samples")
            }
        }
    }
}
