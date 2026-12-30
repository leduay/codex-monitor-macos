import Charts
import SwiftUI

extension Dashboard {
    func counter(
        _ title: String, _ icon: String, _ value: Int64?, _ last: Int64?, _ tint: Color, _ route: Page,
        series: String
    ) -> some View {
        Button {
            model.metric = series
            if route == .disk {
                model.filter = "Todos"
                model.focused = nil
            }
            if route == .jobs { model.onlyCodexRenderers = false }
            model.page = route
        } label: {
            VStack(alignment: .leading, spacing: 11) {
                Label(title, systemImage: icon).font(.callout.weight(.medium)).foregroundStyle(.secondary)
                Text(size(value)).font(.system(size: 25, weight: .semibold, design: .rounded)).monospacedDigit()
                    .minimumScaleFactor(0.7).lineLimit(1)
                HStack {
                    Text(value.map { delta($0, last) } ?? "Sin dato").font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 2)
                    if model.samples.count > 1 {
                        Chart(Array(model.samples.suffix(20))) { s in
                            if let amount = reading(s, series) {
                                LineMark(x: .value("Fecha", s.id), y: .value("Bytes", amount)).foregroundStyle(
                                    tint
                                ).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                            }
                        }.chartYScale(domain: .automatic(includesZero: false)).chartXAxis(.hidden).chartYAxis(
                            .hidden
                        ).frame(width: 56, height: 18)
                    }
                }
            }.panel().contentShape(Rectangle())
        }.buttonStyle(.plain).help("Ver \(route.rawValue.lowercased())")
    }
    func reading(_ s: Sample, _ series: String) -> Int64? {
        switch series {
        case "Libre": return s.free
        case "Swap": return s.swap
        case "RSS": return s.rss
        default: return s.total
        }
    }
    var overview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                HStack {
                    Text("Actividad de tu Mac").font(.title.bold())
                    Spacer()
                    Button(model.activity == nil ? "Medir tarea" : "Ver tarea en curso") {
                        model.page = .activity
                    }
                    Label("Medición local", systemImage: "lock.shield").font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                if model.proposal?.status == .pending {
                    Button("Codex ha preparado una propuesta · Revisar en Asistente") { model.page = .assistant }
                        .buttonStyle(.link)
                }
                optimizationCard
                HStack(spacing: 12) {
                    counter(
                        "Disco libre", "internaldrive", sample.free, model.before?.free, .teal, .timeline,
                        series: "Libre")
                    counter(
                        "Datos de Codex", "square.stack.3d.up", sample.total, model.before?.total, .indigo, .disk,
                        series: "Codex")
                    counter(
                        "Swap del Mac", "arrow.left.arrow.right", sample.swap, model.before?.swap, .orange,
                        .timeline, series: "Swap")
                    counter(
                        "RAM del grupo", "memorychip", sample.rss, model.before?.rss, .blue, .jobs, series: "RSS")
                }
                HStack {
                    Text(comparison).foregroundStyle(.secondary)
                    Spacer()
                    Button("Ver cambios") { model.page = .changes }
                    pinButton
                }
                HStack(alignment: .top, spacing: 16) {
                    distribution
                    webSummary.frame(minWidth: 245, maxWidth: 315)
                }
                HStack {
                    Text("Qué conviene revisar").font(.title3.bold())
                    Spacer()
                    Button("Ver diagnóstico") { model.page = .advice }.buttonStyle(.link)
                }
                let picks = audit.findings(
                    previous: model.before, limit: limit, rendererTrend: model.rendererTrend)
                if picks.isEmpty {
                    Text("Sin recomendaciones con las mediciones disponibles.").foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 13) {
                        ForEach(Array(picks.prefix(2))) { item in finding(item) }
                    }.panel()
                }
                Text(
                    "La memoria residente (RSS) puede contar recursos compartidos varias veces. El swap es de todo macOS. Los bloques medidos en disco pueden estar compartidos por APFS."
                ).font(.caption).foregroundStyle(.secondary)
            }.padding(22)
        }
    }
    var distribution: some View {
        let families = ["Conversaciones", "Otros recursos", "Para revisar", "Perfiles y estado"]
        let amounts = families.map { family in audit.sum(Set(Kind.allCases.filter { $0.family == family })) }
        let colors: [Color] = [.indigo, .blue, .orange, .teal]
        return VStack(alignment: .leading, spacing: 19) {
            Text("Distribución de Codex").font(.title3.bold())
            HStack(spacing: 20) {
                ZStack {
                    Circle().stroke(.secondary.opacity(0.09), lineWidth: 15)
                    ForEach(0..<families.count, id: \.self) { i in
                        let start = CGFloat(amounts.prefix(i).reduce(0, +)) / CGFloat(max(sample.total, 1))
                        let end = start + CGFloat(amounts[i]) / CGFloat(max(sample.total, 1))
                        Circle().trim(from: start, to: max(start, end - 0.005)).stroke(colors[i], lineWidth: 15)
                            .rotationEffect(.degrees(-90))
                    }
                    VStack(spacing: 2) {
                        Text(size(sample.total)).font(.system(size: 18, weight: .bold, design: .rounded))
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text("En disco").foregroundStyle(.secondary).font(.caption)
                    }.padding(10)
                }.frame(width: 128, height: 128).padding(9)
                VStack(spacing: 16) {
                    ForEach(0..<families.count, id: \.self) { i in
                        Button {
                            model.filter = families[i]
                            model.focused = nil
                            model.page = .disk
                        } label: {
                            HStack(spacing: 6) {
                                Circle().fill(colors[i]).frame(width: 8, height: 8)
                                Text(families[i]).font(.callout).lineLimit(1).minimumScaleFactor(0.75)
                                Spacer(minLength: 4)
                                Text(size(amounts[i])).font(.callout.weight(.semibold)).monospacedDigit()
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
            Text("Seis ubicaciones locales · excluye el código de tus proyectos").font(.caption).foregroundStyle(
                .secondary
            ).lineLimit(1).minimumScaleFactor(0.8)
        }.frame(height: 217, alignment: .top).panel()
    }
    var webSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "globe").font(.title2)
                Text("Navegador").font(.title3.bold())
                Spacer()
                Image(systemName: "lock.shield.fill").foregroundStyle(.mint)
            }
            Text(size(sample.codexRenderers?.rss)).font(.system(size: 28, weight: .semibold, design: .rounded))
            Text("RSS de renderizado de Codex").font(.headline)
            Text("Perfil protegido en disco · \(size(audit.buckets[.browser]?.bytes))").font(.callout)
                .foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button {
                model.page = .browser
            } label: {
                HStack {
                    Text("Ver memoria y disco")
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.callout.bold()).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.foregroundStyle(.white).frame(height: 217).padding(17)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.12, green: 0.17, blue: 0.36), Color(red: 0.13, green: 0.32, blue: 0.45),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 14))
    }
    func finding(_ item: Finding) -> some View {
        Button {
            switch item.id {
            case "largest":
                model.query = ""
                model.byIncrease = false
                model.project = nil
                model.fileFilter = "Todas"
                model.page = .projects
            case "swapDisk":
                model.metric = "Swap"
                model.page = .timeline
            case "outside": model.page = .changes
            case "web", "rendererTrend": model.page = .browser
            case "swap": showJobs()
            default: if let k = item.category { model.inspect(k) } else { model.page = .timeline }
            }
        } label: {
            HStack(alignment: .center, spacing: 13) {
                Image(systemName: item.category?.icon ?? "waveform.path.ecg").foregroundStyle(.indigo).font(
                    .title3
                ).frame(width: 36, height: 36).background(
                    .indigo.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.headline)
                    Text(item.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    var diagnosis: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heading(
                    "Diagnóstico local",
                    "Estas recomendaciones se calculan en tu Mac con tamaños, antigüedad y cambios entre mediciones. No se envían datos a un modelo externo."
                )
                HStack {
                    Text(comparison).foregroundStyle(.secondary)
                    Spacer()
                    pinButton
                }
                Stepper(
                    "Avisar en la ventana al bajar de \(limit) GiB libres", value: $limit, in: 5...100, step: 5
                ).panel()
                monitorCost
                ForEach(audit.findings(previous: model.before, limit: limit, rendererTrend: model.rendererTrend)) {
                    item in finding(item).panel()
                }
                Text(
                    "Si el uso de disco crece, fija una referencia y revisa la evolución tras otra sesión de trabajo. Una coincidencia temporal no establece la causa."
                ).foregroundStyle(.secondary)
            }.padding(22)
        }
    }
    func heading(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.title.bold())
            Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
