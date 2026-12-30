import CryptoKit
import Foundation

// Raw paths stay in the current inventory. Only digests of explicit pins go into preferences.
struct ReviewEntry: Identifiable {
    let file: SessionFile
    let project: String
    let folderNumber: Int
    let sessionNumber: Int
    let projectName: String
    let projectPin: String
    let sessionPin: String
    let days: Int
    let inactiveDays: Int
    let shortID: String
    var id: String { file.path }

    static func digest(_ value: String) -> String {
        Data(SHA256.hash(data: Data(value.utf8))).base64EncodedString()
    }

    static func folderKey(_ folder: String) -> String { digest("folder/" + folder) }

    init(_ file: SessionFile, project: Project, key: String, inactive: Int, days: Int, folder: Int, number: Int) {
        folderNumber = folder
        sessionNumber = number
        self.file = file
        self.project = project.id
        projectName = project.name
        projectPin = key
        // Keep a pin after archiving or automatic .zst conversion. Equal basenames share a pin.
        let base = (file.path as NSString).lastPathComponent
        let stem = String(base.dropLast(file.compressed ? 10 : 6))
        sessionPin = Self.digest("session/" + stem)
        shortID = String(stem.suffix(8))
        self.days = days
        inactiveDays = inactive
    }

    func exclusion(_ pins: Set<String>) -> String? {
        if pins.contains(projectPin) { return "Proyecto protegido" }
        if pins.contains(sessionPin) { return "Sesión protegida" }
        if days < 7 { return "Reciente" }
        if project.isEmpty { return "Sin asignar" }
        if !file.eligibleSource { return "Acceso limitado" }
        if file.identity.size <= 0 || file.identity.size > Vault.maxBytes { return "Fuera del límite" }
        return nil
    }
}

struct ReviewCatalog {
    let rows: [ReviewEntry]
    let oldestFirst: [Int]
    init(_ projects: [Project] = [], at now: Date = Date()) {
        func age(_ date: Date) -> Int { max(0, Int(now.timeIntervalSince(date) / 86400)) }
        var all = [ReviewEntry]()
        all.reserveCapacity(projects.reduce(0) { $0 + $1.files.count })
        for (i, project) in projects.enumerated() {
            guard let latest = project.files.lazy.map(\.modified).max() else { continue }
            let key = ReviewEntry.folderKey(project.id)
            let inactive = age(latest)
            for file in project.files {
                all.append(
                    ReviewEntry(
                        file, project: project, key: key, inactive: inactive, days: age(file.modified),
                        folder: i + 1, number: all.count + 1))
            }
        }
        all.sort { $0.file.bytes == $1.file.bytes ? $0.id < $1.id : $0.file.bytes > $1.file.bytes }
        rows = all
        oldestFirst = all.indices.sorted { all[$0].file.modified < all[$1].file.modified }
    }
}

enum ReviewFilter: String, CaseIterable {
    case all = "Todas"
    case eligible = "Disponibles"
    case pinned = "Protegidas"
    case selected = "Selección"
}

struct ReviewQuery {
    var days = 30
    var wholeProject = false
    var folder: String?
    var search = ""
    var compressed: Bool?
    var archived: Bool?
    var filter = ReviewFilter.all
    var oldest = false
    func matches(_ row: ReviewEntry, plan: SessionPlan) -> Bool {
        if let folder, row.project != folder { return false }
        if let compressed, row.file.compressed != compressed { return false }
        if let archived, row.file.archived != archived { return false }
        if wholeProject && (row.project.isEmpty || row.inactiveDays < days) { return false }
        guard row.days >= days else { return false }
        switch filter {
        case .all: break
        case .eligible: if row.exclusion(plan.pins) != nil { return false }
        case .pinned: if plan.pins.isDisjoint(with: [row.projectPin, row.sessionPin]) { return false }
        case .selected: if plan.chosen[row.id] == nil { return false }
        }
        return search.isEmpty || row.project.localizedCaseInsensitiveContains(search)
            || row.shortID.localizedCaseInsensitiveContains(search)
    }
}

struct SessionPlan {
    var pins: Set<String> = []
    private(set) var chosen: [String: Identity] = [:]
    mutating func select(_ rows: [ReviewEntry], on: Bool) {
        for row in rows {
            if on && row.exclusion(pins) == nil {
                chosen[row.id] = row.file.identity
            } else {
                chosen.removeValue(forKey: row.id)
            }
        }
    }
    mutating func clear() { chosen.removeAll() }
    mutating func togglePin(_ key: String, in catalog: ReviewCatalog) {
        if !pins.insert(key).inserted { pins.remove(key) }
        reconcile(catalog)
    }
    mutating func reconcile(_ catalog: ReviewCatalog) {
        if chosen.isEmpty { return }
        var keep = [String: Identity]()
        for r in catalog.rows where chosen[r.id] == r.file.identity && r.exclusion(pins) == nil {
            keep[r.id] = r.file.identity
        }
        chosen = keep
    }
}

// Compute all totals in the same pass. Filters affect the list, never the contents of a pending batch.
struct ReviewSummary {
    var rows: [ReviewEntry] = []
    var selected: [SessionFile] = []
    var visibleBytes: Int64 = 0
    var zstCount = 0
    var zstBytes: Int64 = 0
    var selectedBytes: Int64 = 0
    var visibleSelected = 0
    var selectable = 0
    var groups = 0
    var hidden: Int { selected.count - visibleSelected }
    init(_ catalog: ReviewCatalog, query: ReviewQuery, plan: SessionPlan) {
        var projects = Set<String>()
        for i in catalog.rows.indices {
            let row = catalog.rows[query.oldest ? catalog.oldestFirst[i] : i]
            let picked = plan.chosen[row.id] == row.file.identity && row.exclusion(plan.pins) == nil
            if picked {
                selected.append(row.file)
                selectedBytes += row.file.bytes
            }
            guard query.matches(row, plan: plan) else { continue }
            rows.append(row)
            if !row.project.isEmpty { projects.insert(row.project) }
            visibleBytes += row.file.bytes
            if row.file.compressed {
                zstCount += 1
                zstBytes += row.file.bytes
            }
            if row.exclusion(plan.pins) == nil { selectable += 1 }
            if picked { visibleSelected += 1 }
        }
        groups = projects.count

    }
}
