import Charts
import Combine
import SwiftUI

extension Dashboard {
    var projects: some View {
        let found = audit.ranked.filter {
            model.query.isEmpty || $0.id.localizedCaseInsensitiveContains(model.query)
                || $0.name.localizedCaseInsensitiveContains(model.query)
        }
        let items = model.byIncrease ? found.sorted { model.increase($0) > model.increase($1) } : found
        let chosen = items.first(where: { $0.id == model.project }) ?? items.first
        return VStack(alignment: .leading) {
            HStack {
                TextField("Buscar por carpeta", text: $model.query).textFieldStyle(.roundedBorder)
                Picker("Orden", selection: $model.byIncrease) {
                    Text("Tamaño").tag(false)
                    Text("Cambio desde apertura").tag(true)
                }.pickerStyle(.segmented).frame(width: 305)
            }.padding(.horizontal)
            Text(
                "\(items.count) grupos · \(size(items.reduce(0){$0+$1.bytes})) en sesiones · \(size(items.prefix(5).reduce(0){$0+$1.bytes})) en los primeros cinco"
            ).font(.headline).padding(.horizontal)
            Text(
                "Agrupación por carpeta del índice local. Solo mide archivos de sesión. Los cambios recientes pueden aparecer sin asignar."
            ).font(.callout).foregroundStyle(.secondary).padding(.horizontal)
            HStack(spacing: 0) {
                List(items, selection: Binding(get: { chosen?.id }, set: { model.project = $0 })) { p in
                    VStack(alignment: .leading) {
                        Text(p.name).bold().lineLimit(1).truncationMode(.middle)
                        Text("\(size(p.bytes)) · \(p.files.count) archivos").foregroundStyle(.secondary)
                        if model.byIncrease || model.increase(p) != 0 {
                            Text(delta(model.increase(p), 0)).font(.caption).monospacedDigit()
                        }
                    }.tag(p.id).padding(.vertical, 3).help(p.id)
                }.frame(minWidth: 245, maxWidth: 305)
                Divider()
                if let p = chosen {
                    projectPanel(p)
                } else {
                    Text("Sin coincidencias").frame(maxWidth: .infinity)
                }
            }
        }.padding(.top, 12)
    }
    func projectPanel(_ p: Project) -> some View {
        let files = p.files.filter { f in
            switch model.fileFilter {
            case "Comprimidas": return f.compressed
            case "Archivadas": return f.archived
            case "JSONL": return !f.compressed
            default: return true
            }
        }
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(p.id.isEmpty ? p.name : (p.id as NSString).abbreviatingWithTildeInPath).font(.headline)
                    .textSelection(.enabled).lineLimit(2)
                Text(
                    "Zstandard (.zst) reduce el tamaño del historial. Puedes leer una sesión localmente sin descomprimirla en el disco."
                ).foregroundStyle(.secondary).lineLimit(3)
                Picker("Sesiones", selection: $model.fileFilter) {
                    ForEach(["Todas", "Comprimidas", "JSONL", "Archivadas"], id: \.self) { Text($0) }
                }.pickerStyle(.segmented).labelsHidden()
                HStack {
                    Text("\(files.count) sesiones · \(size(files.reduce(0){$0+$1.bytes}))").font(.callout.bold())
                    Spacer()
                    Button("Revisar por edad") { model.reviewProject(p.id) }
                    if !p.id.isEmpty {
                        let key = ReviewEntry.folderKey(p.id)
                        let pinned = model.sessionPlan.pins.contains(key)
                        Button {
                            model.protect(key)
                        } label: {
                            Label(pinned ? "Desproteger" : "Proteger", systemImage: pinned ? "pin.fill" : "pin")
                        }.help("Excluir todas las sesiones del proyecto de la selección por lotes")
                    }
                }
            }.padding(.horizontal)
            List(files) { file in
                HStack(spacing: 12) {
                    Image(systemName: file.compressed ? "doc.zipper" : "doc.text").font(.title2).foregroundStyle(
                        .indigo)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Sesión · " + file.shortID).bold().help(file.path)
                        Text(dateText(file.modified) + (file.archived ? " · archivada" : "")).font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(file.compressed ? "ZST" : "JSONL").font(.caption.bold()).foregroundStyle(.secondary)
                    Text(size(file.bytes)).monospacedDigit().frame(minWidth: 68, alignment: .trailing)
                    Button("Leer") { model.sheet = .preview(file) }.buttonStyle(.bordered).help(
                        "Mostrar mensajes de esta sesión en este equipo")
                    Menu {
                        Button("Crear copia cifrada…") { model.sheet = .backup(file) }
                        Button("Mostrar en Finder") { reveal(file.path) }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }.menuStyle(.borderlessButton).fixedSize().help("Acciones de sesión")
                }.padding(.vertical, 6)
            }.overlay { if files.isEmpty { Text("Sin sesiones en este filtro").foregroundStyle(.secondary) } }
        }.frame(minWidth: 420, minHeight: 220).padding(.top, 14)
    }
}
