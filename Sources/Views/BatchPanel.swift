import Combine
import SwiftUI

private final class BatchState: ObservableObject {
    @Published var running = false
    @Published var saving = false
    @Published var stopping = false
    @Published var count = 0
    @Published var destination: URL?
    @Published var password = ""
    @Published var confirmation = ""
    @Published var estimate: Int64?
    @Published var message = ""
    @Published var completed = false
    var task: Task<Void, Never>?

    func start(_ batch: BatchProjection, folder: URL? = nil) {
        guard !running else { return }
        saving = folder != nil
        let pass = saving ? password : ""
        if saving {
            password = ""
            confirmation = ""
        }
        count = 0
        running = true
        stopping = false
        message = ""
        if !saving { estimate = nil }
        task = Task.detached(priority: .utility) { [weak self] in
            let outcome = Result<Int64?, Error> {
                if let folder {
                    try batch.save(to: folder, password: pass, cancelled: { Task.isCancelled }) { n, area in
                        DispatchQueue.main.async { [weak self] in
                            self?.count = n
                            self?.destination = area
                        }
                    }
                    return nil
                }
                return try batch.simulate(cancelled: { Task.isCancelled }) { n in
                    if n % 10 == 0 || n == batch.files.count {
                        DispatchQueue.main.async { [weak self] in self?.count = n }
                    }
                }
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.running = false
                switch outcome {
                case .success(let result):
                    if let result { self.estimate = result } else { self.completed = true }
                case .failure(let error):
                    if (error as? ReadFailure) == .cancelled {
                        self.message = "Operación detenida."
                    } else {
                        self.message =
                            (error as? ReadFailure)?.rawValue ?? (error as? BatchFailure)?.rawValue
                            ?? "Operación interrumpida. Comprueba el destino y los permisos."
                    }
                }
            }
        }
    }
}

struct BatchPanel: View {
    let batch: BatchProjection
    let showNames: Bool
    @StateObject private var ui = BatchState()
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Simular y conservar", systemImage: "lock.shield").font(.title2.bold())
                Spacer()
                Button("Cerrar") { dismiss() }.keyboardShortcut(.cancelAction).disabled(ui.running)
            }
            Text(
                "\(sessionCountText(batch.files.count)) · \(batch.files.count - batch.compressed) JSONL · \(batch.compressed) ZST · \(size(batch.bytes)) de contenido"
            )
            HStack {
                metric("En disco", batch.disk)
                metric("Copias cifradas", batch.destination)
                metric("Espacio liberado", 0)
            }.panel()
            Text(
                "Se conservan los originales. La copia suma \(size(batch.destination - batch.bytes)) de cabeceras y autenticación al contenido. En el destino pueden ocuparse más bloques."
            ).foregroundStyle(.secondary)
            Divider()
            if ui.running {
                ProgressView(value: Double(ui.count), total: Double(batch.files.count))
                HStack {
                    Text(
                        "\(ui.saving ? "Copias verificadas" : "Sesiones simuladas") · \(ui.count) de \(batch.files.count)"
                    )
                    Spacer()
                    Button(ui.saving ? "Parar tras este archivo" : "Detener") {
                        ui.stopping = true
                        ui.task?.cancel()
                    }.disabled(ui.stopping)
                }
            } else {
                if !ui.message.isEmpty { Text(ui.message).foregroundStyle(.orange) }
                if let area = ui.destination {
                    Label(
                        "Copias verificadas · \(ui.count) de \(batch.files.count)",
                        systemImage: ui.completed ? "checkmark.seal.fill" : "exclamationmark.triangle"
                    )
                    .font(.headline).foregroundStyle(ui.completed ? Color.teal : Color.orange)
                    Text(
                        "Archivos numerados en el orden de la lista. En Copias puedes verificar, leer o extraer cada uno. Solo confía en los primeros \(ui.count) archivos verificados."
                    )
                    if showNames {
                        ScrollView {
                            LazyVStack(alignment: .leading) {
                                ForEach(0..<ui.count, id: \.self) { i in
                                    Text(
                                        String(format: "%05d.cmvault", i + 1) + "   ·   Sesión "
                                            + batch.files[i].shortID
                                    ).monospacedDigit()
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.frame(height: 100)
                    }
                    Button("Mostrar carpeta en Finder") { NSWorkspace.shared.open(area) }
                } else {
                    simulation
                    Divider()
                    backup
                }
            }
        }.padding(24).frame(width: 640)
            .fixedSize(horizontal: false, vertical: true)
            .interactiveDismissDisabled(ui.running)
            .onDisappear {
                ui.task?.cancel()
                ui.password = ""
                ui.confirmation = ""
            }
    }
    private func metric(_ label: String, _ n: Int64) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).foregroundStyle(.secondary)
            Text(size(n)).font(.title2.bold()).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var simulation: some View {
        VStack(alignment: .leading, spacing: 7) {
            if batch.compressed == batch.files.count {
                Text("Todo el lote ya está comprimido con Zstandard. Se conserva tal cual.")
            } else {
                HStack {
                    Text("¿Cuánto ocuparían comprimidas?").font(.headline)
                    Spacer()
                    Button("Simular Zstandard") { ui.start(batch) }
                }
                Text(
                    "Lee los JSONL en memoria y descarta la salida. Mantiene los ZST sin cambios. La simulación no modifica las copias."
                ).foregroundStyle(.secondary)
                if let result = ui.estimate {
                    Text(
                        "Resultado hipotético · \(size(result)) en archivos (\(delta(result,batch.bytes)) respecto al contenido actual)."
                    ).bold().foregroundStyle(.indigo)
                }
            }
        }
    }
    private var backup: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Crear una copia cifrada por sesión").font(.headline)
            Text(
                "Elige una unidad privada con espacio suficiente. Guarda la contraseña aparte. No se puede recuperar. No se incluyen las cookies del navegador."
            )
            SecureField("Contraseña · mínimo 12 caracteres", text: $ui.password)
            SecureField("Repetir contraseña", text: $ui.confirmation)
            Button("Elegir carpeta y crear copias…") {
                let panel = NSOpenPanel()
                panel.canChooseFiles = false
                panel.canChooseDirectories = true
                panel.canCreateDirectories = true
                panel.prompt = "Crear copias"
                guard panel.runModal() == .OK, let url = panel.url else { return }
                ui.start(batch, folder: url)
            }.buttonStyle(.borderedProminent)
                .disabled(
                    ui.password.count < 12 || ui.password.utf8.count > 1024
                        || !ui.password.utf8.elementsEqual(ui.confirmation.utf8))
        }.textFieldStyle(.roundedBorder)
    }
}
