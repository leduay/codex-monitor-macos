import Charts
import Combine
import SwiftUI

private final class ActivityViewState: ObservableObject {
    @Published var selected: UUID?
    @Published var compare: UUID?
    @Published var metric = "Renderizado"
    @Published var discard = false
    @Published var remove: ActivityResult?
    @Published var replace = false
    @Published var saveFull = false
}

struct ActivityView: View {
    @ObservedObject var model: Model
    @StateObject private var ui = ActivityViewState()
    private var busy: Bool {
        model.working || model.scanning || model.samplingActivity || model.measuringProcesses
    }
    private var archive: [ActivityResult] { model.activityArchive.entries }
    private var shown: ActivityResult? {
        archive.first { $0.id == ui.selected } ?? model.activityResult ?? archive.first
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Medir tarea").font(.title.bold())
                        Spacer()
                        Label("Solo en este Mac", systemImage: "lock.shield").foregroundStyle(.secondary)
                    }
                    if let run = model.activity {
                        running(run)
                    } else {
                        setup
                    }
                    if !model.activityNotice.isEmpty { Text(model.activityNotice).foregroundStyle(.orange) }
                    if model.activity == nil {
                        if let result = shown {
                            results(result).id("result")
                            interpretation(result)
                        } else {
                            welcome
                        }
                    }
                    if !archive.isEmpty { history }
                }.padding(22)
            }
            .onChange(of: ui.selected) { _, _ in scroll.scrollTo("result", anchor: .top) }
            .onChange(of: ui.compare) { _, value in
                if value != nil { scroll.scrollTo("comparison", anchor: .center) }
            }
        }
        .alert("¿Descartar la medición en curso?", isPresented: $ui.discard) {
            Button("Cancelar", role: .cancel) {}
            Button("Descartar", role: .destructive) {
                model.activity = nil
                model.activityNotice = ""
            }
        } message: {
            Text("Se perderán las lecturas de esta tarea. Los inventarios generales se conservan.")
        }
        .alert("¿Empezar sin guardar el último resumen?", isPresented: $ui.replace) {
            Button("Cancelar", role: .cancel) {}
            Button("Empezar sin guardar", role: .destructive) { start() }
        } message: {
            Text("El nuevo seguimiento reemplazará el último resumen temporal.")
        }
        .alert(
            "¿Quitar el resumen del historial?",
            isPresented: Binding(get: { ui.remove != nil }, set: { if !$0 { ui.remove = nil } }),
            presenting: ui.remove
        ) { item in
            Button("Cancelar", role: .cancel) {}
            Button("Quitar", role: .destructive) {
                model.storeActivity(item, remove: true)
                if model.activityResult?.id == item.id { model.activityResult = nil }
                if ui.selected == item.id { ui.selected = nil }
                if ui.compare == item.id { ui.compare = nil }
            }
        } message: { _ in
            Text(
                "Solo se quita este resumen local. Se conservan los inventarios generales y los archivos de Codex."
            )
        }
        .alert("El historial ya contiene diez resúmenes", isPresented: $ui.saveFull) {
            Button("Cancelar", role: .cancel) {}
            Button("Reemplazar el más antiguo", role: .destructive) {
                if let item = model.activityResult { model.storeActivity(item) }
            }
        }
    }

    private func start() {
        ui.selected = nil
        ui.compare = nil
        model.refresh(.startActivity)
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("Actividad", selection: $model.activityKind) {
                    ForEach(ActivityKind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.frame(width: 280)
                Spacer()
                Button {
                    if let item = model.activityResult, !archive.contains(where: { $0.id == item.id }) {
                        ui.replace = true
                    } else {
                        start()
                    }
                } label: {
                    Label("Iniciar medición", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent).disabled(busy)
            }
            Toggle("Pausar los inventarios programados durante la tarea (máximo 1 h)", isOn: $model.pauseInventory)
            Toggle("Lectura ligera cada minuto durante la primera hora", isOn: $model.activityAuto)
            Text(
                "La etiqueta sirve para comparar tareas. Se mide el equipo durante el intervalo, incluido el trabajo de otras apps."
            )
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.panel().disabled(model.scanning)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("¿Cuánto cambia tu Mac durante una tarea?").font(.title3.bold())
            step(
                "1.circle.fill", "Empieza antes de trabajar",
                "Se toma un inventario de disco, memoria y swap. Puedes seguir usando Codex y mantener abiertas tus páginas."
            )
            step(
                "2.circle.fill", "Haz una tarea concreta",
                "Las lecturas ligeras miden procesos, espacio libre y swap sin recorrer tus carpetas. Las demás aplicaciones también pueden influir."
            )
            step(
                "3.circle.fill", "Finaliza y compara",
                "El segundo inventario muestra qué categorías crecieron y qué picos bajaron. Tú decides si guardas el resumen local."
            )
            Divider()
            Text(
                "No se registran nombres de tareas, chats, sitios ni proyectos en los resúmenes. Al salir se pierde el seguimiento que no hayas guardado."
            )
            .font(.callout).foregroundStyle(.secondary)
        }.panel()
    }

    private func step(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.title2).foregroundStyle(.indigo)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func running(_ run: ActivityRun) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(run.kind.rawValue, systemImage: "waveform.path.ecg").font(.title3.bold()).foregroundStyle(
                    .teal)
                Text(run.start.id, style: .timer).monospacedDigit()
                Spacer()
                Button("Descartar") { ui.discard = true }.disabled(busy)
                Button("Medir ahora") { model.pulse() }.disabled(busy)
                Button("Finalizar y analizar") { model.refresh(.finishActivity) }.buttonStyle(.borderedProminent)
                    .disabled(busy)
            }
            HStack {
                Text(
                    (run.count == 1 ? "1 lectura" : "\(run.count) lecturas") + " · Inicio "
                        + dateText(run.start.id)
                ).foregroundStyle(.secondary)
                Spacer()
                if model.samplingActivity || model.scanning { ProgressView().controlSize(.small) }
                Text(
                    model.activityAuto && !model.activityExpired
                        ? "Cada minuto · hasta 1 h" : "Sin lecturas ligeras automáticas"
                ).font(
                    .callout)
            }
            if model.inventoryPaused {
                Text("Inventarios programados en pausa. ⌘R sigue disponible.").font(.caption).foregroundStyle(
                    .secondary)
            }
            if let point = run.points.last {
                HStack {
                    figure("RSS de renderizado", point.render, run.start.codexRenderers?.rss)
                    figure("RSS del grupo", point.group, run.start.rss)
                    figure("Swap del Mac", point.swap, run.start.swap)
                    figure("Disco libre", point.free, run.sameVolume ? run.start.free : nil)
                }
                Divider()
                HStack {
                    Picker("Serie", selection: $ui.metric) {
                        ForEach(["Renderizado", "Grupo", "Swap", "Libre"], id: \.self) { Text($0) }
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 360)
                    Spacer()
                    Text("Última lectura " + dateText(point.id)).font(.caption)
                }
                Chart(run.points) { point in
                    if let n = value(point) {
                        PointMark(x: .value("Hora", point.id), y: .value("GiB", Double(n) / Double(GiB)))
                        LineMark(x: .value("Hora", point.id), y: .value("GiB", Double(n) / Double(GiB)))
                    }
                }.chartYScale(domain: .automatic(includesZero: false)).chartYAxisLabel("GiB")
                    .foregroundStyle(Color.teal).frame(height: 155)
                Text(
                    "Máximo de renderizado · \(size(run.peakRender))   ·   Mínimo libre · \(size(run.minimumFree))"
                )
                .monospacedDigit()
            }
            Text(
                "El gráfico muestra hasta 120 lecturas recientes. Finaliza antes de salir para obtener un resumen. Evita mezclar tareas si quieres comparar su impacto."
            )
            .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal: false, vertical: true)
        }.panel()
    }

    private func value(_ p: Pulse) -> Int64? {
        switch ui.metric {
        case "Renderizado": return p.render
        case "Grupo": return p.group
        case "Swap": return p.swap
        default: return p.free
        }
    }

    private func figure(_ title: String, _ value: Int64?, _ initial: Int64?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).foregroundStyle(.secondary)
            Text(size(value)).font(.title2.bold())
            Text(value.map { delta($0, initial) } ?? "—").foregroundStyle(.secondary)
        }.monospacedDigit().frame(maxWidth: .infinity, alignment: .leading)
    }

    private func results(_ item: ActivityResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(item.kind.rawValue).font(.title3.bold())
                Text("· \(item.duration) · \(item.count) lecturas").foregroundStyle(.secondary)
                Spacer()
                if archive.contains(where: { $0.id == item.id }) {
                    Label("Guardado", systemImage: "checkmark.circle").foregroundStyle(.teal)
                } else {
                    Button("Guardar resumen local") {
                        if archive.count == ActivityArchive.limit {
                            ui.saveFull = true
                        } else {
                            model.storeActivity(item)
                        }
                    }
                }
            }
            Text(dateText(item.start.id) + " → " + dateText(item.end.id)).foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                GridRow {
                    Text("Recurso").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Inicio")
                    Text("Final")
                    Text("Cambio")
                    Text("Extremo")
                }.font(.callout.bold()).foregroundStyle(.secondary)
                resource(
                    "RSS de renderizado", item.start.codexRenderers?.rss, item.end.codexRenderers?.rss,
                    item.peakRender)
                resource("RSS del grupo", item.start.rss, item.end.rss, item.peakGroup)
                resource("Swap del Mac", item.start.swap, item.end.swap, item.peakSwap)
                resource(
                    "Disco libre", item.start.free, item.end.free, item.minimumFree,
                    comparable: item.comparison?.disk != nil)
                resource(
                    "Datos de Codex", item.start.total, item.end.total, nil, comparable: item.comparison != nil)
            }.monospacedDigit()
            Text(
                "Extremo indica el mínimo de espacio libre y el máximo observado de cada memoria. El RSS del grupo ya incluye el renderizado."
            ).foregroundStyle(.secondary).font(.caption)
            if let report = item.comparison {
                Divider()
                DisclosureGroup("Cambios de almacenamiento") {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Ocupación sin atribuir")
                            Spacer()
                            Text(report.residual.map { delta($0, 0) } ?? "—")
                        }
                        ForEach(report.rows.filter { $0.difference != 0 }) { row in
                            HStack {
                                Text(row.kind.rawValue)
                                Spacer()
                                Text(delta(row.difference, 0))
                                Button("Ver ahora") { model.inspect(row.kind) }
                            }
                        }
                    }.monospacedDigit().padding(.top, 8)
                }
            }
        }.panel()
            .frame(maxWidth: .infinity)
    }

    private func resource(
        _ title: String, _ start: Int64?, _ end: Int64?, _ extreme: Int64?, comparable: Bool = true
    ) -> some View {
        GridRow {
            Text(title)
            Text(size(start))
            Text(size(end))
            Text(comparable ? (end.map { delta($0, start) } ?? "—") : "—").bold()
            Text(size(extreme)).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func interpretation(_ item: ActivityResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Qué conviene revisar", systemImage: "lightbulb").font(.headline)
            ForEach(item.advice) { finding in
                VStack(alignment: .leading, spacing: 3) {
                    Text(finding.title).fontWeight(.semibold)
                    Text(finding.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack {
                Button("Ver procesos actuales") {
                    model.onlyCodexRenderers = true
                    model.page = .jobs
                }
                Button("Ver disco por sitio") { model.page = .sites }
            }
        }.panel()
        let other = archive.filter { $0.id != item.id }
        if !other.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Comparar con", selection: $ui.compare) {
                    Text("Elegir resumen guardado").tag(nil as UUID?)
                    ForEach(other) { old in
                        Text(old.kind.rawValue + " · " + dateText(old.start.id)).tag(Optional(old.id))
                    }
                }.frame(maxWidth: 490)
                if let prior = other.first(where: { $0.id == ui.compare }) {
                    Text("Resumen elegido · \(prior.duration) · \(prior.count) lecturas").foregroundStyle(
                        .secondary)
                    Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 9) {
                        GridRow {
                            Text("Indicador").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Elegido")
                            Text("En pantalla")
                            Text("Diferencia")
                        }.font(.callout.bold()).foregroundStyle(.secondary)
                        comparisonRow("Máximo de renderizado", prior.peakRender, item.peakRender)
                        comparisonRow("Cambio de swap", prior.swapChange, item.swapChange)
                        comparisonRow("Cambio en datos de Codex", prior.comparison?.codex, item.comparison?.codex)
                        comparisonRow("Cambio en disco ocupado", prior.comparison?.disk, item.comparison?.disk)
                    }.monospacedDigit()
                    Text(
                        "La diferencia resta el valor elegido al que ves en pantalla. Compara actividades de duración y frecuencia similares."
                    ).foregroundStyle(.secondary).font(.caption)
                }
            }.panel().id("comparison")
        }
    }

    private func comparisonRow(_ title: String, _ a: Int64?, _ b: Int64?) -> some View {
        GridRow {
            Text(title)
            Text(size(a))
            Text(size(b))
            Text(b.map { delta($0, a) } ?? "—").bold()
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Resúmenes locales · \(archive.count) de \(ActivityArchive.limit)", systemImage: "clock").font(
                .headline)
            if ui.selected != nil, let latest = model.activityResult,
                !archive.contains(where: { $0.id == latest.id })
            {
                Button("Volver al resultado sin guardar") {
                    ui.selected = nil
                    ui.compare = nil
                }
            }
            ForEach(archive) { item in
                Divider()
                HStack {
                    Text(item.kind.rawValue).fontWeight(.medium)
                    Spacer()
                    Text(dateText(item.start.id) + " · " + item.duration).foregroundStyle(.secondary)
                    if model.activity == nil && item.id != shown?.id {
                        Button(ui.compare == item.id ? "Dejar de comparar" : "Comparar") {
                            ui.compare = ui.compare == item.id ? nil : item.id
                        }
                    }
                    Button("Ver") {
                        ui.selected = item.id
                        ui.compare = nil
                    }.disabled(model.activity != nil || item.id == shown?.id)
                    Button("Quitar") { ui.remove = item }
                }
            }
        }.panel()
    }
}
