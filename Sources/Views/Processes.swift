import SwiftUI

extension Dashboard {
    var jobs: some View {
        let watch = model.processWatch
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                if let all = watch.jobs {
                    let visible = model.onlyCodexRenderers ? all.filter(\.codexRenderer) : all
                    Text("\(visible.count) procesos · \(size(visible.reduce(0) { $0 + $1.rss })) RSS")
                        .font(.title2.bold()).monospacedDigit()
                }
                Spacer()
                Toggle("Solo renderizadores de Codex", isOn: $model.onlyCodexRenderers)
                    .toggleStyle(.switch)
            }
            HStack {
                Button {
                    model.refreshProcesses()
                } label: {
                    Label("Medir solo procesos", systemImage: "arrow.clockwise")
                }.disabled(model.scanning || model.working || model.measuringProcesses)
                if model.measuringProcesses {
                    ProgressView().controlSize(.small)
                } else if let time = watch.date {
                    Text(dateText(time)).foregroundStyle(.secondary)
                }
                Spacer()
                if model.onlyCodexRenderers {
                    Picker("Orden", selection: $model.orderByChange) {
                        Text("Mayor RSS").tag(false)
                        Text("Mayor aumento").tag(true)
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 245)
                }
            }
            if let all = watch.jobs {
                if model.onlyCodexRenderers {
                    rendererChanges(watch)
                    if watch.rows.isEmpty {
                        Text("Sin renderizadores reconocidos en la última medición.").foregroundStyle(.secondary)
                    }
                    GeometryReader { bounds in
                        rendererTable(watch).frame(width: bounds.size.width, height: bounds.size.height)
                    }.clipped()
                } else {
                    Text(
                        "ChatGPT, Codex y sus procesos descendientes. Activa el filtro para comparar el renderizado. MCP se identifica solo si figura en el nombre."
                    )
                    .foregroundStyle(.secondary)
                    GeometryReader { bounds in
                        Table(all) {
                            TableColumn("Proceso", value: \.name)
                            TableColumn("Grupo", value: \.group).width(115)
                            TableColumn("PID") { Text(String($0.id)) }.width(58)
                            TableColumn("Padre") { Text(String($0.parent)) }.width(58)
                            TableColumn("CPU") { Text(String(format: "%.1f %%", $0.cpu)) }.width(72)
                            TableColumn("RSS") { Text(size($0.rss)) }.width(90)
                        }.monospacedDigit().frame(width: bounds.size.width, height: bounds.size.height)
                    }.clipped()
                }
            } else {
                Text("Medición de procesos no disponible. Vuelve a medir para iniciar una comparación.")
                Spacer()
            }
            Text(
                "La medición rápida solo actualiza esta vista. El RSS puede incluir memoria compartida. Un proceso puede atender varias páginas o la propia interfaz."
            )
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Abrir Monitor de Actividad") {
                NSWorkspace.shared.open(
                    URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
            }
        }.padding(20)
    }

    func rendererChanges(_ watch: ProcessWatch) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            if let previous = watch.previous {
                HStack {
                    Text("Cambios desde " + dateText(previous)).font(.headline)
                    Spacer()
                    Text("Con aumento sostenido · \(watch.sustainedCount)")
                        .foregroundStyle(watch.sustainedCount > 0 ? Color.orange : Color.secondary)
                }
                HStack {
                    rendererFigure("Mismos procesos", delta(watch.retainedChange, 0))
                    rendererFigure("Nuevos · \(watch.newCount)", delta(watch.arrivals, 0))
                    rendererFigure("Ausentes · \(watch.departedCount)", delta(-watch.departures, 0))
                }
                Text(
                    "«Ausentes» resta el RSS anterior de los procesos que ya no aparecen. La memoria liberada puede ser distinta."
                )
                .font(.caption).foregroundStyle(.secondary)
            } else {
                Label("Primera medición de la serie", systemImage: "memorychip").font(.headline)
                Text(
                    "Pulsa «Medir solo procesos» para comparar. El seguimiento individual se reinicia al salir de la app o tras una pausa de más de 75 minutos."
                )
                .foregroundStyle(.secondary)
            }
        }.panel()
    }

    func rendererTable(_ watch: ProcessWatch) -> some View {
        Table(watch.sortedRows(byChange: model.orderByChange)) {
            TableColumn("Proceso") { Text($0.job.name) }
            TableColumn("PID") { Text(String($0.id)) }.width(59)
            TableColumn("CPU") { Text(String(format: "%.1f %%", $0.job.cpu)) }.width(67)
            TableColumn("RSS") { Text(size($0.job.rss)) }.width(88)
            TableColumn("Cambio RSS") { row in
                Text(row.difference.map { delta($0, 0) } ?? (row.isNew ? "Nuevo" : "—"))
            }.width(101)
            TableColumn("Tendencia") { row in
                if row.sustained {
                    Label("Sostenido", systemImage: "arrow.up.right").foregroundStyle(.orange)
                } else {
                    Text(
                        row.observations < RendererTrend.required
                            ? "\(row.observations) de \(RendererTrend.required)" : "Sin aviso"
                    )
                    .foregroundStyle(.secondary)
                }
            }.width(110)
        }.monospacedDigit().help(
            "Sostenido requiere cuatro mediciones espaciadas del mismo proceso. Consulta los criterios en Navegador."
        )
    }
}
