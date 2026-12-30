import Foundation
import SQLite3

let GiB: Int64 = 1 << 30
func size(_ n: Int64?) -> String {
    guard let n else { return "—" }
    let v = Double(n)
    for (unit, label) in [(GiB, "GiB"), (GiB / 1024, "MiB"), (1024, "KiB")] where abs(n) >= unit {
        return String(format: abs(n) >= GiB ? "%.2f %@" : "%.1f %@", v / Double(unit), label)
    }
    return "\(n) B"
}
func delta(_ n: Int64, _ before: Int64?) -> String {
    guard let before else { return "—" }
    return (n > before ? "+" : "") + size(n - before)
}
enum Kind: String, CaseIterable, Codable, Identifiable {
    case sessions = "Sesiones"
    case archive = "Sesiones archivadas"
    case history = "Base de historial"
    case recovery = "Recuperación"
    case images = "Imágenes generadas"
    case worktrees = "Worktrees"
    case plugins = "Plugins y habilidades"
    case other = "Otros datos de Codex"
    case browser = "Perfil del navegador"
    case mcp = "Datos de apps MCP"
    case app = "Estado de la aplicación"
    case browserCache = "Caché del navegador"
    case mcpCache = "Caché de apps MCP"
    case appCache = "Caché de la aplicación"
    case update = "Actualizador y otras cachés"
    case logs = "Registros de la aplicación"
    case runtime = "Entornos de ejecución"
    var id: String { rawValue }
    var review: Bool { [.browserCache, .mcpCache, .appCache, .logs].contains(self) }
    var family: String {
        switch self {
        case .sessions, .archive, .history, .recovery: return "Conversaciones"
        case .browser, .mcp, .app: return "Perfiles y estado"
        case .browserCache, .mcpCache, .appCache, .logs: return "Para revisar"
        default: return "Otros recursos"
        }
    }
    var advice: String {
        switch self {
        case .browserCache:
            return
                "En Ajustes › Navegador, revisa Borrar datos de navegación. Si permite elegir solo archivos e imágenes en caché, deja fuera cookies, historial y datos de sitios. El contenido podría volver a descargarse."
        case .appCache, .mcpCache:
            return
                "Incluye archivos temporales y código de interfaces. Cierra tareas antes de cualquier mantenimiento. Usa los controles de la app si permiten aislar la caché. Puede regenerarse."
        case .logs:
            return
                "Útiles para diagnosticar fallos. Revisa la antigüedad antes de decidir. Pueden contener información privada."
        case .browser:
            return
                "Mantén el perfil local. Incluye datos de sitios, almacenamiento web y extensiones. Una copia no garantiza conservar el acceso a una cuenta."
        case .mcp:
            return
                "Datos persistentes de interfaces MCP locales. No mide servidores remotos. Eliminarlos puede restablecer preferencias y accesos."
        case .archive:
            return
                "Archivar conserva archivos locales. Gestiona los hilos desde la aplicación. Retirar archivos a mano puede impedir reabrirlos."
        case .history, .sessions, .recovery:
            return
                "Historial y recuperación pueden depender de varios archivos. Conserva estos datos juntos. No muevas ni compactes las bases en uso."
        case .images:
            return
                "Revisa originales y entregables. Guarda copias verificadas de lo que quieras conservar antes de decidir."
        case .worktrees:
            return
                "Comprueba cambios locales, ramas y chats vinculados antes de usar los controles de Git de la aplicación."
        case .update:
            return
                "Puede incluir una actualización preparada por Sparkle. Revisa si queda una actualización pendiente antes de decidir."
        case .runtime, .plugins:
            return
                "Código y dependencias de herramientas. Revisa los plugins habilitados desde la aplicación. Quitar sus carpetas podría romper tareas."
        case .other:
            return
                "Incluye configuración, índices, bases auxiliares, archivos adjuntos y credenciales. Mantén el conjunto intacto."
        case .app: return "Estado local de la aplicación, componentes y documentos. Mantén estos datos intactos."
        }
    }
}
struct SessionFile: Identifiable {
    let path: String, bytes: Int64, modified: Date, archived: Bool, identity: Identity
    var eligibleSource: Bool = true
    var id: String { path }
}
struct Project: Identifiable {
    var id: String
    var files: [SessionFile] = []
    var bytes: Int64 = 0
    var name: String { id.isEmpty ? "Sin asignar" : (id as NSString).lastPathComponent }
}
struct Bucket {
    var bytes: Int64 = 0, count = 0, old: Int64 = 0
    var parts: [String: Int64] = [:]
    var locations: Set<String> = []
}
struct Job: Identifiable {
    let id: Int, parent: Int, rss: Int64, cpu: Double, path: String
    var started: String? = nil
    var name: String { (path as NSString).lastPathComponent }
    var render: Bool { name.contains("Renderer") }
    var codexRenderer: Bool {
        guard direct else { return false }
        return name == "Codex (Aperitif Renderer)" || name == "Codex Helper (Renderer)"
    }
    var direct: Bool {
        path.contains("/ChatGPT.app/Contents/") || path.contains("/Codex.app/Contents/") || name == "codex"
    }
    var group: String {
        if render { return "Renderizado" }
        if name.lowercased().contains("mcp") { return "Posible MCP" }
        return direct ? "Aplicación" : "Subproceso"
    }
}
func related(_ all: [Job]) -> [Job] {
    var ids = Set(all.filter(\.direct).map(\.id))
    while true {
        let count = ids.count
        for p in all where ids.contains(p.parent) { ids.insert(p.id) }
        if count == ids.count { break }
    }
    return all.filter { ids.contains($0.id) }.sorted { $0.rss > $1.rss }
}
func parseJob(_ line: Substring, trackingStarts: Bool) -> Job? {
    let pathIndex = trackingStarts ? 9 : 4
    let fields = line.split(separator: " ", maxSplits: pathIndex, omittingEmptySubsequences: true)
    guard fields.count == pathIndex + 1, let id = Int(fields[0]), let parent = Int(fields[1]),
        let rss = Int64(fields[2]), rss >= 0, rss <= Int64.max / 1024, let cpu = Double(fields[3])
    else { return nil }
    var job = Job(
        id: id, parent: parent, rss: rss * 1024, cpu: cpu,
        path: String(fields[pathIndex]).trimmingCharacters(in: .whitespaces))
    if trackingStarts && job.codexRenderer {
        guard fields[7].count == 8, fields[7].split(separator: ":").count == 3,
            Int(fields[6]) != nil, Int(fields[8]) != nil
        else { return nil }
        job.started = fields[4...8].joined(separator: " ")
    }
    return job
}

