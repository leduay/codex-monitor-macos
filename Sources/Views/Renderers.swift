import SwiftUI

extension Dashboard {
    func showJobs(onlyRenderers: Bool = false) {
        model.onlyCodexRenderers = onlyRenderers
        model.orderByChange = false
        model.page = .jobs
    }

    func rendererFigure(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.callout).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold)).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    func trendDetails(_ trend: RendererTrend) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 9) {
                    Grid(alignment: .leading, horizontalSpacing: 26, verticalSpacing: 4) {
                        GridRow {
                            Text("Medición")
                            Text("RSS")
                            Text("Procesos")
                            Text("Swap del Mac")
                        }.foregroundStyle(.secondary)
                        ForEach(trend.points, id: \.date) { point in
                            GridRow {
                                Text(dateText(point.date))
                                Text(size(point.rss))
                                Text(String(point.count))
                                Text(size(point.swap))
                            }
                        }
                    }.monospacedDigit()
                    Text(
                        "La tendencia usa cuatro mediciones recientes, independientemente de la referencia fija. Se marca si el RSS sube al menos 32 MiB en cada paso y acumula 256 MiB o más y al menos un 15 %. Un aumento por sí solo no demuestra una fuga de memoria."
                    )
                    .fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary)
                }.padding(.top, 6)
            } label: {
                Label(trend.summary, systemImage: trend.sustained ? "arrow.up.right" : "chart.xyaxis.line")
                    .font(.headline)
            }
            Text(trend.context).font(.callout).foregroundStyle(.secondary)
            if trend.sustained {
                Text(trend.recommendation).fixedSize(horizontal: false, vertical: true)
            }
        }.padding(12).background(
            (trend.sustained ? Color.orange : Color.indigo).opacity(0.09),
            in: RoundedRectangle(cornerRadius: 10))
    }

    var rendererPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Renderizado de Codex", systemImage: "memorychip").font(.headline)
                Spacer()
                Button("Ver procesos") { showJobs(onlyRenderers: true) }.disabled(audit.jobs == nil)
                Button("Ver evolución") {
                    model.metric = "Renderizado de Codex"
                    model.page = .timeline
                }
            }
            if let stats = sample.codexRenderers {
                HStack {
                    rendererFigure("Memoria RSS", size(stats.rss))
                    rendererFigure("Procesos", String(stats.count))
                    rendererFigure("Mayor proceso", size(stats.largest))
                    rendererFigure("Variación RSS", delta(stats.rss, model.before?.codexRenderers?.rss))
                }
                if stats.count == 0 {
                    Text("No se reconocieron renderizadores de Codex en esta medición.")
                } else if model.before == nil {
                    Text(model.comparisonHint).font(.callout).foregroundStyle(.secondary)
                } else if model.before?.codexRenderers != nil {
                    Text(comparison).font(.callout).foregroundStyle(.secondary)
                } else {
                    Text("La referencia es anterior al desglose o no incluye procesos. Usa una medición reciente.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(model.scanning ? "Consultando procesos…" : "Medición de procesos no disponible.")
            }
            if let stats = sample.codexRenderers, stats.count > 0 {
                trendDetails(model.rendererTrend)
            }
            Divider()
            Text(
                "Estos procesos pueden mostrar páginas, herramientas o la propia interfaz. La suma de memoria residente (RSS) puede contar memoria compartida varias veces. No permite saber cuánto ocupa cada pestaña."
            )
            .fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary)
            HStack {
                pinButton.disabled(sample.codexRenderers == nil)
                Button("Volver a medir") { model.refresh() }.disabled(model.scanning || model.working)
            }
        }.panel()
    }
}
