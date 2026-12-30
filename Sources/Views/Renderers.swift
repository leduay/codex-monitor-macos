import SwiftUI

extension Dashboard {
    func showJobs(onlyRenderers: Bool = false) {
        model.onlyCodexRenderers = onlyRenderers
        model.page = .jobs
    }

    func rendererFigure(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.callout).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold)).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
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