func processes(trackingStarts: Bool = false, observeSelf: ((Int64) -> Void)? = nil) -> [Job]? {
    let task = Process()
    let pipe = Pipe()
    task.executableURL = URL(fileURLWithPath: "/bin/ps")
    let columns = trackingStarts ? "pid=,ppid=,rss=,%cpu=,lstart=,comm=" : "pid=,ppid=,rss=,%cpu=,comm="
    task.arguments = ["-axww", "-o", columns]
    task.environment = ["LC_ALL": "C", "TZ": "UTC"]
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    do { try task.run() } catch { return nil }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    guard task.terminationStatus == 0 else { return nil }
    let parsed: [Job] = String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { line in
        parseJob(line, trackingStarts: trackingStarts)
    }
    guard let own = parsed.first(where: { $0.id == getpid() }) else { return nil }
    observeSelf?(own.rss)
    return related(parsed)
}
struct RendererStats: Codable {
    let count: Int
    let rss: Int64
    let largest: Int64?

    init(_ jobs: [Job]) {
        let matches = jobs.filter(\.codexRenderer)
        count = matches.count
        rss = matches.reduce(0) { $0 + $1.rss }
        largest = matches.map(\.rss).max()
    }
}
struct Sample: Codable, Identifiable {
    var id = Date()
    var capacity: Int64?
    var free: Int64?
    var swap: Int64?
    var rss: Int64?
    var renders: Int?
    var codexRenderers: RendererStats?
    var totals: [String: Int64] = [:]
    var total: Int64 { totals.values.reduce(0, +) }
    var issues = 0
}
struct Audit {
    var sample = Sample()
    var buckets: [Kind: Bucket] = [:]
    var projects: [String: Project] = [:]
    var monitorRSS: Int64?
    var sites = WebStorage()
    var jobs: [Job]?
    var candidates: [LogItem] = []
    var stored: [LogItem] = []
    var skipped = 0
    var indexOK = false
    var ordered: [Kind] { buckets.keys.sorted { buckets[$0]!.bytes > buckets[$1]!.bytes } }
    private(set) var ranked: [Project] = []
    mutating func rankProjects() {
        for id in Array(projects.keys) {
            projects[id]?.files.sort { $0.bytes == $1.bytes ? $0.path < $1.path : $0.bytes > $1.bytes }
        }
        ranked = projects.values.sorted { $0.bytes == $1.bytes ? $0.id < $1.id : $0.bytes > $1.bytes }
    }
    func sum(_ keys: Set<Kind>) -> Int64 { keys.reduce(0) { $0 + (buckets[$1]?.bytes ?? 0) } }
    func report() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        struct Report: Encodable {
            let sample: Sample, projects: Int, files: Int, unassigned: Int, skippedLinksOrMounts: Int
            let indexAvailable: Bool, topFiveBytes: Int64, compressed: Int, renderRSS: Int64?, processes: Int?
        }
        // Keep the finer breakdown local, including for CLI/MCP callers.
        var exported = sample
        exported.codexRenderers = nil
        return try encoder.encode(
            Report(
                sample: exported, projects: projects.keys.filter { !$0.isEmpty }.count,
                files: projects.values.reduce(0) { $0 + $1.files.count },
                unassigned: projects[""]?.files.count ?? 0, skippedLinksOrMounts: skipped, indexAvailable: indexOK,
                topFiveBytes: ranked.filter { !$0.id.isEmpty }.prefix(5).reduce(0) { $0 + $1.bytes },
                compressed: projects.values.reduce(0) { $0 + $1.files.filter { $0.path.hasSuffix(".zst") }.count },
                renderRSS: jobs?.filter(\.render).reduce(0) { $0 + $1.rss }, processes: jobs?.count))
    }
}
private func projectIndex(_ root: String) -> [String: String]? {
    // Only consult the checkpointed main file. Never create a WAL/SHM or load task text.
    guard let names = try? FileManager.default.contentsOfDirectory(atPath: root),
        let name = names.filter({ $0.range(of: "^state_[0-9]+[.]sqlite$", options: .regularExpression) != nil })
            .sorted(by: { $0.localizedStandardCompare($1) == .orderedDescending }).first
    else { return nil }
    let url = URL(fileURLWithPath: root).appendingPathComponent(name)
    var info = stat()
    guard lstat(url.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else { return nil }
    var db: OpaquePointer?
    var stmt: OpaquePointer?
    defer {
        sqlite3_finalize(stmt)
        sqlite3_close(db)
    }
    guard
        sqlite3_open_v2(
            url.absoluteString + "?immutable=1&mode=ro", &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil)
            == SQLITE_OK,
        sqlite3_prepare_v2(db, "SELECT rollout_path, cwd FROM threads", -1, &stmt, nil) == SQLITE_OK
    else { return nil }
    var result: [String: String] = [:]
    while true {
        let code = sqlite3_step(stmt)
        if code == SQLITE_DONE {
            var current = stat()
            guard lstat(url.path, &current) == 0, Identity(info) == Identity(current) else { return nil }
            return result
        }
        guard code == SQLITE_ROW else { return nil }
        if let path = sqlite3_column_text(stmt, 0), let dir = sqlite3_column_text(stmt, 1) {
            result[String(cString: path)] = String(cString: dir)
        }
    }
}
final class Scanner {
    let home: String
    var audit = Audit()
    private var measureSites = false
    private var dirs: [String: String] = [:]
    private var seen = Set<String>()
    private let cutoff = Date().addingTimeInterval(-30 * 86400)
    init(_ home: String = NSHomeDirectory()) { self.home = home }
    private func classify(_ root: Kind, _ parts: [String]) -> (Kind, String, Int) {
        let first = parts[0]
        switch root {
        case .other:
            switch first {
            case "archived_sessions": return (.archive, "Archivadas", 1)
            case "sessions": return (.sessions, parts.count >= 4 ? parts[1] + "-" + parts[2] : "Otras", 1)
            case "session-recovery": return (.recovery, "Recuperación", 1)
            case "generated_images": return (.images, "Imágenes", 1)
            case "worktrees": return (.worktrees, "Repositorios", 1)
            case "skills", "plugins": return (.plugins, parts.count > 2 ? first + " / " + parts[1] : first, 1)
            default:
                if first.hasPrefix("thread_history_") { return (.history, "SQLite y auxiliares", 0) }
                return (.other, parts.count > 1 ? first : "Archivos en la raíz", 0)
            }
        case .app, .appCache:
            let cache = root == .appCache
            if parts.count > 3 && first == "Default" && parts[1] == "Partitions" {
                let browser = parts[2] == "codex-browser-app"
                if browser || parts[2].hasPrefix("codex-mcp-app-sandbox") {
                    let key: Kind = cache ? (browser ? .browserCache : .mcpCache) : (browser ? .browser : .mcp)
                    let label = parts.count > 4 ? parts[3] : "Archivos del perfil"
                    return (key, label, browser ? 3 : 2)
                }
            }
            return (root, parts.count > 1 ? first : "Archivos de aplicación", 0)
        default: return (root, parts.count > 1 ? first : "Otros", 0)
        }
    }
    private func visit(_ base: String, _ root: Kind, _ parts: [String], _ volume: dev_t) {
        let path = parts.isEmpty ? base : base + "/" + parts.joined(separator: "/")
        var st = stat()
        if lstat(path, &st) != 0 {
            if errno != ENOENT || !parts.isEmpty { audit.sample.issues += 1 }
            return
        }
        guard st.st_dev == volume, st.st_mode & S_IFMT != S_IFLNK else {
            audit.skipped += 1
            return
        }
        if st.st_mode & S_IFMT == S_IFDIR {
            if parts.isEmpty && root == .other {
                if let index = projectIndex(base) {
                    dirs = index
                    audit.indexOK = true
                }
            }
            do {
                for child in try FileManager.default.contentsOfDirectory(atPath: path) {
                    visit(base, root, parts + [child], volume)
                }
            } catch { audit.sample.issues += 1 }
            return
        }
        guard !parts.isEmpty, st.st_mode & S_IFMT == S_IFREG else { return }
        if st.st_nlink > 1 && !seen.insert("\(st.st_dev)/\(st.st_ino)").inserted { return }
        let (kind, label, depth) = classify(root, parts)
        let location = depth == 0 ? base : base + "/" + parts.prefix(depth).joined(separator: "/")
        if kind == .logs, let item = LogStorage.candidate(parts.joined(separator: "/"), st) {
            audit.candidates.append(item)
        }
        let bytes = Int64(st.st_blocks) * 512
        if measureSites && kind == .browser { audit.sites.record(parts, bytes: bytes) }
        let modified = Date(timeIntervalSince1970: Double(st.st_mtimespec.tv_sec))
        audit.buckets[kind, default: Bucket()].bytes += bytes
        audit.buckets[kind]!.count += 1
        audit.buckets[kind]!.locations.insert(location)
        audit.buckets[kind]!.parts[label, default: 0] += bytes
        if modified < cutoff { audit.buckets[kind]!.old += bytes }
        if (kind == .sessions || kind == .archive) && (path.hasSuffix(".jsonl") || path.hasSuffix(".jsonl.zst")) {
            // The index can keep the original .jsonl path after automatic compression.
            let alternate = path.hasSuffix(".zst") ? String(path.dropLast(4)) : path + ".zst"
            let dir = dirs[path] ?? dirs[alternate] ?? ""
            audit.projects[dir, default: Project(id: dir)].files.append(
                SessionFile(
                    path: path, bytes: bytes, modified: modified, archived: kind == .archive,
                    identity: Identity(st), eligibleSource: st.st_nlink == 1 && st.st_uid == getuid()))
            audit.projects[dir]!.bytes += bytes
        }
    }
    func run(system: Bool = true, trackingStarts: Bool = false, sites: Bool = false) -> Audit {
        measureSites = sites
        var info = stat()
        guard lstat(home, &info) == 0 else {
            audit.sample.issues += 1
            return audit
        }
        audit.measureSystem(home: home, system: system, trackingStarts: trackingStarts)
        let roots: [(Kind, String)] = [
            (.other, ".codex"), (.runtime, ".cache/codex-runtimes"), (.app, "Library/Application Support/Codex"),
            (.appCache, "Library/Caches/Codex"), (.update, "Library/Caches/com.openai.codex"),
            (.logs, "Library/Logs/com.openai.codex"),
        ]
        for (kind, relative) in roots {
            let base = home + "/" + relative
            guard canonicalParent(URL(fileURLWithPath: base)) else {
                audit.skipped += 1
                continue
            }
            visit(base, kind, [], info.st_dev)
        }
        audit.rankProjects()
        audit.stored = LogStorage(home: home).saved()
        audit.candidates.sort { $0.bytes > $1.bytes }
        for (k, v) in audit.buckets { audit.sample.totals[k.rawValue] = v.bytes }
        return audit
    }
}

extension Audit {
    // Cheap observations never traverse storage or open the project index.
    mutating func measureSystem(home: String, system: Bool = true, trackingStarts: Bool = false) {
        var fs = statfs()
        if statfs(home, &fs) == 0 {
            sample.capacity = Int64(fs.f_blocks) * Int64(fs.f_bsize)
            sample.free = Int64(fs.f_bavail) * Int64(fs.f_bsize)
        }
        if system {
            var swap = xsw_usage()
            var length = MemoryLayout<xsw_usage>.size
            if sysctlbyname("vm.swapusage", &swap, &length, nil, 0) == 0 {
                sample.swap = Int64(swap.xsu_used)
            }
            var own: Int64?
            jobs = processes(trackingStarts: trackingStarts) { own = $0 }
            monitorRSS = own
            sample.rss = jobs?.reduce(0) { $0 + $1.rss }
            sample.renders = jobs?.filter(\.render).count
            sample.codexRenderers = jobs.map(RendererStats.init)
        }
    }
}
