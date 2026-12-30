import Combine
import SwiftUI

extension Dashboard {
    var optimizationCard: some View {
        let plan = model.optimization
        let available = !plan.items.isEmpty
        let estimate = model.logPreview.flatMap { $0.matches(plan) ? $0.savings : nil }
        return HStack(spacing: 16) {
            Image(systemName: "internaldrive.fill").font(.title2).foregroundStyle(.teal)
                .frame(width: 42, height: 42).background(
                    .teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(
                    available
                        ? (estimate.map { "Ahorro estimado · " + size($0) }
                            ?? "Registros antiguos · \(size(plan.bytes)) para revisar") : "Optimización de disco"
                )
                .font(.title3.bold())
                Text(
                    available
                        ? (plan.idle
                            ? "Comprime registros antiguos sin afectar a tus conversaciones ni accesos."
                            : "Puedes calcular el ahorro ahora. La compresión espera a que cierres Codex y ChatGPT.")
                        : plan.explanation
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            VStack(spacing: 6) {
                Button(available ? "Optimizar ahora" : "Revisar opciones") { model.openOptimizer() }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .help("Revisar y confirmar antes de hacer cambios")
                Button("Historial y deshacer") { model.openOptimizer(history: true) }.buttonStyle(.link).font(
                    .callout)
            }.disabled(model.working || model.scanning)
        }.panel()
    }
}

private final class OptimizationState: ObservableObject {
    @Published var result: OptimizationRun?
    @Published var confirm = false
    @Published var undo: OptimizationRun?
    @Published var details = false
    @Published var stopping = false
    var task: Task<Void, Never>?

    func start(_ mode: OptimizationMode, model: Model, restore: OptimizationRun? = nil) {
        let plan = model.optimization
        guard !model.scanning && !model.working else { return }
        model.working = true
        stopping = false
        let total = restore?.restorable(model.audit.stored).count ?? plan.items.count
        result = OptimizationRun(mode: mode, total: total)
        let linked = mode == .compress ? model.assistantReview : nil
        let store = model.assistant
        model.assistantNotice = ""
        task = Task.detached(priority: .utility) {
            if let linked {
                do {
                    let prefs = UserDefaults.standard
                    let fresh = OptimizationPlan(
                        Scanner().run(),
                        protected: prefs.stringArray(forKey: "locks")?.contains(Kind.logs.rawValue) == true,
                        excluding: Set(prefs.stringArray(forKey: "logExclusions") ?? []))
                    guard plan.fingerprint == fresh.fingerprint else { throw AssistantError.stale }
                    try store.review(linked, plan: fresh, approve: true)
                } catch {
                    DispatchQueue.main.async {
                        model.working = false
                        model.assistantNotice =
                            "La propuesta cambió, venció o no se pudo confirmar el estado de las apps. No se modificaron registros."
                        model.readProposal()
                        self.result = nil
                        self.task = nil
                        model.refresh(fromOptimizer: true)
                    }
                    return
                }
            }
            let run = Optimizer().run(plan: plan, mode: mode, undo: restore, cancelled: { Task.isCancelled }) {
                update in
                DispatchQueue.main.async {
                    self.result = update
                    model.recordOptimization(update)
                    if let linked { try? store.record(linked, run: update, finished: false) }
                    if mode == .restore { try? store.recordRestore(update.references) }
                }
            }
            DispatchQueue.main.async {
                self.result = run
                model.working = false
                if mode == .simulate {
                    model.logPreview = SavingsPreview(run, for: plan)
                    if let preview = model.logPreview {
                        model.defaults.set(try? JSONEncoder().encode(preview), forKey: "logPreview")
                    } else {
                        model.defaults.removeObject(forKey: "logPreview")
                    }
                } else {
                    model.recordOptimization(run)
                    if mode == .restore {
                        do { try store.recordRestore(run.references) } catch {
                            model.assistantNotice =
                                "Comprueba el historial. No se pudo comunicar la restauración al asistente."
                        }
                        model.readProposal()
                    }
                    if let linked {
                        do { try store.record(linked, run: run, finished: true) } catch {
                            model.assistantNotice =
                                "No se pudo actualizar el resultado para el agente. Consulta el historial local."
                        }
                        model.assistantReview = nil
                        model.readProposal()
                    }
                    model.refresh(fromOptimizer: true)
                }
                self.task = nil
            }
        }
    }
}

struct OptimizerPanel: View {
    @ObservedObject var model: Model
    @StateObject private var ui = OptimizationState()
    @Environment(\.dismiss) var dismiss
    private var plan: OptimizationPlan { model.optimization }
    private var busy: Bool { model.scanning || model.working }
    private var outdated: Bool {
        guard let id = model.assistantReview else { return false }
        guard let proposal = model.proposal, proposal.id == id, proposal.status == .pending else { return true }
        return !proposal.matches(plan)
    }
    private var estimate: SavingsPreview? {
        guard let value = model.logPreview, value.matches(plan) else { return nil }
        return value
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Label("Optimizar el disco", systemImage: "internaldrive").font(.title2.bold())
                Spacer()
                Button("Cerrar") { dismiss() }.keyboardShortcut(.cancelAction).disabled(model.working)
            }
            Picker("Vista", selection: $model.historyOpen) {
                Text("Revisar y optimizar").tag(false)
                Text("Historial y deshacer").tag(true)
            }.pickerStyle(.segmented).labelsHidden().disabled(model.working)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !model.assistantNotice.isEmpty { Text(model.assistantNotice).foregroundStyle(.orange) }
                    if model.assistantReview != nil {
                        Label(
                            outdated
                                ? "Esta selección ya no coincide con la propuesta. Solicita otra o descártala."
                                : "Propuesta de Codex · Solo se aplica al confirmar el lote en esta ventana.",
                            systemImage: "bubble.left.and.bubble.right"
                        )
                        .foregroundStyle(outdated ? Color.orange : Color.teal)
                    }
                    if let result = ui.result, !model.historyOpen || model.working { outcome(result) }
                    if model.historyOpen { history } else { review }
                }.padding(2).frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack {
                if model.working {
                    ProgressView().controlSize(.small)
                    Text("Verificando cada archivo…")
                    Spacer()
                    Button("Parar tras este archivo") {
                        ui.stopping = true
                        ui.task?.cancel()
                    }.disabled(ui.stopping)
                } else {
                    Button(model.scanning ? "Midiendo…" : "Volver a medir") {
                        ui.result = nil
                        model.refresh(fromOptimizer: true)
                    }.disabled(busy)
                    Spacer()
                    if !model.historyOpen {
                        Button("Calcular ahorro") { ui.start(.simulate, model: model) }
                            .disabled(busy || plan.items.isEmpty)
                        Button("Comprimir y verificar…") {
                            ui.undo = nil
                            ui.confirm = true
                        }
                        .buttonStyle(.borderedProminent).disabled(
                            busy || !plan.canApply || outdated || estimate?.count == 0)
                    }
                }
            }
        }.padding(22).frame(width: 680, height: 550)
            .onDisappear { model.assistantReview = nil }
            .interactiveDismissDisabled(model.working)
            .alert(
                ui.undo == nil ? "¿Comprimir los registros del lote?" : "¿Restaurar los registros disponibles?",
                isPresented: $ui.confirm
            ) {
                Button("Cancelar", role: .cancel) {}
                Button(ui.undo == nil ? "Comprimir" : "Restaurar") {
                    ui.start(ui.undo == nil ? .compress : .restore, model: model, restore: ui.undo)
                }
            } message: {
                if ui.undo != nil {
                    Text(
                        "Se recuperarán los archivos coincidentes en sus carpetas originales y se retirarán sus copias comprimidas tras la comprobación. No se sobrescribirá ningún archivo."
                    )
                } else {
                    Text(
                        "Hasta \(plan.items.count) registros · \(size(plan.bytes)). Cada original se retira solo después de verificar la copia comprimida local, sin cifrado adicional. Puedes deshacerlo desde el historial."
                    )
                }
            }
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                metric("Registros del lote", String(plan.items.count))
                metric("Tamaño actual", size(plan.bytes))
                metric("Ahorro estimado", size(estimate?.savings))
            }.panel()
            if estimate?.count == 0 {
                Text("Ningún registro ahorraría más de 64 KiB. Conservaremos los originales.").foregroundStyle(
                    .secondary)
            }
            Label(plan.explanation, systemImage: plan.canApply ? "checkmark.circle" : "info.circle")
                .fixedSize(horizontal: false, vertical: true)
            if plan.protected {
                Button("Quitar protección de registros") {
                    model.setLock(.logs)
                    ui.result = nil
                }.disabled(busy)
            } else {
                Text(
                    "Calcular ahorro prueba la compresión en memoria y conserva solo la estimación local. Solo se consideran registros de diagnóstico de más de siete días, entre 128 KiB y 16 MiB."
                )
                Text(
                    "Solo se comprimen registros si ahorras más de 64 KiB y la copia ocupa menos espacio en disco. El espacio libre de la Mac también depende de otras aplicaciones."
                )
                .foregroundStyle(.secondary)
                let included = Set(plan.items.map(\.id))
                DisclosureGroup("Revisar archivos y exclusiones", isExpanded: $ui.details) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(
                            "\(plan.excluded) excluidos · \(plan.collisions) con copia existente · \(plan.deferred) fuera del límite de 100"
                        )
                        Button("Proteger todos los registros") {
                            model.setLock(.logs)
                            ui.result = nil
                        }
                        ForEach(model.audit.candidates) { item in
                            HStack {
                                Text(item.relative).lineLimit(1).truncationMode(.middle).font(
                                    .caption.monospaced())
                                Spacer()
                                if !included.contains(item.id) {
                                    Text("Fuera del lote").font(.caption).foregroundStyle(.secondary)
                                }
                                Text(size(item.bytes))
                                Button(model.logExclusions.contains(item.reference) ? "Incluir" : "Excluir") {
                                    model.exclude(item)
                                    ui.result = nil
                                }
                            }
                        }
                    }.padding(.top, 7)
                }.disabled(busy)
            }
            Label(
                "No se tocan conversaciones, perfiles, cookies, cachés ni procesos.",
                systemImage: "lock.shield.fill"
            )
            .font(.callout).foregroundStyle(.teal)
        }.fixedSize(horizontal: false, vertical: true)
    }

    private func metric(_ label: String, _ amount: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.callout).foregroundStyle(.secondary)
            Text(amount).font(.title2.bold()).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func outcome(_ run: OptimizationRun) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if model.working {
                ProgressView(value: Double(run.processed), total: Double(max(1, run.total)))
                Text("\(run.processed) de \(run.total) registros")
            } else {
                Text(
                    run.mode == .simulate
                        ? "Simulación · 0 B liberados" : (run.mode == .compress ? "Compresión" : "Restauración")
                )
                .font(.headline)
                details(run)
                if run.mode == .compress && run.done > 0 {
                    Button("Ver historial y deshacer") { model.historyOpen = true }.buttonStyle(.link)
                }
            }
        }.panel()
    }

    private func details(_ run: OptimizationRun) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(
                "Verificados · \(run.done) de \(run.total)     Sin ahorro · \(run.unchanged)     Errores · \(run.failed)"
            )
            if run.done > 0 {
                Text("\(size(run.before)) → \(size(run.after)) en archivos verificados").monospacedDigit()
                if run.mode == .simulate {
                    Text("Ahorro posible · \(size(run.before - run.after)) antes de comprobar bloques").bold()
                } else {
                    let difference = run.diskAfter - run.diskBefore
                    Text(
                        difference < 0
                            ? "Los archivos ocupan \(size(-difference)) menos en disco."
                            : "Los archivos ocupan \(size(difference)) más en disco."
                    ).bold()
                }
            }
            if !run.note.isEmpty {
                Text(run.note).foregroundStyle(.orange)
            } else if !run.complete {
                Text("Operación incompleta").foregroundStyle(.orange)
            }
        }.font(.callout)
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Últimos 20 lotes en esta Mac. Puedes recuperar copias individuales desde Mantenimiento.")
                .foregroundStyle(.secondary)
            if model.logHistory.runs.isEmpty {
                Label("Todavía no hay operaciones por lotes.", systemImage: "clock").panel()
            }
            ForEach(model.logHistory.runs) { run in
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text(run.mode == .restore ? "Restauración" : "Compresión").font(.headline)
                        Spacer()
                        Text(dateText(run.date)).foregroundStyle(.secondary)
                    }
                    details(run)
                    if run.mode == .compress && run.done > 0 {
                        let matches = run.restorable(model.audit.stored)
                        if matches.isEmpty {
                            Text("Sin copias pendientes que coincidan con este lote.").font(.callout)
                        } else {
                            Button("Deshacer · \(matches.count) de \(run.done)…") {
                                var subset = run
                                subset.references = Set(matches.map(\.reference))
                                ui.undo = subset
                                ui.confirm = true
                            }.disabled(busy || !plan.idle)
                            if !plan.idle { Text("Requiere Codex y ChatGPT cerrados.").font(.caption) }
                        }
                    }
                }.panel()
            }
        }
    }
}
