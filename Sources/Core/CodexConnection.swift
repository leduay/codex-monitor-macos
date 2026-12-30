import CryptoKit
import Foundation

enum LinkAction { case check, connect, disconnect }
enum LinkState: Equatable {
    case available
    case verified(Int)
    case conflict, repair, moved, missing
    var title: String {
        switch self {
        case .available: return "Listo para conectar"
        case .verified: return "Conexión comprobada"
        case .conflict: return "Configuración existente"
        case .repair: return "Conexión incompleta"
        case .moved: return "La app cambió de ubicación"
        case .missing: return "Falta la herramienta de Codex"
        }
    }
}

struct CodexConnection {
    let cli: URL?
    let home: URL
    let binary: URL
    let resources: URL
    let store: AssistantStore
    private let name = "codex-monitor"
    private let fm = FileManager.default
    private var skill: URL { home.appendingPathComponent("skills/codex-monitor") }
    private let members = ["SKILL.md", "agents/openai.yaml"]

    static func locate(app: URL?) -> URL? {
        var paths = [String]()
        if let app {
            paths += [
                app.path + "/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex",
                app.path + "/Contents/Resources/codex",
            ]
        }
        paths += ["/opt/homebrew/bin/codex", "/usr/local/bin/codex", NSHomeDirectory() + "/.local/bin/codex"]
        return paths.first(where: FileManager.default.isExecutableFile(atPath:)).map { URL(fileURLWithPath: $0) }
    }

    // No shell, no user-supplied arguments, no captured error text displayed or retained.
    private func invoke(_ executable: URL, _ arguments: [String], input: Data? = nil) throws -> (Int32, Data) {
        let task = Process()
        task.executableURL = executable
        task.arguments = arguments
        task.environment = [
            "CODEX_HOME": home.path, "HOME": NSHomeDirectory(), "LC_ALL": "C",
            "PATH": "/usr/bin:/bin:/usr/local/bin:/opt/homebrew/bin",
        ]
        task.currentDirectoryURL = URL(fileURLWithPath: NSHomeDirectory())
        let output = Pipe()
        task.standardOutput = output
        task.standardError = output
        let pipe = Pipe()
        task.standardInput = pipe
        try task.run()
        let watchdog = DispatchWorkItem { if task.isRunning { task.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 12, execute: watchdog)
        defer { watchdog.cancel() }
        if let input { try pipe.fileHandleForWriting.write(contentsOf: input) }
        try pipe.fileHandleForWriting.close()
        var bytes = Data()
        while let part = try output.fileHandleForReading.read(upToCount: 8192), !part.isEmpty {
            if bytes.count + part.count > 131072 {
                if task.isRunning { task.terminate() }
                throw AssistantError.cli
            }
            bytes.append(part)
        }
        task.waitUntilExit()
        return (task.terminationStatus, bytes)
    }

    private func command(_ args: [String]) throws -> (Int32, Data) {
        guard let cli else { throw AssistantError.missing }
        return try invoke(cli, args)
    }

    private enum Remote { case absent, owned, other }
    private func registration(_ receipt: Registration?) throws -> Remote {
        let (code, data) = try command(["mcp", "get", name, "--json"])
        if code == 1
            && String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                == "Error: No MCP server named 'codex-monitor' found."
        {
            return .absent
        }
        guard code == 0, let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AssistantError.cli
        }
        guard let receipt, json["name"] as? String == name, json["enabled"] as? Bool == true,
            let transport = json["transport"] as? [String: Any], transport["type"] as? String == "stdio",
            transport["command"] as? String == receipt.binary, transport["args"] as? [String] == receipt.arguments,
            (transport["env_vars"] as? [String] ?? []).isEmpty,
            json.allSatisfy({ ["name", "transport", "enabled"].contains($0.key) || $0.value is NSNull }),
            transport.allSatisfy({
                ["type", "command", "args", "env_vars"].contains($0.key) || $0.value is NSNull
            })
        else { return .other }
        return .owned
    }

    private func bundle(_ folder: URL) throws -> [Data] {
        try members.map { try LocalInput(folder.appendingPathComponent($0).path).bytes(limit: 65536) }
    }

    private func digest(_ files: [Data]) -> String {
        var hash = SHA256()
        for data in files { hash.update(data: Data(SHA256.hash(data: data))) }
        return Data(hash.finalize()).base64EncodedString()
    }

    private func unchanged(_ receipt: Registration) -> Bool {
        guard let files = try? bundle(skill), digest(files) == receipt.skillDigest else { return false }
        return (try? fm.contentsOfDirectory(atPath: skill.path).sorted()) == ["SKILL.md", "agents"]
            && (try? fm.contentsOfDirectory(atPath: skill.appendingPathComponent("agents").path)) == [
                "openai.yaml"
            ]
    }

