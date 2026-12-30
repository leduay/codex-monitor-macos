import Charts
import Combine
import SwiftUI

extension Dashboard {
    var storage: some View {
        let before = model.before
        let changes = Dictionary(
            uniqueKeysWithValues: (model.changes?.rows ?? []).map { ($0.kind, $0.difference) })
        let keys = audit.ordered.filter { model.filter == "Todos" || $0.family == model.filter }
        let sorted = model.sortByGrowth ? keys.sorted { (changes[$0] ?? 0) > (changes[$1] ?? 0) } : keys
        let chosen = sorted.first(where: { $0 == model.focused }) ?? sorted.first
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker("Mostrar", selection: $model.filter) {
                    ForEach(
                        ["Todos", "Conversaciones", "Perfiles y estado", "Para revisar", "Otros recursos"],
                        id: \.self
                    ) { Text($0) }
                }.frame(maxWidth: 275)
                Spacer()
                Picker("Orden", selection: $model.sortByGrowth) {
                    Text("Tamaño").tag(false)
                    Text("Crecimiento").tag(true)
                }.pickerStyle(.segmented).frame(width: 225)
            }.padding(.horizontal)
            Text(comparison).font(.caption).foregroundStyle(.secondary).padding(.horizontal)
            HStack(alignment: .top, spacing: 0) {
                List(sorted, selection: Binding(get: { chosen }, set: { model.focused = $0 })) { k in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Image(systemName: k.icon).foregroundStyle(k.tint).frame(width: 22)
                            Text(k.rawValue)
                            Spacer()
                            Text(size(audit.buckets[k]?.bytes)).monospacedDigit()
                        }
                        if let bytes = audit.buckets[k]?.bytes {
                            Text(delta(bytes, before.map { $0.totals[k.rawValue] ?? 0 })).foregroundStyle(
                                .secondary
                            ).font(
                                .caption)
                        }
                    }.padding(.vertical, 3).tag(k)
                }.frame(minWidth: 330)
                Divider()
                ScrollView { if let k = chosen, let b = audit.buckets[k] { details(k, b).padding(16) } }.frame(
                    minWidth: 310, maxWidth: .infinity)
            }
        }.padding(.top, 10)
    }
    func details(_ k: Kind, _ b: Bucket) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(k.rawValue).font(.title2).bold()
            Text(size(b.bytes)).font(.largeTitle).monospacedDigit()
            Text("\(b.count) archivos · \(size(b.old)) sin modificar en 30 días").foregroundStyle(.secondary)
            Text(k.explanation).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text(k.advice).fixedSize(horizontal: false, vertical: true)
            if k.review {
                if !model.locked.contains(k) { pick(k) }
                protect(k)
            } else {
                Label("Fuera del plan de limpieza", systemImage: "lock.fill").foregroundStyle(.teal)
            }
            ForEach(b.locations.sorted(), id: \.self) { location in
                Button("Mostrar ubicación en Finder") { reveal(location) }
                Text((location as NSString).abbreviatingWithTildeInPath).textSelection(.enabled).font(.caption)
                    .foregroundStyle(.secondary)
            }
            Divider()
            ForEach(b.parts.sorted { $0.value > $1.value }, id: \.key) { pair in
                HStack {
                    Text(pair.key).lineLimit(1)
                    Spacer()
                    Text(size(pair.value)).monospacedDigit()
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    var jobs: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let all = audit.jobs {
                let rows = model.onlyCodexRenderers ? all.filter(\.codexRenderer) : all
                HStack {
                    Text("\(rows.count) procesos · \(size(rows.reduce(0) { $0 + $1.rss })) RSS")
                        .font(.title2).bold()
                    Spacer()
                    Toggle("Solo renderizadores de Codex", isOn: $model.onlyCodexRenderers)
                        .toggleStyle(.switch)
                }
                Text(
                    "ChatGPT, Codex y procesos descendientes en la medición. Un proceso puede atender varias páginas o la propia interfaz. MCP se identifica solo si figura en el nombre. RSS puede contar memoria compartida varias veces."
                ).foregroundStyle(.secondary)
                if rows.isEmpty {
                    Text("Sin coincidencias en esta medición.").foregroundStyle(.secondary)
                }
                Table(rows) {
                    TableColumn("Proceso", value: \.name)
                    TableColumn("Grupo", value: \.group).width(115)
                    TableColumn("PID") { Text(String($0.id)) }.width(58)
                    TableColumn("Padre") { Text(String($0.parent)) }.width(58)
                    TableColumn("CPU") { Text(String(format: "%.1f %%", $0.cpu)) }.width(72)
                    TableColumn("RSS") { Text(size($0.rss)) }.width(90)
                }.monospacedDigit()
            } else {
                Text("macOS no permitió consultar procesos en este entorno.")
            }
            Button("Abrir Monitor de Actividad") {
                NSWorkspace.shared.open(
                    URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
            }
        }.padding()
    }
    func value(_ s: Sample) -> Int64? {
        switch model.metric {
        case "Libre": return s.free
        case "Swap": return s.swap
        case "RSS": return s.rss
        case "Renderizado de Codex": return s.codexRenderers?.rss
        case "Codex": return s.total
        default: return s.totals[model.metric]
        }
    }
    var evolution: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("Serie", selection: $model.metric) {
                    ForEach(
                        ["Libre", "Swap", "RSS", "Renderizado de Codex", "Codex"] + audit.ordered.map(\.rawValue),
                        id: \.self
                    ) {
                        Text($0)
                    }
                }.frame(width: 290)
                Spacer()
                pinButton
            }
            Text(comparison).foregroundStyle(.secondary)
            if model.metric == "Renderizado de Codex" {
                Text("RSS de los renderizadores reconocidos. El guion indica que falta la medición.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Chart(model.samples) { s in
                if let n = value(s) {
                    LineMark(x: .value("Medición", s.id), y: .value("GiB", Double(n) / Double(GiB)))
                        .foregroundStyle(Color.teal)
                    PointMark(x: .value("Medición", s.id), y: .value("GiB", Double(n) / Double(GiB)))
                        .foregroundStyle(Color.teal).symbolSize(14)
                }
            }.chartYAxisLabel("GiB").chartYScale(domain: .automatic(includesZero: false)).frame(height: 180)
                .panel()
            Text(
                "Hasta 576 mediciones recientes y una por hora para las anteriores de los últimos ocho días. El asterisco indica posibles omisiones."
            ).font(.caption)
            Table(Array(model.samples.reversed())) {
                TableColumn("Medición") { Text(dateText($0.id) + ($0.issues > 0 ? " *" : "")) }
                TableColumn("Libre") { Text(size($0.free)) }
                TableColumn("Codex") { Text(size($0.total)) }
                TableColumn("Swap") { Text(size($0.swap)) }
                TableColumn("RSS") { Text(size($0.rss)) }
                TableColumn("Renderizado") { Text(size($0.codexRenderers?.rss)) }
                TableColumn("Referencia") { s in Button("Fijar") { model.pin(s) } }
            }.monospacedDigit()
        }.padding()
    }
    func pick(_ k: Kind) -> some View {
        Toggle(
            "Incluir en la simulación",
            isOn: Binding(get: { model.selected.contains(k) }, set: { _ in model.toggle(k) }))
    }
}
