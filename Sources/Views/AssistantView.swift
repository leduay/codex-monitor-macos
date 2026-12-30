import AppKit
import Combine
import SwiftUI

private enum AssistantQuestion: String, CaseIterable {
    case diagnose = "Diagnóstico"
    case plan = "Propuesta"
    case verify = "Resultado"
    var text: String {
        switch self {
        case .diagnose:
            return
                "Usa $codex-monitor y sus consultas disponibles para explicarme qué ocupa más disco y memoria en mi Mac. Recomienda el primer paso sin hacer cambios ni cerrar nada."
        case .plan:
            return
                "Usa $codex-monitor para revisar el ahorro posible y preparar una propuesta sobre registros antiguos para mi revisión local. Conserva mis chats, pestañas y accesos. No ejecutes cambios."
        case .verify:
            return
                "Usa $codex-monitor para comprobar la última propuesta. Distingue el ahorro estimado del resultado verificado y dime cómo deshacerlo si se aplicó."
        }
    }
}

private final class AssistantUI: ObservableObject {
    @Published var access = AssistantAccess()
    @Published var managed = false
    @Published var state: LinkState?
    @Published var checking = false
    @Published var problem = ""
    @Published var feedback = ""
    @Published var question = AssistantQuestion.diagnose
    @Published var confirmation: LinkAction?
    let desktop = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.openai.codex")

    func perform(_ action: LinkAction, model: Model) {
        guard !checking else { return }
        problem = ""
        feedback = ""
        checking = true
        let home =
            ProcessInfo.processInfo.environment["CODEX_HOME"].flatMap { absolutePath($0) ? $0 : nil }
            ?? NSHomeDirectory() + "/.codex"
        guard let binary = Bundle.main.executableURL, let resources = Bundle.main.resourceURL else {
            problem = AssistantError.cli.rawValue
            checking = false
            return
        }
        let link = CodexConnection(
            cli: CodexConnection.locate(app: desktop), home: URL(fileURLWithPath: home),
            binary: binary, resources: resources.appendingPathComponent("codex-monitor"), store: model.assistant)
        DispatchQueue.global(qos: .utility).async {
            let outcome = Result { try link.perform(action) }
            let current = try? link.store.read()
            DispatchQueue.main.async {
                self.checking = false
                self.access = current?.access ?? AssistantAccess(paused: true)
                self.managed = current?.registration != nil
                switch outcome {
                case .success(let status):
                    self.state = status
                    if action == .disconnect && status == .available {
                        self.feedback = "Servidor y Skill retirados. El acceso sigue en pausa."
                    }
                case .failure(let error):
                    self.state = nil
                    self.problem = (error as? AssistantError)?.rawValue ?? AssistantError.cli.rawValue
                }
                model.readProposal()
            }
        }
    }

    func save(_ key: WritableKeyPath<AssistantAccess, Bool>, _ value: Bool, model: Model) {
        do {
            let current = try model.assistant.change { state in
                var next = state.access
                next[keyPath: key] = value
                state.setAccess(next)
            }
            access = current.access
            if !access.proposals { question = .diagnose }
            problem = ""
            feedback = "Permisos guardados. Abre una conversación nueva si Codex aún muestra la lista anterior."
            if case .verified = state { state = .verified(MonitorBridge.names.filter(access.allows).count) }
            model.readProposal()
        } catch { problem = AssistantError.state.rawValue }
    }

    func copy(open: Bool) {
        let board = NSPasteboard.general
        board.clearContents()
        guard board.setString(question.text, forType: .string) else {
            problem = "No se pudo copiar la consulta."
            return
        }
        feedback = "Consulta copiada. Pégala en la conversación que elijas y revísala antes de enviarla."
        if open, let desktop {
            NSWorkspace.shared.openApplication(at: desktop, configuration: NSWorkspace.OpenConfiguration()) {
                _, error in
                if error != nil {
                    DispatchQueue.main.async { self.problem = "Consulta copiada. Abre Codex manualmente." }
                }
            }
        }
    }
}

