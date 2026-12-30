import Foundation

enum ComparisonPeriod: String, CaseIterable {
    case reference = "Referencia"
    case hour = "1 hora"
    case day = "24 horas"
    case week = "7 días"

    var seconds: TimeInterval? {
        switch self {
        case .reference: return nil
        case .hour: return 3600
        case .day: return 86400
        case .week: return 604800
        }
    }

    // Show a gap instead of silently substituting an unrelated reading after a shutdown.
    func select(in samples: [Sample], pinned: Sample?) -> Sample? {
        guard let now = samples.last else { return nil }
        guard let seconds else { return pinned ?? samples.dropLast().last }
        let target = now.id.addingTimeInterval(-seconds)
        let tolerance = min(3600, max(600, seconds / 10))
        func distance(_ s: Sample) -> TimeInterval { abs(s.id.timeIntervalSince(target)) }
        return samples.dropLast().filter {
            $0.issues == 0 && distance($0) <= tolerance
        }.min { distance($0) < distance($1) }
    }
}

struct CategoryChange: Identifiable {
    let kind: Kind
    let previous: Int64
    let current: Int64
    var id: Kind { kind }
    var difference: Int64 { current - previous }
}

struct StorageComparison {
    let previous: Sample
    let current: Sample
    let rows: [CategoryChange]

    var codex: Int64 { current.total - previous.total }
    var disk: Int64? {
        guard let start = previous.free, let end = current.free,
            let capacity = current.capacity, capacity > 0, capacity == previous.capacity,
            (0...capacity).contains(start), (0...capacity).contains(end)
        else { return nil }
        return start - end
    }
    var residual: Int64? { disk.map { $0 - codex } }

    // A timing clue only. Swap is system-wide and cannot be assigned to this app.
    var swapCoincidence: Finding? {
        guard let used = disk, used >= GiB / 4, abs(codex) <= used / 4,
            let before = previous.swap, let after = current.swap, before >= 0, after > before
        else { return nil }
        let increase = after - before
        guard abs(used - increase) <= used / 4 else { return nil }
        return Finding(
            id: "swapDisk", title: "El swap y la ocupación del disco crecieron a la vez",
            body:
                "El Mac ocupó \(size(used)) más y el swap subió \(size(increase)). Cambio en datos de Codex · \(delta(current.total,previous.total)). Comprueba la presión de memoria antes de revisar cachés. La coincidencia no identifica la causa.",
            category: nil)
    }

    init?(previous: Sample?, current: Sample) {
        guard let previous, previous.id < current.id, previous.issues == 0, current.issues == 0 else {
            return nil
        }
        // A missing key is zero only in a complete inventory with a known category schema.
        let keys = Set(previous.totals.keys).union(current.totals.keys)
        guard keys.isSubset(of: Kind.allCases.map(\.rawValue)) else { return nil }
        self.previous = previous
        self.current = current
        rows = Kind.allCases.filter { keys.contains($0.rawValue) }.map { kind in
            CategoryChange(
                kind: kind, previous: previous.totals[kind.rawValue] ?? 0,
                current: current.totals[kind.rawValue] ?? 0)
        }.sorted {
            if abs($0.difference) != abs($1.difference) { return abs($0.difference) > abs($1.difference) }
            return $0.kind.rawValue < $1.kind.rawValue
        }
    }
}

// Keep the recent window intact. Once it fills, keep one complete reading per older hour
// so a five-minute cadence can still support a seven-day comparison.
enum SampleHistory {
    static let recentLimit = 576
    static let hourlyLimit = 192

    static func adding(_ now: Sample, to history: [Sample]) -> [Sample] {
        let readings = history + [now]
        guard readings.count > recentLimit else { return readings }
        let recent = readings.suffix(recentLimit)
        let cutoff = now.id.addingTimeInterval(-TimeInterval(hourlyLimit * 3600))
        var hours = Set<Int>()
        var older = [Sample]()
        for sample in readings.dropLast(recentLimit).reversed() {
            guard sample.issues == 0, sample.id >= cutoff, sample.id < now.id else { continue }
            let hour = Int(sample.id.timeIntervalSince1970 / 3600)
            if hours.insert(hour).inserted { older.append(sample) }
            if older.count == hourlyLimit { break }
        }
        return Array(older.reversed()) + recent
    }
}

enum SamplingInterval: Int, CaseIterable {
    case five = 5
    case fifteen = 15
    case thirty = 30
    case hour = 60
    var title: String { self == .hour ? "Cada hora" : "Cada \(rawValue) minutos" }
}
