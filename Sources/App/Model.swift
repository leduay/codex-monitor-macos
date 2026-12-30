import Charts
import Combine
import SwiftUI

class Model: ObservableObject {
    enum Measurement { case normal, startActivity, finishActivity }
    @Published var siteBaseline: WebStorage?
    @Published var siteBaselineDate: Date?
    @Published var activityKind = ActivityKind.browsing
    @Published var activity: ActivityRun?
    @Published var activityResult: ActivityResult?
    @Published var activityArchive = ActivityArchive()
    @Published var activityNotice = ""
    @Published var pauseInventory = true
    @Published var activityAuto = true
    @Published var activityExpired = false
    var inventoryPaused: Bool { activity != nil && !activityExpired && pauseInventory }
    @Published var lastPulseCost: ScanCost?
    @Published var scanCost: ScanCost?
    @Published var samplingActivity = false
    @Published var audit = Audit() { didSet { updateOptimization() } }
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
    @Published var reviewCatalog = ReviewCatalog()
    @Published var showSessionNames = false
    @Published var reviewQuery = ReviewQuery()
    @Published var sessionPlan = SessionPlan()
    @Published var reviewNotice = ""
    func reviewProject(_ id: String?) {
        reviewQuery = ReviewQuery(days: id == nil ? 30 : 0, folder: id)
        page = .sessions
    }
    func protect(_ key: String) {
        sessionPlan.togglePin(key, in: reviewCatalog)
        defaults.set(Array(sessionPlan.pins), forKey: "sessionProtection")
    }
    @Published var fileFilter = "Todas"
    @Published var sheet: SessionAction?
    let assistant = AssistantStore()
    @Published var assistantReview: UUID?
    @Published var assistantNotice = ""
    @Published var proposal: AssistantProposal?
    func readProposal() {
        do {
            var current = try assistant.read().proposal
            current?.validate(now: Date())
            proposal = current
        } catch { proposal = nil }
    }
    func recoverProposal() {
        if let item = try? assistant.read().proposal, item.status == .running,
            NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
                .count == 1
        {
            _ = try? assistant.change { data in
                guard data.proposal?.id == item.id, data.proposal?.status == .running else { return }
                data.proposal?.status = item.verified > 0 ? .partial : .interrupted
            }
        }
        readProposal()
    }
    @Published var optimizerOpen = false
    @Published var historyOpen = false
    @Published var logExclusions = Set<String>() { didSet { updateOptimization() } }
    @Published var logPreview: SavingsPreview?
    @Published var logHistory = OptimizationHistory()
    private(set) var optimization = OptimizationPlan(Audit(), protected: false)
    private func updateOptimization() {
        optimization = OptimizationPlan(audit, protected: locked.contains(.logs), excluding: logExclusions)
    }
    func exclude(_ item: LogItem) {
        if !logExclusions.insert(item.reference).inserted { logExclusions.remove(item.reference) }
        defaults.set(Array(logExclusions), forKey: "logExclusions")
    }
    func recordOptimization(_ run: OptimizationRun) {
        guard run.mode != .simulate else { return }
        logHistory.record(run)
        defaults.set(try? JSONEncoder().encode(logHistory), forKey: "logHistory")
    }
    func openOptimizer(history: Bool = false, proposalID: UUID? = nil) {
        guard !scanning && !working else { return }
        assistantReview = proposalID
        assistantNotice = ""
        historyOpen = history
        optimizerOpen = true
    }
    @Published var logPending: LogItem?
    @Published var logRestoring = false
    @Published var working = false
    @Published var status = ""
    @Published var locked: Set<Kind> = [] { didSet { updateOptimization() } }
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
        guard
            !working && !scanning
                && (restore || (!locked.contains(.logs) && !logExclusions.contains(item.reference)))
        else { return }
        working = true
        status = ""
        DispatchQueue.global(qos: .utility).async {
            let response: String
            do {
                try LogStorage().change(item, restore: restore)
                if restore { try? self.assistant.recordRestore([item.reference]) }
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
        logExclusions = Set(defaults.stringArray(forKey: "logExclusions") ?? [])
        if let data = defaults.data(forKey: "logPreview") {
            logPreview = try? JSONDecoder().decode(SavingsPreview.self, from: data)
        }
        if let data = defaults.data(forKey: "logHistory"),
            let value = try? JSONDecoder().decode(OptimizationHistory.self, from: data)
        {
            logHistory = value
        }
        sessionPlan.pins = Set(defaults.stringArray(forKey: "sessionProtection") ?? [])
        activityArchive = ActivityArchive(data: defaults.data(forKey: "activitySummaries"))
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

    func rememberSites() {
        guard audit.sample.issues == 0 else { return }
        siteBaseline = audit.sites
        siteBaselineDate = audit.sample.id
    }

    func storeActivity(_ item: ActivityResult, remove: Bool = false) {
        var archive = activityArchive
        if remove { archive.remove(item.id) } else { archive.insert(item) }
        guard let data = try? archive.data() else {
            activityNotice = "No se pudo preparar el historial local."
            return
        }
        defaults.set(data, forKey: "activitySummaries")
        activityArchive = archive
    }

    func pulse() {
        guard let id = activity?.id, !scanning, !samplingActivity, !working, !measuringProcesses else { return }
        samplingActivity = true
        DispatchQueue.global(qos: .utility).async {
            var measurement = Audit()
            let measured = ScanCost.measure { measurement.measureSystem(home: NSHomeDirectory()) }
            let cost = ScanCost(
                seconds: measured.elapsed, cpu: measured.cpu, resident: measurement.monitorRSS, files: 0)
            let point = Pulse(measurement.sample)
            DispatchQueue.main.async {
                self.samplingActivity = false
                if self.activity?.id == id {
                    self.lastPulseCost = cost
                    self.activity?.record(point)
                }
            }
        }
    }

    func refresh(_ action: Measurement = .normal, fromOptimizer: Bool = false) {
        guard !scanning && !working && sheet == nil && (!optimizerOpen || fromOptimizer) else { return }
        if action == .startActivity && activity != nil { return }
        if action == .finishActivity && (activity == nil || samplingActivity) { return }
        scanning = true
        DispatchQueue.global(qos: .utility).async {
            let measured = ScanCost.measure {
                let audit = Scanner().run(trackingStarts: true, sites: true)
                return (audit, ReviewCatalog(audit.ranked, at: audit.sample.id))
            }
            let (result, catalog) = measured.value
            let cost = ScanCost(
                seconds: measured.elapsed, cpu: measured.cpu, resident: result.monitorRSS,
                files: result.buckets.values.reduce(0) { $0 + $1.count })
            DispatchQueue.main.async {
                if self.startingSizes == nil && result.indexOK {
                    self.startingSizes = result.projects.mapValues(\.bytes)
                }
                self.scanSeconds = cost.seconds
                self.scanCost = cost
                self.processWatch.record(result.jobs, at: result.sample.id)
                self.audit = result
                self.reviewCatalog = catalog
                let previousCount = self.sessionPlan.chosen.count
                self.sessionPlan.reconcile(catalog)
                let removed = previousCount - self.sessionPlan.chosen.count
                if removed > 0 {
                    self.reviewNotice =
                        "Sesiones retiradas de la selección por cambios o falta de disponibilidad · \(removed)"
                }
                if self.siteBaseline == nil { self.rememberSites() }
                switch action {
                case .startActivity:
                    self.activityExpired = false
                    self.activity = ActivityRun(kind: self.activityKind, start: result.sample)
                    self.activityResult = nil
                    self.activityNotice = ""
                case .finishActivity:
                    if let summary = self.activity?.finish(result.sample) {
                        self.activityResult = summary
                        self.activity = nil
                        self.activityNotice = ""
                    } else {
                        self.activityNotice =
                            "La hora cambió durante la medición. Reintenta o descarta esta actividad."
                    }
                case .normal: self.activity?.record(Pulse(result.sample))
                }
                self.scanning = false
                self.samples = SampleHistory.adding(result.sample, to: self.samples)
                self.defaults.set(try? JSONEncoder().encode(self.samples), forKey: "samples")
            }
        }
    }
}
