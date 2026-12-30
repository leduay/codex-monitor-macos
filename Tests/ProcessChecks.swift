import Foundation

func processChecks() throws {
    let path = "/Applications/ChatGPT.app/Contents/MacOS/Codex (Aperitif Renderer)"
    let birth = "Mon Jan  5 09:08:07 2026"
    let example = "  14   3  12345  3.9  \(birth)    \(path)"
    let parsed = parseJob(example[...], trackingStarts: true)!
    precondition(parsed.started == "Mon Jan 5 09:08:07 2026" && parsed.path == path)
    precondition(parsed.parent == 3 && parsed.id == 14 && parsed.rss == 12345 * 1024 && parsed.cpu == 3.9)
    let plain = "14 3 12345 3.9 \(path)"
    precondition(parseJob(plain[...], trackingStarts: false)?.path == path)
    precondition(parseJob(plain[...], trackingStarts: false)?.started == nil)
    precondition(parseJob("14 3 12345", trackingStarts: true) == nil)
    let mib = GiB / 1024
    func job(_ pid: Int, _ amount: Int64, _ started: String? = "first") -> Job {
        Job(id: pid, parent: 1, rss: amount * mib, cpu: 0, path: path, started: started)
    }
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    var watch = ProcessWatch()
    func read(_ list: [Job]?, _ minute: Int) {
        watch.record(list, at: date.addingTimeInterval(Double(minute) * 60))
    }
    read([job(1, 400), job(2, 300), job(3, 50)], 0)
    precondition(watch.previous == nil && watch.newCount == 0 && watch.rows.allSatisfy { $0.difference == nil })
    read([job(4, 700), job(2, 380), job(1, 350), job(3, 100, "second")], 5)
    precondition(watch.retainedChange == 30 * mib && watch.arrivals == 800 * mib && watch.departures == 50 * mib)
    precondition(watch.newCount == 2 && watch.departedCount == 1 && watch.rows.last?.isNew == true)
    precondition(watch.sortedRows(byChange: true).map(\.id) == [2, 1, 4, 3])
    precondition(watch.sortedRows(byChange: false).first?.id == 4)
    read([job(1, 450), job(2, 480)], 10)
    read([job(1, 600), job(2, 600)], 15)
    precondition(watch.rows.last?.observations == 4)
    precondition(watch.sustainedCount == 1 && watch.rows.last?.sustained == true)
    read([job(2, 900, "different")], 20)
    precondition(watch.sustainedCount == 0 && watch.rows.first?.difference == nil)
    read([], 25)
    precondition(watch.departures == 900 * mib && watch.rows.isEmpty)
    read([job(2, 900)], 30)
    precondition(watch.newCount == 1)
    read(nil, 35)
    precondition(watch.date == nil && watch.jobs == nil)
    read([job(2, 500)], 40)
    precondition(watch.previous == nil && watch.newCount == 0)
    read([job(2, 800)], 116)
    precondition(watch.previous == nil && watch.departures == 0)
    read([job(2, 900)], 115)
    precondition(watch.previous == nil)
    read([job(2, 900, nil)], 120)
    precondition(watch.date == nil)
    var audit = Audit()
    audit.jobs = [parsed]
    let exported = String(decoding: try audit.report(), as: UTF8.self)
    precondition(!exported.contains("09:08:07") && !exported.contains("Aperitif") && !exported.contains("started"))
    print(
        "OK · Identidad, PID reutilizado, variación, orden, procesos nuevos y ausentes, interrupciones y privacidad"
    )
}
