import Foundation

func trendChecks() {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let mib = GiB / 1024
    func reading(_ minute: Int, _ rss: Int64, count: Int = 1) -> Sample {
        let jobs = (0..<count).map { id in
            Job(
                id: id, parent: 0, rss: rss * mib / Int64(count), cpu: 0,
                path: "/Applications/Codex.app/Contents/MacOS/Codex Helper (Renderer)")
        }
        return Sample(
            id: start.addingTimeInterval(Double(minute) * 60), swap: GiB,
            codexRenderers: RendererStats(jobs))
    }
    func series(_ values: [Int64], spacing: Int = 5) -> [Sample] {
        values.enumerated().map { reading($0.offset * spacing, $0.element) }
    }
    let rising = series([1024, 1056, 1184, 1280], spacing: 4)
    let result = RendererTrend(rising)
    precondition(result.sustained && result.points.count == 4 && result.finding != nil)
    precondition(result.summary.contains("12 min") && result.summary.contains("+256"))
    precondition(RendererTrend(Array(rising.prefix(3))).finding == nil)
    precondition(RendererTrend([]).points.isEmpty)
    precondition(!RendererTrend(series([1024, 1055, 1184, 1280])).sustained)
    precondition(!RendererTrend(series([1024, 1088, 1184, 1279])).sustained)
    precondition(!RendererTrend(series([4096, 4200, 4300, 4400])).sustained)
    precondition(!RendererTrend(series([1024, 1024, 1024, 2048])).sustained)
    precondition(!RendererTrend(series([1024, 1500, 1280, 1700])).sustained)
    precondition(!RendererTrend(series([1024, 1200, 1400, 1600], spacing: 1)).sustained)
    precondition(RendererTrend(series([1024, 1200, 1400, 1600], spacing: 75)).sustained)
    precondition(!RendererTrend(series([1024, 1200, 1400, 1600], spacing: 76)).sustained)
    precondition(RendererTrend(rising + [reading(13, 1300)]).sustained)
    precondition(!RendererTrend(rising + [reading(13, 1200)]).sustained)
    precondition(!RendererTrend(rising + [reading(12, 1400)]).sustained)
    precondition(!RendererTrend(rising + [reading(11, 1400)]).sustained)
    precondition(RendererTrend(rising + [reading(17, 0, count: 0)]).points.isEmpty)
    precondition(RendererTrend(rising + [Sample(), reading(18, 1900)]).points.count == 1)
    var missing = rising
    missing[1].codexRenderers = nil
    precondition(RendererTrend(missing).points.count == 2)
    var varied = rising
    varied[3] = reading(12, 1400, count: 2)
    varied[3].swap = nil
    let more = RendererTrend(varied)
    precondition(more.sustained && more.context.contains("—") && more.recommendation.contains("más procesos"))
    var audit = Audit()
    audit.sample = rising[3]
    precondition(
        audit.findings(previous: nil, limit: 10, rendererTrend: result).contains { $0.id == "rendererTrend" })
    audit.sample = reading(16, 900)
    precondition(
        !audit.findings(previous: nil, limit: 10, rendererTrend: result).contains { $0.id == "rendererTrend" })
    print("OK · Tendencia de RSS, umbrales, picos, huecos, datos ausentes y alertas vigentes")
}
