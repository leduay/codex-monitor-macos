import Foundation

// These names are sensitive. Nothing in this file is Codable or passed to the reporting bridge.
struct WebStorage {
    struct Entry {
        var bytes: Int64 = 0
        var files = 0
    }
    struct Row: Identifiable {
        let id: String
        let number: Int
        let value: Entry
        let change: Int64?
        func label(reveal: Bool) -> String { reveal ? id : "Sitio \(number)" }
    }
    private(set) var sites: [String: Entry] = [:]
    private var recognized: [String: String] = [:]
    var attributed: Int64 { sites.values.reduce(0) { $0 + $1.bytes } }

    static func origin(_ directory: String) -> String? {
        guard let suffix = [".indexeddb.leveldb", ".indexeddb.blob"].first(where: { directory.hasSuffix($0) })
        else { return nil }
        let parts = directory.dropLast(suffix.count).split(separator: "_", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "http" || parts[0] == "https",
            !parts[1].isEmpty, parts[1].utf8.count <= 253, parts[2].count <= 5,
            let port = UInt16(parts[2]), String(port) == parts[2]
        else { return nil }
        let host = parts[1].lowercased()
        guard parts[1].utf8.allSatisfy({ $0 < 128 }) else { return nil }
        for label in host.split(separator: ".", omittingEmptySubsequences: false) {
            guard !label.isEmpty, label.count <= 63, label.first != "-", label.last != "-",
                label.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" })
            else { return nil }
        }
        let standard = port == 0 || (parts[0] == "https" ? port == 443 : port == 80)
        return "\(parts[0])://\(host)" + (standard ? "" : ":\(port)")
    }

    mutating func record(_ parts: [String], bytes: Int64) {
        guard parts.count >= 6, parts[0] == "Default", parts[1] == "Partitions",
            parts[2] == "codex-browser-app", parts[3] == "IndexedDB"
        else { return }
        let folder = parts[4]
        guard let origin = recognized[folder] ?? Self.origin(folder) else { return }
        recognized[folder] = origin
        sites[origin, default: Entry()].bytes += bytes
        sites[origin]!.files += 1
    }

    func rows(since baseline: WebStorage?, byGrowth: Bool) -> [Row] {
        let keys = Set(sites.keys).union(baseline?.sites.keys.map { $0 } ?? []).sorted()
        let result = keys.enumerated().map { index, key in
            let value = sites[key] ?? Entry()
            return Row(
                id: key, number: index + 1, value: value,
                change: baseline.map { value.bytes - ($0.sites[key]?.bytes ?? 0) })
        }
        return result.sorted {
            if byGrowth, let a = $0.change, let b = $1.change, a != b { return a > b }
            if $0.value.bytes != $1.value.bytes { return $0.value.bytes > $1.value.bytes }
            return $0.number < $1.number
        }
    }
}
