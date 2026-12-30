import Foundation

/// A local comparison of separated observations, independent of the pinned disk baseline.
struct RendererTrend {
    struct Point {
        let date: Date
        let rss: Int64
        let count: Int
        let swap: Int64?
    }

    static let required = 4
    static let minSpacing: TimeInterval = 4 * 60
    static let maxSpacing: TimeInterval = 75 * 60
    static let minStep = GiB / 32
    static let minGrowth = GiB / 4

    let points: [Point]
    let sustained: Bool

    init(_ history: [Sample]) {
        self.init(
            observations: history.map { sample in
                guard let stats = sample.codexRenderers, stats.count > 0, stats.rss > 0 else { return nil }
                return Point(date: sample.id, rss: stats.rss, count: stats.count, swap: sample.swap)
            })
    }

    init(observations: [Point?]) {
        var selected: [Point] = []
        var latest: Point?
        var dip = false
        // Work backwards so a manual refresh can update the endpoint. Never bridge missing data.
        for observation in observations.reversed() {
            guard let point = observation else { break }
            if let newer = latest {
                guard newer.date > point.date else { break }
                if point.rss - newer.rss >= Self.minStep { dip = true }
            }
            latest = point
            if let anchor = selected.last {
                let elapsed = anchor.date.timeIntervalSince(point.date)
                guard elapsed <= Self.maxSpacing else { break }
                if elapsed < Self.minSpacing { continue }
            }
            selected.append(point)
            if selected.count == Self.required { break }
        }
        points = selected.reversed()
        guard points.count == Self.required, let first = points.first, let last = points.last else {
            sustained = false
            return
        }
        let growth = last.rss - first.rss
        sustained =
            !dip && growth >= Self.minGrowth && Double(growth) >= Double(first.rss) * 0.15
            && zip(points, points.dropFirst()).allSatisfy { $1.rss - $0.rss >= Self.minStep }
    }

    var summary: String {
        guard points.count == Self.required, let first = points.first, let last = points.last else {
            return "Reuniendo mediciones · \(points.count) de \(Self.required)"
        }
        let minutes = Int(last.date.timeIntervalSince(first.date) / 60)
        return
            "\(sustained ? "Aumento sostenido" : "Sin aumento sostenido") · \(delta(last.rss, first.rss)) en \(minutes) min"
    }

    var context: String {
        guard points.count == Self.required, let first = points.first, let last = points.last else {
            return "Se necesitan cuatro mediciones con procesos activos, separadas entre 4 y 75 minutos."
        }
        let swap = first.swap.flatMap { initial in last.swap.map { delta($0, initial) } } ?? "—"
        return "Procesos \(first.count) → \(last.count) · Cambio de swap del Mac \(swap)"
    }

    var recommendation: String {
        guard let first = points.first, let last = points.last, sustained else { return "" }
        if last.count > first.count {
            return "También hay más procesos. Vuelve a medir cuando terminen las tareas antes de abrir otras."
        }
        return
            "Revisa los procesos con mayor RSS y la presión de memoria en Monitor de Actividad. Vuelve a medir al terminar la tarea."
    }

    var finding: Finding? {
        guard sustained else { return nil }
        return Finding(
            id: "rendererTrend", title: "Renderizado de Codex · \(summary)",
            body: "\(context). \(recommendation)", category: nil)
    }
}
