import SwiftUI

func sessionCountText(_ n: Int) -> String {
    n == 1 ? "1 sesión" : "\(n) sesiones"
}

struct SessionReview: View {
    @ObservedObject var model: Model
    private var revealed: Bool { model.showSessionNames }
    private var query: ReviewQuery { model.reviewQuery }
    private var plan: SessionPlan { model.sessionPlan }

    var body: some View {
        let summary = ReviewSummary(model.reviewCatalog, query: query, plan: plan)
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Revisar por antigüedad").font(.title2.bold())
                    Text(
                        "Última modificación del archivo. Las sesiones de menos de 7 días quedan fuera del lote."
                    )
                    .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    model.reviewQuery.search = ""
                    model.showSessionNames.toggle()
                } label: {
                    Label(
                        revealed ? "Ocultar nombres" : "Mostrar nombres",
                        systemImage: revealed ? "eye.slash" : "eye")
                }.help("Solo afecta a esta lista. Las fechas y los tamaños siguen visibles.")
                Button("Restablecer filtros") { model.reviewQuery = ReviewQuery(days: 0) }
            }
            filters
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(
                        "\(sessionCountText(summary.rows.count)) · \(summary.groups == 1 ? "1 proyecto" : "\(summary.groups) proyectos") · \(size(summary.visibleBytes)) en disco"
                    )
                    .font(.headline).monospacedDigit()
                    Text(
                        "\(summary.zstCount) ZST · \(size(summary.zstBytes)) ya comprimidos     \(summary.rows.count - summary.zstCount) JSONL · \(size(summary.visibleBytes - summary.zstBytes))"
                    )
                    .font(.callout).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer()
                Picker("Orden", selection: $model.reviewQuery.oldest) {
                    Text("Mayor tamaño").tag(false)
                    Text("Más antiguas").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 232)
            }
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    let all = summary.visibleSelected == summary.selectable && summary.selectable > 0
                    Toggle(
                        "Seleccionar disponibles",
                        isOn: Binding(
                            get: { all },
                            set: { value in
                                model.sessionPlan.select(summary.rows, on: value)
                            })
                    ).toggleStyle(.checkbox).labelsHidden().disabled(summary.selectable == 0)
                        .help("Marcar o desmarcar las sesiones disponibles (\(summary.selectable))")
                    Text("PROYECTO Y SESIÓN").frame(maxWidth: .infinity, alignment: .leading)
                    Text("MODIFICACIÓN").frame(width: 117, alignment: .leading)
                    Text("EN DISCO").frame(width: 83, alignment: .trailing)
                    Text("ESTADO").frame(width: 132, alignment: .leading)
                    Color.clear.frame(width: 64, height: 1)
                }.font(.caption.bold()).foregroundStyle(.secondary).padding(.horizontal, 14).padding(.vertical, 9)
                Divider()
                if summary.rows.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.text.magnifyingglass").font(.title)
                        Text("Sin sesiones para estos filtros").font(.headline)
                        Button("Ver todas") { model.reviewQuery = ReviewQuery(days: 0) }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(summary.rows) { item in
                                row(item)
                                Divider()
                            }
                        }
                    }.id(query.days.description + query.filter.rawValue + String(query.oldest))
                }
            }.background(.background, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.separator))
            if !model.reviewNotice.isEmpty {
                HStack {
                    Text(model.reviewNotice).font(.callout).foregroundStyle(.orange)
                    Spacer()
                    Button("Entendido") { model.reviewNotice = "" }
                }
            }
            footer(summary)
        }.padding(20)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker("Antigüedad", selection: $model.reviewQuery.days) {
                    Text("Cualquiera").tag(0)
                    ForEach([7, 30, 90, 180, 365], id: \.self) { d in Text("\(d) días o más").tag(d) }
                }.frame(width: 218)
                Toggle("Todo el proyecto", isOn: $model.reviewQuery.wholeProject)
                    .help(
                        "Exigir que hasta la sesión más reciente del proyecto cumpla la antigüedad elegida. Excluye sesiones sin asignar."
                    )
                Spacer()
                if revealed {
                    TextField("Proyecto o ID de sesión", text: $model.reviewQuery.search)
                        .textFieldStyle(.roundedBorder).frame(maxWidth: 285)
                } else {
                    Label("Nombres e ID ocultos", systemImage: "eye.slash").foregroundStyle(.secondary).font(
                        .callout)
                }
            }
            HStack {
                Picker("Filtro", selection: $model.reviewQuery.filter) {
                    ForEach(ReviewFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().pickerStyle(.segmented).frame(maxWidth: 410)
                Spacer()
                Picker("Formato", selection: $model.reviewQuery.compressed) {
                    Text("Formatos").tag(Bool?.none)
                    Text("JSONL").tag(Bool?.some(false))
                    Text("ZST").tag(Bool?.some(true))
                }.labelsHidden().frame(width: 108)
                Picker("Ubicación", selection: $model.reviewQuery.archived) {
                    Text("Ubicaciones").tag(Bool?.none)
                    Text("Sin archivar").tag(Bool?.some(false))
                    Text("Archivadas").tag(Bool?.some(true))
                }.labelsHidden().frame(width: 125)
            }
            if let id = query.folder {
                HStack {
                    Label(
                        id.isEmpty
                            ? "Sin asignar"
                            : (revealed ? (id as NSString).abbreviatingWithTildeInPath : "Proyecto seleccionado"),
                        systemImage: "folder"
                    )
                    .lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Todos los proyectos") { model.reviewQuery.folder = nil }
                }
            }
        }
    }

    private func row(_ item: ReviewEntry) -> some View {
        let title = revealed || item.project.isEmpty ? item.projectName : "Proyecto \(item.folderNumber)"
        let identifier = revealed ? item.shortID : "Sesión \(item.sessionNumber)"
        let reason = item.exclusion(plan.pins)
        let picked = plan.chosen[item.id] != nil
        let pinned = plan.pins.contains(item.sessionPin)
        let group = plan.pins.contains(item.projectPin)
        return HStack(spacing: 10) {
            Toggle(
                "Seleccionar " + identifier,
                isOn: Binding(get: { picked }, set: { model.sessionPlan.select([item], on: $0) })
            )
            .toggleStyle(.checkbox).labelsHidden().disabled(reason != nil)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline).lineLimit(1).truncationMode(.middle).help(
                    revealed ? item.project : title)
                Text(
                    identifier + (item.file.compressed ? " · ZST" : " · JSONL")
                        + (item.file.archived ? " · archivada" : "")
                )
                .lineLimit(1).font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.days == 0 ? "Menos de 1 día" : (item.days == 1 ? "1 día" : "\(item.days) días"))
                    .monospacedDigit()
                Text(item.file.modified, format: .dateTime.day().month().year()).font(.caption).foregroundStyle(
                    .secondary)
            }.frame(width: 117, alignment: .leading)
            Text(size(item.file.bytes)).monospacedDigit().frame(width: 83, alignment: .trailing)
            Text(reason ?? (picked ? "Seleccionada" : "Disponible")).font(.callout)
                .foregroundStyle(pinned || group ? Color.teal : (picked ? Color.accentColor : Color.secondary))
                .frame(width: 132, alignment: .leading)
            HStack(spacing: 12) {
                Button {
                    model.protect(item.sessionPin)
                } label: {
                    Image(systemName: pinned ? "pin.fill" : "pin")
                }
                .buttonStyle(.borderless).help(
                    pinned ? "Quitar protección individual" : "Excluir del lote y recordar esta sesión"
                )
                .accessibilityLabel(pinned ? "Quitar protección de sesión" : "Proteger sesión")
                Menu {
                    if revealed {
                        Button("Leer en esta Mac…") { model.sheet = .preview(item.file) }
                        Button("Crear copia individual…") { model.sheet = .backup(item.file) }
                        Divider()
                    }
                    Button("Ver solo este proyecto") { model.reviewQuery.folder = item.project }
                    if !item.project.isEmpty {
                        Button(group ? "Quitar protección del proyecto" : "Proteger todo el proyecto") {
                            model.protect(item.projectPin)
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Acciones de sesión")
            }.frame(width: 64)
        }.padding(.horizontal, 14).padding(.vertical, 9)
            .background(picked ? Color.accentColor.opacity(0.08) : Color.clear)
    }

    private func footer(_ summary: ReviewSummary) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Selección · \(sessionCountText(summary.selected.count)) · \(size(summary.selectedBytes))")
                    .font(.headline)
                if summary.hidden > 0 {
                    Text("\(summary.hidden) fuera del filtro. Revisa la selección completa.").foregroundStyle(
                        .orange
                    ).font(.callout)
                } else {
                    Text("Originales intactos · 0 B liberados").foregroundStyle(.secondary).font(.callout)
                }
            }
            Spacer()
            if !summary.selected.isEmpty {
                Button("Vaciar selección") { model.sessionPlan.clear() }
            }
            if summary.hidden > 0 {
                Button("Ver selección") { model.reviewQuery = ReviewQuery(days: 0, filter: .selected) }
                    .buttonStyle(.borderedProminent)
            } else {
                Button("Simular y copiar…") {
                    if let batch = try? BatchProjection(summary.selected) { model.sheet = .batch(batch) }
                }.buttonStyle(.borderedProminent).disabled(summary.selected.isEmpty || model.scanning)
            }
        }.panel()
    }
}
