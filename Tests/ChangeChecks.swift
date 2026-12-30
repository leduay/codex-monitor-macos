import Foundation

func changeChecks() throws {
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let old = Sample(
        id: date.addingTimeInterval(-3600), capacity: 256 * GiB, free: 40 * GiB,
        totals: [Kind.sessions.rawValue: 5 * GiB, Kind.logs.rawValue: GiB])
    var now = Sample(
        id: date, capacity: 256 * GiB, free: 36 * GiB,
        totals: [Kind.sessions.rawValue: 6 * GiB, Kind.browserCache.rawValue: 2 * GiB])
    let report = StorageComparison(previous: old, current: now)!
    precondition(report.codex == 2 * GiB && report.disk == 4 * GiB && report.residual == 2 * GiB)
    precondition(report.rows.first?.kind == .browserCache && report.rows.count == 3)
    precondition(report.rows.first(where: { $0.kind == .logs })?.difference == -GiB)
    precondition(report.rows.reduce(0) { $0 + $1.difference } == report.codex)
    precondition(StorageComparison(previous: nil, current: now) == nil)
    precondition(StorageComparison(previous: now, current: old) == nil)
    precondition(StorageComparison(previous: old, current: old) == nil)
    var partial = old
    partial.issues = 1
    precondition(StorageComparison(previous: partial, current: now) == nil)
    precondition(StorageComparison(previous: old, current: partial) == nil)
    let history = [old, partial, now]
    precondition(ComparisonPeriod.hour.select(in: history, pinned: nil)?.issues == 0)
    precondition(ComparisonPeriod.reference.select(in: history, pinned: old)?.id == old.id)
    precondition(ComparisonPeriod.day.select(in: history, pinned: old) == nil)
    precondition(ComparisonPeriod.week.select(in: [now], pinned: nil) == nil)
    precondition(ComparisonPeriod.reference.select(in: [now], pinned: nil) == nil)
    for period in [ComparisonPeriod.hour, .day, .week] {
        var near = old
        near.id = date.addingTimeInterval(-period.seconds! + 300)
        var far = near
        far.id = near.id.addingTimeInterval(-800)
        precondition(period.select(in: [far, near, now], pinned: nil)?.id == near.id)
    }
    var inventory = Audit()
    inventory.sample = now
    inventory.indexOK = true
    let findings = inventory.findings(previous: old, limit: 20)
    precondition(findings.first(where: { $0.id == "growth" })?.category == .browserCache)
    precondition(!inventory.findings(previous: partial, limit: 20).contains { $0.id == "growth" })
    inventory.sample.free = 28 * GiB
    precondition(inventory.findings(previous: old, limit: 20).contains { $0.id == "outside" })

    var retained: [Sample] = []
    for i in 0...2600 {
        let sample = Sample(id: date.addingTimeInterval(Double(i) * 300))
        retained = SampleHistory.adding(sample, to: retained)
    }
    precondition(retained.count <= 768 && retained.count > 576)
    let last = retained.last!.id
    precondition(retained.suffix(576).first!.id == last.addingTimeInterval(-575 * 300))
    precondition(last.timeIntervalSince(retained.first!.id) <= 8 * 86400)
    let week = ComparisonPeriod.week.select(in: retained, pinned: nil)!
    precondition(abs(last.timeIntervalSince(week.id) - 604800) <= 3600)
    precondition(
        ComparisonPeriod.week.select(
            in: [Sample(id: last.addingTimeInterval(-6 * 86400)), retained.last!], pinned: nil) == nil)
    now.free = 42 * GiB
    precondition(StorageComparison(previous: old, current: now)?.disk == -2 * GiB)
    now.capacity = 512 * GiB
    precondition(StorageComparison(previous: old, current: now)?.disk == nil)
    now.free = nil
    precondition(StorageComparison(previous: old, current: now)?.residual == nil)
    now.totals["unknown"] = 100
    precondition(StorageComparison(previous: old, current: now) == nil)
    let encoded = try JSONEncoder().encode(old)
    let decoded = try JSONDecoder().decode(Sample.self, from: encoded)
    precondition(decoded.total == old.total && decoded.id == old.id)
    print("OK · Comparación, aumentos, descensos, categorías nuevas, fechas, lagunas y mediciones parciales")
}
