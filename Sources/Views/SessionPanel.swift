import SwiftUI
import UniformTypeIdentifiers

enum SessionAction: Identifiable {
    case preview(SessionFile)
    case backup(SessionFile)
    case load(URL)
    case batch(BatchProjection)
    var id: String {
        switch self {
        case .preview(let file): return "read" + file.id
        case .backup(let file): return "save" + file.id
        case .batch: return "sessionBatch"
        case .load(let url): return "load" + url.path
        }
    }
    var title: String {
        switch self {
        case .preview: return "Lectura local"
        case .backup: return "Crear copia cifrada"
        case .batch: return "Simular y conservar"
        case .load: return "Abrir copia cifrada"
        }
    }
}
extension Dashboard {
    var vaultView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heading(
                    "Copias de conversaciones",
                    "Una copia .cmvault contiene los bytes de una sola sesión, cifrados con tu contraseña. El archivo original se mantiene en su lugar."
                )
                VStack(alignment: .leading, spacing: 13) {
                    Label("Guardar una sesión", systemImage: "lock.doc.fill").font(.title3.bold())
                    Text(
                        "En Proyectos abre el menú de la sesión y elige «Crear copia cifrada». Puedes guardarla en una unidad externa. La app comprueba la copia antes de confirmar el guardado."
                    )
                    HStack {
                        Button("Ir a Proyectos") { model.page = .projects }
                        Button("Revisar varias sesiones…") { model.page = .sessions }
                    }
                }.panel()
                VStack(alignment: .leading, spacing: 13) {
                    Label("Leer o recuperar una copia", systemImage: "key.fill").font(.title3.bold())
                    Text(
                        "Abre una copia en memoria o extrae el archivo JSONL o ZST a una carpeta nueva. No se modifica el índice de Codex ni se vuelven a insertar conversaciones."
                    )
                    Button("Elegir copia…") {
                        let picker = NSOpenPanel()
                        picker.canChooseDirectories = false
                        picker.allowsMultipleSelection = false
                        if let type = UTType(filenameExtension: "cmvault") { picker.allowedContentTypes = [type] }
                        if picker.runModal() == .OK, let url = picker.url { model.sheet = .load(url) }
                    }.buttonStyle(.borderedProminent)
                }.panel()
                Text(
                    "Conserva tu contraseña de forma segura. El monitor no puede recuperarla. Las copias se procesan por bloques. No se guardan cookies, accesos del navegador ni archivos de proyecto adjuntos por separado. El historial puede contener datos privados."
                ).foregroundStyle(.secondary)
            }.padding(22)
        }
    }
}
final class PanelState: ObservableObject {
    @Published var password = ""
    @Published var confirmation = ""
    @Published var note = ""
    @Published var reading: Reading?
    @Published var processing = false
    @Published var success = false
    @Published var extraction = false
    var task: Task<Void, Never>?
    func perform(_ work: @escaping () throws -> Reading?, success message: String = "") {
        guard !processing else { return }
        processing = true
        note = ""
        task = Task.detached(priority: .userInitiated) { [weak self] in
            let result = Result { try work() }
            if Task.isCancelled { return }
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.processing = false
                switch result {
                case .success(let value):
                    self.reading = value
                    self.success = value == nil
                    self.note = message
                    self.password = ""
                    self.confirmation = ""
                case .failure(let error):
                    self.note =
                        (error as? ReadFailure)?.rawValue
                        ?? "No se pudo completar la operación. Revisa la ubicación y los permisos."
                }
            }
        }
    }
}
struct SessionPanel: View {
    let action: SessionAction
    @Environment(\.dismiss) var dismiss
    @StateObject var state = PanelState()
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(action.title, systemImage: "lock.shield").font(.title2.bold())
                Spacer()
                Button("Cerrar") { dismiss() }.keyboardShortcut(.cancelAction).disabled(
                    state.processing && !previewing)
            }
            Divider()
            if state.processing {
                ProgressView("Procesando en esta Mac…").frame(maxWidth: .infinity, minHeight: 135)
            }
            if !state.note.isEmpty {
                Text(state.note).foregroundStyle(state.success ? Color.teal : Color.orange).fixedSize(
                    horizontal: false, vertical: true)
            }
            if let reading = state.reading {
                reader(reading)
            } else if !state.success && !state.processing {
                switch action {
                case .preview(let file):
                    Text("Sesión " + file.shortID + " · " + size(file.bytes))
                    if !state.note.isEmpty { Button("Reintentar") { read(file) } }
                case .backup(let file):
                    Text(
                        "Sesión \(file.shortID) · \(size(file.identity.size)) · "
                            + (file.compressed ? "JSONL comprimido con Zstandard" : "JSONL"))
                    if file.identity.size > Vault.maxBytes {
                        Text(
                            "Esta sesión supera los 16 GiB permitidos para una copia cifrada. El archivo se mantiene intacto."
                        )
                    } else {
                        Text(
                            "Utiliza una contraseña única de al menos 12 caracteres. Guárdala por separado. Si la pierdes, no podrás abrir esta copia."
                        )
                        password
                        SecureField("Repetir contraseña", text: $state.confirmation).textFieldStyle(.roundedBorder)
                        Button("Elegir destino…") { save(file) }.buttonStyle(.borderedProminent).disabled(
                            !valid || !state.password.utf8.elementsEqual(state.confirmation.utf8))
                    }
                case .batch: EmptyView()
                case .load(let url):
                    Text(url.lastPathComponent).bold().lineLimit(1)
                    password
                    HStack {
                        Button("Abrir en memoria") {
                            let pass = state.password
                            state.perform { try Vault.preview(url, password: pass) }
                        }.buttonStyle(.borderedProminent)
                        Button("Verificar integridad") {
                            let pass = state.password
                            state.perform(
                                {
                                    try Vault.checkArchive(url, password: pass)
                                    return nil
                                }, success: "Contraseña e integridad verificadas. No se extrajo ningún archivo.")
                        }
                        Button("Extraer archivo…") { state.extraction = true }
                    }.disabled(!valid)
                }
            }
        }.padding(24).frame(width: 650)
            .onAppear { if case .preview(let file) = action { read(file) } }
            .onDisappear {
                state.task?.cancel()
                state.reading = nil
                state.password = ""
                state.confirmation = ""
            }
            .interactiveDismissDisabled(state.processing && !previewing)
            .alert("¿Extraer una copia sin cifrar?", isPresented: $state.extraction) {
                Button("Cancelar", role: .cancel) {}
                Button("Elegir carpeta…") { if case .load(let url) = action { extract(url) } }
            } message: {
                Text(
                    "El archivo puede contener información privada. Selecciona una carpeta segura fuera de Codex y de cualquier carpeta pública o sincronizada."
                )
            }
    }
    var previewing: Bool {
        if case .preview = action { return true }
        return false
    }
    var valid: Bool { state.password.count >= 12 && state.password.utf8.count <= 1024 }
    var password: some View { SecureField("Contraseña", text: $state.password).textFieldStyle(.roundedBorder) }
    func read(_ file: SessionFile) { state.perform { try Reading.read(file) } }
    func save(_ file: SessionFile) {
        let picker = NSSavePanel()
        picker.nameFieldStringValue = "Sesion-\(file.shortID).cmvault"
        if let type = UTType(filenameExtension: "cmvault") { picker.allowedContentTypes = [type] }
        guard picker.runModal() == .OK, let url = picker.url else { return }
        let pass = state.password
        state.perform(
            {
                try Vault.save(file, to: url, password: pass)
                return nil
            }, success: "Copia guardada y verificada. El archivo original se conserva.")
    }
    func extract(_ url: URL) {
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.canCreateDirectories = true
        guard picker.runModal() == .OK, let folder = picker.url else { return }
        let pass = state.password
        state.perform(
            {
                _ = try Vault.extract(url, password: pass, to: folder)
                return nil
            },
            success:
                "Archivo recuperado y verificado en la carpeta seleccionada. El índice de Codex no se ha modificado."
        )
    }
    func reader(_ value: Reading) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if case .preview(let file) = action {
                Text(
                    "\(size(file.identity.size)) de archivo · " + (file.compressed ? "Zstandard (.zst) · " : "")
                        + "\(size(value.expanded)) leídos sin comprimir"
                ).bold()
            }
            Text(
                "\(value.rows) eventos válidos · \(value.messages) mensajes · \(value.calls) llamadas a herramientas"
            )
            Text(
                "Hasta 40 mensajes y 1.200 caracteres por mensaje. Se muestran solo mensajes etiquetados como usuario o asistente. Pueden contener instrucciones y datos privados. Se omiten líneas de más de 1 MiB."
            ).foregroundStyle(.secondary).font(.callout)
            if value.partial || value.skipped > 0 {
                Text(
                    "Lectura parcial · \(value.skipped) líneas omitidas o inválidas"
                        + (value.partial ? " · límite de lectura alcanzado" : "")
                ).foregroundStyle(.orange)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if value.excerpts.isEmpty {
                        Text("No se encontraron mensajes compatibles. Conserva el archivo original.")
                    }
                    ForEach(value.excerpts) { msg in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(msg.user ? "Tú" : "Asistente").font(.headline).foregroundStyle(
                                msg.user ? Color.indigo : Color.teal)
                            Text(verbatim: msg.text).fixedSize(horizontal: false, vertical: true).textSelection(
                                .enabled)
                        }.panel()
                    }
                }
            }.frame(height: 365)
        }
    }
}
