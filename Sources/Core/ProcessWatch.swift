import Foundation

/// Window-local process data. Deliberately excluded from Sample, preferences and reports.
struct ProcessWatch {
    private struct Identity: Hashable {
        let pid: Int
        let started: String
        let name: String

        init?(_ job: Job) {
            guard job.codexRenderer, let start = job.started, !start.isEmpty else { return nil }
            pid = job.id
            started = start
            name = job.name
        }
    }

    struct Row: Identifiable {
        let job: Job
        let difference: Int64?
        let isNew: Bool
        let sustained: Bool
        let observations: Int
        var id: Int { job.id }
    }

    private var history: [Identity: [RendererTrend.Point]] = [:]
    private(set) var jobs: [Job]?
    private(set) var date: Date?
    private(set) var previous: Date?
    private(set) var rows: [Row] = []
    private(set) var arrivals: Int64 = 0
    private(set) var departures: Int64 = 0
    private(set) var departedCount = 0

    var retainedChange: Int64 { rows.compactMap(\.difference).reduce(0, +) }
    var newCount: Int { rows.filter(\.isNew).count }
    var sustainedCount: Int { rows.filter(\.sustained).count }

    mutating func record(_ current: [Job]?, at time: Date) {
        guard let current else {
            self = ProcessWatch()
            return
        }
        let renderers = current.filter(\.codexRenderer)
        let identities = renderers.compactMap(Identity.init)
        guard identities.count == renderers.count, Set(identities).count == identities.count else {
            self = ProcessWatch()
            return
        }
        let valid = date.map { time > $0 && time.timeIntervalSince($0) <= RendererTrend.maxSpacing } ?? false
        previous = valid ? date : nil
        if !valid { history.removeAll() }
        jobs = current
        date = time
        var next: [Identity: [RendererTrend.Point]] = [:]
        var updated: [Row] = []
        arrivals = 0
        for (key, job) in zip(identities, renderers) {
            var readings = history.removeValue(forKey: key) ?? []
            let difference = readings.last.map { job.rss - $0.rss }
            let isNew = valid && readings.isEmpty
            if isNew { arrivals += job.rss }
            readings.append(.init(date: time, rss: job.rss, count: 1, swap: nil))
            if readings.count > 64 { readings.removeFirst() }
            next[key] = readings
            let trend = RendererTrend(observations: readings)
            updated.append(
                Row(
                    job: job, difference: difference, isNew: isNew, sustained: trend.sustained,
                    observations: trend.points.count))
        }
        departedCount = history.count
        departures = history.values.reduce(0) { $0 + ($1.last?.rss ?? 0) }
        history = next
        rows = updated
    }

    func sortedRows(byChange: Bool) -> [Row] {
        guard byChange else { return rows }
        return rows.sorted {
            let left = $0.difference ?? Int64.min
            let right = $1.difference ?? Int64.min
            return left == right ? $0.job.rss > $1.job.rss : left > right
        }
    }
}
