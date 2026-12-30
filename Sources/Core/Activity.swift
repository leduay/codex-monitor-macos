import Foundation

enum ActivityKind: String, Codable, CaseIterable {
    case browsing = "Navegación"
    case agents = "Agentes"
    case tools = "Complementos y MCP"
    case mixed = "Trabajo mixto"
}

struct Pulse: Identifiable {
    let id: Date
    let render: Int64?
    let group: Int64?
    let swap: Int64?
    let free: Int64?
    let capacity: Int64?

    init(_ sample: Sample) {
        id = sample.id
        render = sample.codexRenderers?.rss
        group = sample.rss
        swap = sample.swap
        free = sample.free
        capacity = sample.capacity
    }
}

struct ActivityResult: Codable, Identifiable {
    let id: UUID
    let kind: ActivityKind
    let start: Sample
    let end: Sample
    let count: Int
    let peakRender: Int64?
    let peakGroup: Int64?
    let peakSwap: Int64?
    let minimumFree: Int64?
    let incomplete: Int
    var comparison: StorageComparison? { StorageComparison(previous: start, current: end) }
    var duration: String {
        let seconds = Int(max(0, end.id.timeIntervalSince(start.id)))
        return "\(seconds / 60) min \(seconds % 60) s"
    }
    var renderChange: Int64? {
        guard let a = start.codexRenderers?.rss, let b = end.codexRenderers?.rss else { return nil }
        return b - a
    }
    var swapChange: Int64? {
        guard let a = start.swap, let b = end.swap else { return nil }
        return b - a
    }
    var advice: [Finding] {
        var items: [Finding] = []
        if incomplete > 0 {
            items.append(
                Finding(
                    id: "missing", title: "Faltan datos en \(incomplete) lecturas",
                    body:
                        "Los extremos solo incluyen valores observados. Repite la actividad si necesitas comparar los picos.",
                    category: nil))
        }
        if let renderChange, renderChange >= GiB / 4 {
            items.append(
                Finding(
                    id: "rss", title: "El renderizado terminó \(size(renderChange)) por encima del inicio",
                    body:
                        "Revisa los procesos que siguen creciendo y repite la medición cuando acaben las tareas. La caché en disco se mide aparte.",
                    category: nil))
        } else if let peakRender, let last = end.codexRenderers?.rss, let first = start.codexRenderers?.rss,
            peakRender - max(last, first) >= GiB / 4
        {
            items.append(
                Finding(
                    id: "peak", title: "El pico de renderizado bajó antes del final",
                    body:
                        "El máximo observado fue \(size(peakRender)). Compara otra actividad parecida antes de intervenir.",
                    category: nil))
        }
        if let signal = comparison?.swapCoincidence {
            items.append(signal)
        } else if let swapChange, swapChange >= GiB / 4 {
            items.append(
                Finding(
                    id: "swap", title: "El swap del Mac creció \(size(swapChange))",
                    body:
                        "Consulta la presión de memoria del sistema. El intercambio incluye otras aplicaciones y puede coincidir con una caída del espacio libre.",
                    category: nil))
        }
        if let comparison {
            if let largest = comparison.rows.filter({ $0.difference >= GiB / 16 }).max(by: {
                $0.difference < $1.difference
            }) {
                items.append(
                    Finding(
                        id: "growth", title: "\(largest.kind.rawValue) sumó \(size(largest.difference))",
                        body: largest.kind.advice, category: largest.kind))
            }
            if comparison.swapCoincidence == nil, let residual = comparison.residual, residual >= GiB / 4 {
                items.append(
                    Finding(
                        id: "outside", title: "\(size(residual)) de ocupación sin atribuir",
                        body:
                            "Queda espacio ocupado fuera del cambio neto medido en Codex. Comprueba el swap, las descargas y otras apps. Evita sumar de nuevo el swap al disco.",
                        category: nil))
            }
        } else {
            items.append(
                Finding(
                    id: "partial", title: "Inventarios sin comparación fiable",
                    body:
                        "Comprueba la fecha y las incidencias de lectura. No se calcula el crecimiento por categoría.",
                    category: nil))
        }
        if items.isEmpty {
            items.append(
                Finding(
                    id: "quiet", title: "Sin cambios destacados según los umbrales",
                    body:
                        "Compara con otra ejecución de la misma tarea. Los picos entre lecturas pueden pasar inadvertidos.",
                    category: nil))
        }
        return items
    }
}

struct ActivityRun {
    let id = UUID()
    let kind: ActivityKind
    let start: Sample
    private(set) var points: [Pulse] = []
    private(set) var count = 0
    private(set) var incomplete = 0
    private(set) var peakRender: Int64?
    private(set) var peakGroup: Int64?
    private(set) var peakSwap: Int64?
    private(set) var minimumFree: Int64?
    private(set) var sameVolume = true
    static let chartLimit = 120
    static let automaticLimit: TimeInterval = 3600

    init(kind: ActivityKind, start: Sample) {
        self.kind = kind
        self.start = start
        record(Pulse(start))
    }
    func allowsAutomatic(at date: Date) -> Bool {
        let age = date.timeIntervalSince(start.id)
        return age >= 0 && age < Self.automaticLimit
    }
    @discardableResult mutating func record(_ point: Pulse) -> Bool {
        if let last = points.last, point.id <= last.id { return false }
        if point.capacity != start.capacity || point.capacity == nil { sameVolume = false }
        if point.render == nil || point.group == nil || point.swap == nil || point.free == nil
            || point.capacity == nil
        {
            incomplete += 1
        }
        if let n = point.render { peakRender = max(peakRender ?? n, n) }
        if let n = point.group { peakGroup = max(peakGroup ?? n, n) }
        if let n = point.swap { peakSwap = max(peakSwap ?? n, n) }
        if sameVolume, let n = point.free { minimumFree = min(minimumFree ?? n, n) }
        if !sameVolume { minimumFree = nil }
        points.append(point)
        if points.count > Self.chartLimit { points.removeFirst() }
        count += 1
        return true
    }
    mutating func finish(_ end: Sample) -> ActivityResult? {
        guard record(Pulse(end)) else { return nil }
        return ActivityResult(
            id: id, kind: kind, start: start, end: end, count: count,
            peakRender: peakRender, peakGroup: peakGroup, peakSwap: peakSwap, minimumFree: minimumFree,
            incomplete: incomplete)
    }
}

struct ActivityArchive {
    static let limit = 10
    private(set) var entries: [ActivityResult] = []
    init(data: Data? = nil) {
        if let data, let decoded = try? JSONDecoder().decode([ActivityResult].self, from: data) {
            for item in decoded.reversed() { insert(item) }
        }
    }
    mutating func insert(_ item: ActivityResult) {
        remove(item.id)
        entries.insert(item, at: 0)
        if entries.count > Self.limit { entries.removeLast() }
    }
    mutating func remove(_ id: UUID) { entries.removeAll { $0.id == id } }
    func data() throws -> Data { try JSONEncoder().encode(entries) }
}
