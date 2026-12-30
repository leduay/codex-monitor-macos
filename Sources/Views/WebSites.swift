import Combine
import SwiftUI

private final class WebSitesState: ObservableObject {
    @Published var reveal = false
    @Published var byGrowth = false
    @Published var query = ""
}

struct WebSites: View {
    @ObservedObject var model: Model
    @StateObject private var ui = WebSitesState()

    private func hide() {
        ui.reveal = false
        ui.query = ""
    }

    var body: some View {
        let audit = model.audit
        let baseline = audit.sample.issues == 0 ? model.siteBaseline : nil
        let rows = audit.sites.rows(since: baseline, byGrowth: ui.byGrowth)
        let visible = rows.filter {
            !ui.reveal || ui.query.isEmpty || $0.id.localizedCaseInsensitiveContains(ui.query)
        }
        let profile = audit.buckets[.browser]?.bytes ?? 0
        let measured = audit.sites.attributed
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Sitios web").font(.title.bold())
                    Spacer()
                    Button {
                        if ui.reveal { hide() } else { ui.reveal = true }
                    } label: {
                        Label(
                            ui.reveal ? "Ocultar nombres" : "Mostrar nombres",
                            systemImage: ui.reveal ? "eye.slash" : "eye")
                    }
                }
                Text(
                    "Solo se miden archivos de IndexedDB con un origen reconocible. Pueden contener borradores o datos sin sincronizar. No se leen sus contenidos."
                ).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("Perfil del navegador en disco", systemImage: "lock.shield.fill").font(.headline)
                        Spacer()
                        Text(size(audit.buckets[.browser]?.bytes)).bold().monospacedDigit()
                    }
                    GeometryReader { frame in
                        Capsule().fill(Color.secondary.opacity(0.14)).overlay(alignment: .leading) {
                            Capsule().fill(Color.teal).frame(
                                width: frame.size.width * CGFloat(measured) / CGFloat(max(1, profile)))
                        }
                    }.frame(height: 9)
                    HStack {
                        Label(
                            "\(audit.sites.sites.count) orígenes · \(size(measured))", systemImage: "circle.fill"
                        )
                        .foregroundStyle(.teal)
                        Spacer()
                        Text("Sin atribuir · \(size(profile - measured))").foregroundStyle(.secondary)
                    }
                    Text(
                        "El resto del perfil incluye almacenamiento compartido y formatos sin identificar. La caché se mide aparte. Las cifras no identifican pestañas abiertas ni la RAM de cada web."
                    ).font(.callout)
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }.panel()
                if audit.sample.issues > 0 {
                    Label(
                        "Inventario parcial. Se omiten las variaciones.", systemImage: "exclamationmark.triangle"
                    ).foregroundStyle(.orange)
                }
                HStack {
                    Text("Datos locales por origen").font(.title3.bold())
                    Spacer()
                    Picker("Orden", selection: $ui.byGrowth) {
                        Text("Mayor tamaño").tag(false)
                        Text("Mayor aumento").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 255)
                }
                HStack {
                    if let date = model.siteBaselineDate {
                        Text("Desde " + dateText(date)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Usar inventario actual como inicio") { model.rememberSites() }
                        .disabled(model.scanning || audit.sample.issues > 0)
                    Button("Volver a medir") { model.refresh() }.disabled(model.working || model.scanning)
                }
                if ui.reveal {
                    TextField("Filtrar orígenes", text: $ui.query).textFieldStyle(.roundedBorder)
                } else {
                    Text(
                        "Los números se asignan por orden de origen y pueden cambiar. Los nombres se ocultan al salir de esta vista o cambiar de aplicación."
                    ).font(.caption).foregroundStyle(.secondary)
                }
                LazyVStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Origen").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Archivos").frame(width: 76, alignment: .trailing)
                        Text("En disco").frame(width: 115, alignment: .trailing)
                        Text("Cambio").frame(width: 115, alignment: .trailing)
                    }.font(.caption.bold()).foregroundStyle(.secondary)
                    if visible.isEmpty {
                        Text(
                            rows.isEmpty
                                ? "No se identificaron orígenes en este inventario."
                                : "Sin resultados para el filtro."
                        ).foregroundStyle(.secondary)
                    }
                    ForEach(visible) { row in
                        Divider()
                        HStack {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(row.label(reveal: ui.reveal)).lineLimit(1).truncationMode(.middle)
                                    .privacySensitive()
                                ProgressView(value: Double(row.value.bytes), total: Double(max(measured, 1))).tint(
                                    .teal)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            Text(String(row.value.files)).frame(width: 76, alignment: .trailing)
                            Text(size(row.value.bytes)).frame(width: 115, alignment: .trailing)
                            Text(row.change.map { delta($0, 0) } ?? "—").frame(width: 115, alignment: .trailing)
                        }.monospacedDigit()
                    }
                }.panel()
            }.padding(22)
        }.onDisappear { hide() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
                hide()
            }
    }
}