    private func install(_ files: [Data]) throws {
        let parent = skill.deletingLastPathComponent()
        guard canonicalParent(skill) else { throw AssistantError.skill }
        try fm.createDirectory(
            at: parent, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let temp = parent.appendingPathComponent(".monitor-" + UUID().uuidString)
        guard mkdir(temp.path, 0o700) == 0 else { throw AssistantError.skill }
        var moved = false
        defer { if !moved { cleanup(temp) } }
        guard mkdir(temp.appendingPathComponent("agents").path, 0o700) == 0 else { throw AssistantError.skill }
        for (member, data) in zip(members, files) {
            try data.write(to: temp.appendingPathComponent(member), options: .withoutOverwriting)
        }
        guard renamex_np(temp.path, skill.path, UInt32(RENAME_EXCL)) == 0 else { throw AssistantError.skill }
        moved = true
    }

    private func cleanup(_ directory: URL) {
        for member in members { unlink(directory.appendingPathComponent(member).path) }
        rmdir(directory.appendingPathComponent("agents").path)
        rmdir(directory.path)
    }

    private func uninstall(_ receipt: Registration) throws {
        guard fm.fileExists(atPath: skill.path) else { return }
        guard unchanged(receipt) else { throw AssistantError.skill }
        let temp = skill.deletingLastPathComponent().appendingPathComponent(".retire-" + UUID().uuidString)
        guard renamex_np(skill.path, temp.path, UInt32(RENAME_EXCL)) == 0 else { throw AssistantError.skill }
        guard let files = try? bundle(temp), digest(files) == receipt.skillDigest else {
            _ = renamex_np(temp.path, skill.path, UInt32(RENAME_EXCL))
            throw AssistantError.skill
        }
        cleanup(temp)
    }

    private func probe(_ receipt: Registration) throws -> Int {
        guard receipt.binary == binary.path else { throw AssistantError.probe }
        let lines = [
            #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"monitor-check","version":"1"}}}"#,
            #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#,
            #"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#,
        ]
        let input = Data((lines.joined(separator: "\n") + "\n").utf8)
        let (code, data) = try invoke(binary, receipt.arguments, input: input)
        let responses = try data.split(separator: 10).map {
            try JSONSerialization.jsonObject(with: Data($0)) as? [String: Any]
        }
        guard code == 0, responses.count == 2,
            let handshake = responses[0]?["result"] as? [String: Any],
            let info = handshake["serverInfo"] as? [String: Any], info["name"] as? String == name,
            info["version"] as? String == monitorVersion,
            let list = responses[1]?["result"] as? [String: Any], let tools = list["tools"] as? [[String: Any]]
        else { throw AssistantError.probe }
        let policy = try store.read().access
        let expected = Set(MonitorBridge.names.filter(policy.allows))
        guard Set(tools.compactMap { $0["name"] as? String }) == expected else { throw AssistantError.probe }
        return tools.count
    }

    func perform(_ action: LinkAction) throws -> LinkState {
        if action == .disconnect {
            try store.change { state in
                var permissions = state.access
                permissions.paused = true
                permissions.proposals = false
                state.setAccess(permissions)
            }
        }
        guard cli != nil else { return .missing }
        let config = home.appendingPathComponent("config.toml")
        guard absolutePath(home.path), canonicalParent(config) else { throw AssistantError.conflict }
        var info = stat()
        if lstat(config.path, &info) == 0 {
            guard info.st_mode & S_IFMT == S_IFREG, info.st_uid == getuid(), info.st_nlink == 1 else {
                throw AssistantError.conflict
            }
        } else if errno != ENOENT {
            throw AssistantError.cli
        }
        let receipt = try store.read().registration
        if let receipt, receipt.profile != home.path { return .conflict }
        let remote = try registration(receipt)
        if remote == .other { return .conflict }
        if action == .disconnect {
            guard let receipt else { return .available }
            if remote == .owned {
                guard try registration(receipt) == .owned, try command(["mcp", "remove", name]).0 == 0,
                    try registration(receipt) == .absent
                else { throw AssistantError.cli }
            }
            try uninstall(receipt)
            try store.change { $0.registration = nil }
            return .available
        }
        if let receipt {
            guard remote == .owned, unchanged(receipt) else { return .repair }
            guard receipt.binary == binary.path else { return .moved }
            return .verified(try probe(receipt))
        }
        if fm.fileExists(atPath: skill.path) { return .conflict }
        guard action == .connect else { return .available }
        let files = try members.map { try Data(contentsOf: resources.appendingPathComponent($0)) }
        guard files.allSatisfy({ !$0.isEmpty && $0.count <= 65536 }) else { throw AssistantError.skill }
        let new = Registration(id: UUID(), binary: binary.path, skillDigest: digest(files), profile: home.path)
        let previous = try store.read().access
        try install(files)
        do {
            try store.change { state in
                guard state.registration == nil else { throw AssistantError.conflict }
                state.registration = new
                state.access.paused = false
            }
            guard try registration(nil) == .absent,
                try command(["mcp", "add", name, "--", binary.path] + new.arguments).0 == 0,
                try registration(new) == .owned
            else { throw AssistantError.cli }
            return .verified(try probe(new))
        } catch {
            if let current = try? registration(new) {
                if current == .owned { _ = try? command(["mcp", "remove", name]) }
                if let rolledBack = try? registration(new), rolledBack != .owned {
                    try? uninstall(new)
                    _ = try? store.change { state in
                        if state.registration?.id == new.id {
                            state.registration = nil
                            state.setAccess(previous)
                        }
                    }
                }
            }
            _ = try? store.change { state in
                if state.registration?.id == new.id { state.access.paused = true }
            }
            throw error
        }
    }
}
