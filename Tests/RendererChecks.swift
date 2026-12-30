import Foundation

func rendererChecks() throws {
    func job(_ id: Int, _ name: String, _ rss: Int64) -> Job {
        Job(id: id, parent: 1, rss: rss, cpu: 0, path: "/Applications/" + name)
    }
    let jobs = [
        job(2, "ChatGPT.app/Contents/MacOS/Codex (Aperitif Renderer)", 42),
        job(3, "Codex.app/Contents/MacOS/Codex Helper (Renderer)", 30),
        job(4, "Other.app/Contents/MacOS/Codex Helper (Renderer)", 99),
        job(5, "ChatGPT.app/Contents/MacOS/ChatGPT Helper (Renderer)", 88),
        job(6, "Codex.app/Contents/MacOS/Codex Helper (GPU)", 200),
    ]
    let stats = RendererStats(jobs)
    precondition(stats.rss == 72 && stats.count == 2 && stats.largest == 42)
    let zero = RendererStats([])
    precondition(zero.count == 0 && zero.rss == 0 && zero.largest == nil)
    let encoder = JSONEncoder()
    let decoder = JSONDecoder()
    let legacy = try decoder.decode(Sample.self, from: encoder.encode(Sample()))
    precondition(legacy.codexRenderers == nil)
    var audit = Audit()
    audit.jobs = jobs
    audit.sample.codexRenderers = stats
    let stored = try decoder.decode(Sample.self, from: encoder.encode(audit.sample))
    precondition(stored.codexRenderers?.rss == 72)
    let report = String(decoding: try audit.report(), as: UTF8.self)
    precondition(!report.contains("codexRenderers") && !report.contains("Aperitif") && !report.contains("pid"))
    print("OK · Renderizado de Codex, historial y límites de exportación")
}
