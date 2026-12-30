import SwiftUI

extension Dashboard {
    var monitorCost: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Coste de Codex Monitor", systemImage: "gauge.with.dots.needle.50percent").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 7) {
                GridRow {
                    Text("Última operación").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Archivos")
                    Text("Duración")
                    Text("CPU")
                    Text("RSS propio")
                }.font(.caption.bold()).foregroundStyle(.secondary)
                costRow("Inventario completo", model.scanCost)
                costRow("Lectura ligera", model.lastPulseCost)
            }.monospacedDigit()
            Text(
                "La CPU incluye la actividad de la interfaz durante la medición. El RSS es el del monitor al consultar los procesos. El guion indica un dato pendiente."
            )
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Medir tarea con lecturas ligeras") { model.page = .activity }
        }.panel()
    }
    func costRow(_ name: String, _ cost: ScanCost?) -> some View {
        GridRow {
            Text(name)
            Text(cost.map { String($0.files) } ?? "—")
            Text(cost.map { String(format: "%.0f ms", $0.seconds * 1000) } ?? "—")
            Text(cost?.cpu.map { String(format: "%.0f ms", $0 * 1000) } ?? "—")
            Text(size(cost?.resident))
        }
    }
}
