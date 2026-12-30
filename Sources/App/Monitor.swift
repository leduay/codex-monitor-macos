import Charts
import Combine
import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case home = "Resumen"
    case assistant = "Asistente"
    case activity = "Medir tarea"
    case sites = "Sitios web"
    case changes = "Cambios"
    case disk = "Almacenamiento"
    case projects = "Proyectos"
    case sessions = "Sesiones"
    case jobs = "Procesos"
    case timeline = "Evolución"
    case plan = "Mi plan"
    case browser = "Navegador"
    case extensions = "Complementos"
    case vault = "Copias"
    case logs = "Mantenimiento"
    case advice = "Diagnóstico"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .assistant: return "bubble.left.and.bubble.right"
        case .sites: return "network"
        case .activity: return "stopwatch"
        case .changes: return "arrow.left.arrow.right.square"
        case .home: return "square.grid.2x2"
        case .disk: return "internaldrive"
        case .projects: return "folder"
        case .sessions: return "doc.text.magnifyingglass"
        case .jobs: return "waveform.path.ecg"
        case .timeline: return "chart.xyaxis.line"
        case .plan: return "checklist"
        case .advice: return "lightbulb"
        case .browser: return "globe"
        case .extensions: return "puzzlepiece.extension"
        case .vault: return "lock.square.stack"
        case .logs: return "wrench.and.screwdriver"
        }
    }
}
struct Dashboard: View {
    @StateObject var model = Model()
    @AppStorage("appearance") private var appearance = Appearance.light
    @AppStorage("limit") var limit = 20
    @AppStorage("polling") var polling = true
    @AppStorage("samplingMinutes") private var interval = SamplingInterval.five
    private var cadence: Int { polling ? interval.rawValue : 0 }
    var audit: Audit { model.audit }
    var sample: Sample { audit.sample }
    var low: Bool { (sample.free ?? Int64.max) < GiB * Int64(limit) }
    var body: some View {
        NavigationSplitView {
            List(selection: $model.page) {
                Section("Monitor") { links([.home, .assistant, .activity, .changes, .advice, .timeline]) }
                Section("Explorar") { links([.disk, .projects, .sessions, .browser, .sites, .extensions, .jobs]) }
                Section("Decidir") { links([.plan, .vault, .logs]) }
            }.navigationSplitViewColumnWidth(min: 185, ideal: 200, max: 250)
                .safeAreaInset(edge: .top) {
                    HStack(spacing: 9) {
                        Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(
                            width: 38, height: 38)
                        VStack(alignment: .leading) {
                            Text("Codex Monitor").font(.headline)
                            Text("\(monitorVersion)  ·  Beta").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(.horizontal, 14).padding(.bottom, 8)
                }
                .safeAreaInset(edge: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Sesiones protegidas", systemImage: "lock.shield.fill").foregroundStyle(.teal)
                        Picker(
                            "Frecuencia de medición",
                            selection: Binding(
                                get: { cadence },
                                set: { minutes in
                                    if let choice = SamplingInterval(rawValue: minutes) { interval = choice }
                                    polling = minutes != 0
                                }
                            )
                        ) {
                            Text("Solo manual").tag(0)
                            ForEach(SamplingInterval.allCases, id: \.self) { choice in
                                Text(choice.title).tag(choice.rawValue)
                            }
                        }.labelsHidden().controlSize(.small)
                            .help(
                                "Se mide al abrir y con ⌘R. La frecuencia automática solo se aplica con la app abierta."
                            )
                        Text(
                            model.inventoryPaused && polling
                                ? "En pausa durante la tarea"
                                : (polling ? "Mientras la app esté abierta" : "Al abrir y con ⌘R")
                        )
                        .font(.caption).foregroundStyle(.secondary)
                    }.padding(14)
                }
        } detail: {
            VStack(spacing: 0) {
                if low {
                    Label(
                        "Quedan \(size(sample.free)) en el disco interno. Umbral de \(limit) GiB.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .frame(maxWidth: .infinity).padding(8).background(Color.orange.opacity(0.2))
                }
                if model.samples.isEmpty || (model.scanning && audit.buckets.isEmpty) {
                    ProgressView("Midiendo recursos…").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    switch model.page ?? .home {
                    case .home: overview
                    case .assistant: AssistantView(model: model)
                    case .activity: ActivityView(model: model)
                    case .sites: WebSites(model: model)
                    case .changes: changesView
                    case .disk:
                        GeometryReader { frame in storage.frame(width: frame.size.width, height: frame.size.height)
                        }
                    case .projects:
                        GeometryReader { frame in
                            projects.frame(width: frame.size.width, height: frame.size.height)
                        }
                    case .sessions: SessionReview(model: model)
                    case .jobs:
                        GeometryReader { frame in
                            jobs.frame(width: frame.size.width, height: frame.size.height)
                        }
                    case .timeline: evolution
                    case .plan: plan
                    case .browser: browserView
                    case .extensions: extensionsView
                    case .advice: diagnosis
                    case .vault: vaultView
                    case .logs: maintenance
                    }
                }
                Divider()
                HStack {
                    if model.activity != nil {
                        Button("Tarea en curso") { model.page = .activity }.buttonStyle(.link)
                    }
                    if model.scanning {
                        ProgressView().controlSize(.small)
                        Text("Actualizando…")
                    } else {
                        Text("Inventario · " + dateText(sample.id))
                        if let seconds = model.scanSeconds {
                            Text("· " + seconds.formatted(.number.precision(.fractionLength(2))) + " s")
                                .monospacedDigit().help("Duración del último inventario local")
                        }
                    }
                    Spacer()
                    if sample.issues > 0 || !audit.indexOK { Text("Medición parcial").foregroundStyle(.orange) }
                    Text("\(sample.issues) incidencias · \(audit.skipped) enlaces o montajes omitidos")
                }.foregroundStyle(.secondary).font(.caption).padding(10)
            }.background(Color(nsColor: .windowBackgroundColor))
                .navigationTitle((model.page ?? .home).rawValue)
                .toolbar {
                    Picker("Aspecto", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    .help("Elige Claro u Oscuro, o usa Sistema para seguir el aspecto de macOS.")
                    Button {
                        model.refresh()
                    } label: {
                        Label("Medir ahora", systemImage: "arrow.clockwise")
                    }
                    .help("Actualizar medición (⌘R)").keyboardShortcut("r").disabled(model.scanning)
                }
        }.frame(minWidth: 980, minHeight: 690)
            .preferredColorScheme(appearance.colorScheme)
            .sheet(item: $model.sheet) { sheet in
                if case .batch(let batch) = sheet {
                    BatchPanel(batch: batch, showNames: model.showSessionNames).preferredColorScheme(
                        appearance.colorScheme)
                } else {
                    SessionPanel(action: sheet).preferredColorScheme(appearance.colorScheme)
                }
            }
            .sheet(isPresented: $model.optimizerOpen) {
                OptimizerPanel(model: model).preferredColorScheme(appearance.colorScheme)
            }
            .onAppear {
                model.recoverProposal()
                model.refresh()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                model.readProposal()
            }
            .task(id: model.page) {
                guard model.page == .assistant || model.page == .home else { return }
                while !Task.isCancelled {
                    if !model.working { model.readProposal() }
                    do { try await Task.sleep(for: .seconds(8)) } catch { return }
                }
            }
            .task(id: model.activity?.id) {
                guard let id = model.activity?.id else { return }
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(60)) } catch { return }
                    guard !Task.isCancelled, model.activity?.id == id else { return }
                    guard model.activity?.allowsAutomatic(at: Date()) == true else {
                        model.activityExpired = true
                        model.activityNotice =
                            "Pasó una hora. Vuelve a aplicarse la frecuencia habitual. Puedes finalizar o medir manualmente."
                        return
                    }
                    if model.activityAuto && Date().timeIntervalSince(model.audit.sample.id) > 10 { model.pulse() }
                }
            }
            .task(id: cadence) {
                let minutes = cadence
                guard minutes > 0 else { return }
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(minutes * 60)) } catch { return }
                    guard !Task.isCancelled else { return }
                    if !model.inventoryPaused { model.refresh() }
                }
            }
    }
    func links(_ pages: [Page]) -> some View {
        ForEach(pages) { item in
            Label(item.rawValue, systemImage: item.icon).padding(.vertical, 3).tag(item)
        }
    }
    var comparison: String {
        guard let ref = model.before else { return model.comparisonHint }
        if model.period != .reference {
            return "Cambios desde " + dateText(ref.id) + " · " + model.period.rawValue
        }
        return "Cambios desde " + dateText(ref.id)
            + (model.baseline == nil ? " · medición anterior" : " · referencia fija")
    }
    var pinButton: some View {
        Button(model.baseline == nil ? "Fijar referencia" : "Usar la anterior") {
            model.pin(model.baseline == nil ? sample : nil)
        }
    }
}
@main struct MonitorApp: App {
    init() {
        if CommandLine.arguments.contains("--mcp") {
            let prefix = "--monitor-id="
            let id = CommandLine.arguments.first(where: { $0.hasPrefix(prefix) }).map {
                String($0.dropFirst(prefix.count))
            }
            MonitorBridge(registrationID: id).serve()
            exit(0)
        }
        if CommandLine.arguments.contains("--report") {
            do {
                FileHandle.standardOutput.write(try Scanner().run().report())
                print()
                exit(0)
            } catch { exit(1) }
        }
    }
    var body: some Scene {
        Window("Codex Monitor", id: "main") { Dashboard().environment(\.locale, Locale(identifier: "es_ES")) }
            .defaultSize(width: 1180, height: 815)
    }
}