struct AssistantView: View {
    @ObservedObject var model: Model
    @StateObject private var ui = AssistantUI()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Asistente de Codex").font(.title.bold())
                        Text("Usa tu conversación habitual. Sin claves API adicionales.").foregroundStyle(
                            .secondary)
                    }
                    Spacer()
                    Button("Comprobar") { ui.perform(.check, model: model) }.disabled(ui.checking)
                }
                connection
                if let item = model.proposal { proposal(item) }
                permissions
                question
                Label(
                    "El informe se comparte con el cliente que lo solicita. Se aplican las reglas de datos de tu cuenta. El servidor nunca envía cookies, rutas ni mensajes.",
                    systemImage: "lock.shield"
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.padding(22)
        }
        .onAppear {
            model.readProposal()
            ui.perform(.check, model: model)
        }
        .alert(
            ui.confirmation == .connect ? "¿Conectar Codex Monitor?" : "¿Desconectar de Codex?",
            isPresented: Binding(get: { ui.confirmation != nil }, set: { if !$0 { ui.confirmation = nil } }),
            presenting: ui.confirmation
        ) { action in
            Button("Cancelar", role: .cancel) {}
            Button(action == .connect ? "Conectar" : "Desconectar") { ui.perform(action, model: model) }
        } message: { action in
            if action == .connect {
                Text(
                    "Se registrará el servidor local en Codex y se instalará la Skill codex-monitor en tu perfil. Se activarán los permisos elegidos. Codex podrá recibir los datos autorizados cuando consulte el monitor."
                )
            } else {
                Text(
                    "Se pausará el acceso y se descartará la propuesta pendiente. Se retirarán el registro y la Skill de esta instalación si siguen intactos. Las conversaciones se conservan."
                )
            }
        }
    }

    private var hint: String {
        if ui.checking { return "Comprobando la configuración y la disponibilidad del servidor local…" }
        switch ui.state {
        case .available:
            return "Conecta el servidor local y la Skill a tu perfil de Codex. Puedes cambiar los permisos abajo."
        case .verified(let count):
            return
                "Servidor y Skill comprobados · \(count) herramientas autorizadas. Si hace falta, inicia una conversación nueva para que aparezcan."
        case .conflict:
            return
                "Hay un servidor o una Skill con este nombre que no podemos identificar como propios. Se conserva sin cambios."
        case .missing:
            return
                "Comprueba que Codex esté instalado en Aplicaciones o que su herramienta de línea de comandos esté disponible."
        case .repair:
            return
                "Falta el registro o la Skill cambió. Desconecta y revisa los archivos que hayas editado antes de volver a conectar."
        case .moved: return "Desconecta y vuelve a conectar para registrar la nueva ubicación."
        case nil: return "Usa Comprobar para actualizar el estado."
        }
    }

    private var connection: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "point.3.connected.trianglepath.dotted").font(.title2).foregroundStyle(.teal)
                .frame(width: 44, height: 44).background(
                    .teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(ui.state?.title ?? "Conexión local").font(.title3.bold())
                    if ui.access.paused { Text("En pausa").font(.callout.bold()).foregroundStyle(.orange) }
                    if ui.checking { ProgressView().controlSize(.small) }
                }
                Text(hint).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if !ui.problem.isEmpty { Text(ui.problem).foregroundStyle(.orange) }
                if !ui.feedback.isEmpty { Text(ui.feedback).foregroundStyle(.teal) }
            }
            Spacer()
            if ui.managed {
                Button("Desconectar…") { ui.confirmation = .disconnect }.disabled(ui.checking)
            } else {
                Button("Conectar con Codex…") { ui.confirmation = .connect }.buttonStyle(.borderedProminent)
                    .controlSize(.large).disabled(ui.checking || ui.state != .available)
            }
        }.panel()
    }

    private func permission(_ key: WritableKeyPath<AssistantAccess, Bool>, _ title: String, _ detail: String)
        -> some View
    {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(
                    horizontal: false, vertical: true)
            }
            Spacer()
            Toggle(title, isOn: Binding(get: { ui.access[keyPath: key] }, set: { ui.save(key, $0, model: model) }))
                .labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
    private var permissions: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("Qué puede consultar Codex").font(.title3.bold())
                Spacer()
                Button(ui.access.paused ? "Reanudar acceso" : "Pausar acceso") {
                    ui.save(\.paused, !ui.access.paused, model: model)
                }.disabled(!ui.managed && ui.state == .available)
            }
            permission(
                \.metrics, "Almacenamiento y memoria",
                "Totales por categoría, RAM y memoria de intercambio del sistema.")
            Divider()
            permission(
                \.planning, "Recomendaciones y simulación",
                "Registros disponibles, protecciones y estimación calculada en esta app.")
            Divider()
            permission(
                \.proposals, "Proponer y consultar resultados",
                "Solo registros antiguos. Requiere revisión y confirmación en esta Mac."
            )
            .disabled(!ui.access.planning)
        }.disabled(ui.checking).panel()
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Consultar en Codex").font(.title3.bold())
                Spacer()
                Picker("Consulta", selection: $ui.question) {
                    ForEach(AssistantQuestion.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }.pickerStyle(.segmented).labelsHidden().frame(width: 320)
            }
            Text(ui.question.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            if ui.question != .diagnose && !ui.access.proposals {
                Text("Esta consulta requiere activar Proponer y consultar resultados.").font(.callout)
                    .foregroundStyle(.orange)
            }
            HStack {
                Button("Copiar consulta") { ui.copy(open: false) }
                if ui.desktop != nil {
                    Button("Copiar y abrir Codex") { ui.copy(open: true) }.buttonStyle(.borderedProminent)
                }
                Spacer()
                Text("Tú decides cuándo enviarla.").font(.caption).foregroundStyle(.secondary)
            }
        }.panel()
    }

    private func proposal(_ item: AssistantProposal) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(item.status.label, systemImage: "doc.text.magnifyingglass").font(.headline)
                Spacer()
                Text(dateText(item.created)).foregroundStyle(.secondary)
            }
            Text("Compresión de registros · \(item.files) archivos · \(size(item.inputBytes)) de entrada")
            if item.status == .pending {
                Text("Caduca en 24 horas desde su creación. Puedes revisarla sin aplicar cambios.")
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Revisar propuesta…") { model.openOptimizer(proposalID: item.id) }.buttonStyle(
                        .borderedProminent)
                    Button("Descartar") {
                        do {
                            try model.assistant.review(item.id, plan: model.optimization, approve: false)
                            model.readProposal()
                        } catch { ui.problem = AssistantError.stale.rawValue }
                    }
                }.disabled(model.scanning || model.working || ui.checking)
            } else if item.verified > 0 {
                Text("Al ejecutar el lote · \(item.verified) verificados · \(size(item.reduction)) menos en disco")
                if item.restored > 0 {
                    Text(
                        "Restaurados después · \(item.restored) de \(item.verified). El ahorro inicial ya no representa el espacio actual."
                    ).foregroundStyle(.secondary)
                }
                Button("Historial y deshacer") { model.openOptimizer(history: true) }
                    .disabled(model.scanning || model.working)
            }
        }.panel()
    }
}
