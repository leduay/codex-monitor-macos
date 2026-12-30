import Foundation
import SQLite3

@main struct Checks {
    static func main() throws {
        if CommandLine.arguments.contains("--mcp") {
            guard let home = ProcessInfo.processInfo.environment["CODEX_HOME"], home.hasPrefix("/private/tmp/"),
                let id = CommandLine.arguments.last, id.hasPrefix("--monitor-id=")
            else { exit(1) }
            MonitorBridge(
                store: AssistantStore(directory: URL(fileURLWithPath: home).appendingPathComponent("test-state")),
                registrationID: String(id.dropFirst("--monitor-id=".count))
            ).serve()
            return
        }
        setbuf(stdout, nil)
        let fm = FileManager.default
        let root = URL(fileURLWithPath: "/private/tmp").appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        func make(_ name: String) throws -> URL {
            let path = root.appendingPathComponent(name)
            try fm.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 65, count: 16384).write(to: path)
            return path
        }
        let a = try make(".codex/sessions/2026/12/28/one.jsonl")
        let b = try make(".codex/archived_sessions/two.jsonl.zst")
        _ = try make(".codex/thread_history_1.sqlite-wal")
        _ = try make("Library/Caches/Codex/Default/Partitions/codex-browser-app/Cache/f")
        _ = try make("Library/Application Support/Codex/Default/Partitions/codex-browser-app/Cookies")
        _ = try make("Library/Application Support/Codex/Default/Partitions/codex-mcp-app-sandbox1/IndexedDB/f")
        try fm.linkItem(at: a, to: a.deletingLastPathComponent().appendingPathComponent("another.jsonl"))
        try fm.createSymbolicLink(at: root.appendingPathComponent(".codex/loop"), withDestinationURL: root)
        try fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: 0)], ofItemAtPath: b.path)
        var db: OpaquePointer?
        precondition(sqlite3_open(root.appendingPathComponent(".codex/state_5.sqlite").path, &db) == SQLITE_OK)
        precondition(
            sqlite3_exec(
                db,
                "CREATE TABLE threads(rollout_path,cwd); INSERT INTO threads VALUES ('\(b.path.dropLast(4))','/example')",
                nil, nil, nil) == SQLITE_OK)
        sqlite3_close(db)
        let result = Scanner(root.path).run(system: false)
        precondition(result.indexOK && result.projects["/example"]?.files.count == 1)
        precondition(result.skipped == 1 && result.buckets[.sessions]?.count == 1)
        precondition(result.buckets[.archive]!.old > 0 && result.buckets[.sessions]!.old == 0)
        precondition(result.buckets[.browser]?.count == 1 && result.buckets[.mcp]?.count == 1)
        precondition(result.buckets[.history]?.count == 1 && !Kind.history.review && !Kind.browser.review)
        precondition(result.sum(Set(Kind.allCases.filter(\.review))) == result.buckets[.browserCache]?.bytes)
        let report = String(decoding: try result.report(), as: UTF8.self)
        precondition(!report.contains(root.path) && !report.contains("example") && !report.contains("Cookies"))
        func job(_ id: Int, _ p: Int, _ name: String) -> Job { Job(id: id, parent: p, rss: 0, cpu: 0, path: name) }
        let jobs = related([
            job(4, 3, "node"), job(3, 2, "helper"), job(2, 1, "/Applications/ChatGPT.app/Contents/MacOS/ChatGPT"),
            job(5, 1, "node"),
        ])
        precondition(jobs.count == 3)
        print(
            "OK · Índice, asignación, enlaces, antigüedad, perfil, caché, MCP, historial, privacidad e hijos de procesos"
        )
        try recoveryChecks(root)
        try sessionChecks(root)
        try logChecks(root)
        try optimizerChecks(root)
        try largeBackup(root)
        try bridgeChecks()
        try assistantChecks(root)
        try changeChecks()
        try rendererChecks()
        trendChecks()
        try processChecks()
        try activityChecks()
        try siteChecks(root)
    }
}
