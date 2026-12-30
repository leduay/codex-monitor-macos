import SwiftUI

extension Dashboard {
    func inspectCard(_ kind: Kind, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(label, systemImage: kind.icon).font(.headline)
                Spacer()
                Text(size(audit.buckets[kind]?.bytes)).bold().monospacedDigit()
            }
            Text(kind.explanation).fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary)
            HStack {
                if let count = audit.buckets[kind]?.count {
                    Button("Ver desglose · \(count) archivos") { model.inspect(kind) }
                } else {
                    Text("Sin datos en este equipo").foregroundStyle(.secondary)
                }
                Spacer()
                if !kind.review { Label("Protegido", systemImage: "lock.fill").foregroundStyle(.teal) }
            }
        }.panel()
    }
    var browserView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heading(
                    "Navegador integrado",
                    "Compara la memoria de los procesos con el espacio que ocupa el navegador en disco."
                )
                HStack {
                    Button("Ver disco por sitio") { model.page = .sites }
                    Button("Medir una tarea") { model.page = .activity }
                }
                rendererPanel
                inspectCard(.browser, "Perfil y datos de sitios · Disco")
                inspectCard(.browserCache, "Caché del navegador · Disco")
                VStack(alignment: .leading, spacing: 10) {
                    Label("Cómo conservar el trabajo de mañana", systemImage: "lock.shield.fill").font(.headline)
                    Text(
                        "Guarda los cambios pendientes en cada sitio. Si necesitas acceso sin conexión, conserva también sus archivos temporales. Para reducir futuras descargas en el disco interno, revisa la ubicación de descarga en los ajustes del navegador."
                    )
                    Text("En ningún caso se cierran pestañas ni se vacía el navegador desde este monitor.")
                        .foregroundStyle(.secondary)
                    Link(
                        "Consultar la guía del navegador",
                        destination: URL(string: "https://learn.chatgpt.com/docs/browser")!)
                }.panel()
            }.padding(22)
        }
    }
    var extensionsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heading(
                    "Complementos y conexiones",
                    "MCP conecta la aplicación con herramientas y servicios. Esta vista mide sus componentes locales. El tamaño no indica cuántos conectores están habilitados."
                )
                inspectCard(.plugins, "Plugins y habilidades")
                inspectCard(.runtime, "Entornos de ejecución")
                inspectCard(.mcp, "Perfiles de aplicaciones MCP")
                inspectCard(.mcpCache, "Cachés de aplicaciones MCP")
                Button("Examinar procesos locales") { showJobs() }
            }.padding(22)
        }
    }

    func protect(_ k: Kind) -> some View {
        Button {
            model.setLock(k)
        } label: {
            Label(
                model.locked.contains(k) ? "Quitar protección" : "Proteger",
                systemImage: model.locked.contains(k) ? "lock.fill" : "lock.open")
        }.help("La protección excluye esta categoría de tu plan y bloquea su compresión en la app.")
    }
    var plan: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heading(
                    "Plan de revisión",
                    "Marca las categorías que quieres estudiar. Proteger una categoría la retira del plan. El perfil, el historial y las conversaciones siempre están protegidos."
                )
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(size(audit.sum(model.selected))).font(
                            .system(size: 32, weight: .bold, design: .rounded))
                        Text("Tamaño de la selección · el espacio recuperable puede ser menor.").foregroundStyle(
                            .secondary)
                    }
                    Spacer()
                    Label("Simulación", systemImage: "eye").foregroundStyle(.indigo)
                }.panel()
                HStack {
                    Label(
                        "Sesiones · \(model.sessionPlan.chosen.count) en revisión",
                        systemImage: "doc.text.magnifyingglass")
                    Spacer()
                    Button("Revisar sesiones") { model.page = .sessions }
                }.panel()
                ForEach(audit.ordered.filter(\.review)) { k in
                    VStack(alignment: .leading, spacing: 11) {
                        HStack {
                            Label(k.rawValue, systemImage: k.icon).font(.headline)
                            Spacer()
                            Text(size(audit.buckets[k]?.bytes)).bold()
                        }
                        Text(k.advice).foregroundStyle(.secondary)
                        HStack {
                            if !model.locked.contains(k) {
                                pick(k)
                            } else {
                                Label("Protegido", systemImage: "lock.fill").foregroundStyle(.teal)
                            }
                            Spacer()
                            protect(k)
                            Button("Ver desglose") { model.inspect(k) }
                        }
                    }.panel()
                }
                Button("Revisar mantenimiento de registros") { model.page = .logs }
            }.padding(22)
        }
    }

    var maintenance: some View {
        let busy = audit.jobs?.isEmpty != true
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                heading(
                    "Registros de diagnóstico",
                    "Solo se ofrecen registros .log de Codex sin cambios en siete días, entre 128 KiB y 16 MiB. Confirma cada operación individual o revisa el lote desde Optimizar ahora. Se requiere que Codex y ChatGPT estén cerrados."
                )
                optimizationCard
                if busy {
                    Label(
                        "En pausa. Puedes seguir trabajando. El monitor no cerrará aplicaciones.",
                        systemImage: "pause.circle.fill"
                    ).foregroundStyle(.orange).panel()
                }
                if !model.status.isEmpty { Text(model.status).panel() }
                if model.working { ProgressView("Verificando el registro…") }
                HStack {
                    Text("Comprimidos · \(audit.stored.count)").font(.title3.bold())
                    Spacer()
                    Text(size(audit.stored.reduce(0) { $0 + $1.bytes })).monospacedDigit()
                }
                ForEach(audit.stored) { item in logRow(item, true, busy) }
                Text("Candidatos · \(audit.candidates.count)").font(.title3.bold())
                if model.locked.contains(.logs) {
                    Label("Registros protegidos en Mi plan", systemImage: "lock.fill").foregroundStyle(.teal)
                }
                if audit.candidates.isEmpty {
                    Text("No hay archivos que cumplan los criterios.").foregroundStyle(.secondary)
                }
                ForEach(audit.candidates) { item in
                    logRow(
                        item, false,
                        busy || model.locked.contains(.logs) || model.logExclusions.contains(item.reference))
                }
            }.padding(22)
        }
        .alert(
            model.logRestoring ? "¿Restaurar este registro?" : "¿Comprimir este registro?",
            isPresented: Binding(get: { model.logPending != nil }, set: { if !$0 { model.logPending = nil } }),
            presenting: model.logPending
        ) { item in
            Button("Cancelar", role: .cancel) {}
            Button(model.logRestoring ? "Restaurar" : "Comprimir y verificar") {
                model.applyLog(item, restore: model.logRestoring)
            }
        } message: { item in
            Text(
                item.relative + " · " + size(item.bytes) + "\n"
                    + (model.logRestoring
                        ? "Se recuperará el contenido en su ruta original y se retirará la copia comprimida. Los archivos existentes no se sobrescriben."
                        : "Tras comprobar la copia comprimida en Application Support/CodexMonitor/Logs se retirará el registro original. Podrás restaurarlo desde aquí. La copia local no está cifrada.")
            )
        }
    }
    func logRow(_ item: LogItem, _ restore: Bool, _ blocked: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                Text(dateText(item.date)).bold()
                Text(item.relative).font(.caption.monospaced()).lineLimit(1).truncationMode(.middle)
                    .foregroundStyle(.secondary).help(item.relative)
            }
            Spacer()
            Text(size(item.bytes)).monospacedDigit()
            if !restore {
                Button(model.logExclusions.contains(item.reference) ? "Incluir" : "Excluir") {
                    model.exclude(item)
                }
                .disabled(model.working || model.scanning)
            }
            Button(restore ? "Restaurar…" : "Comprimir…") {
                model.logRestoring = restore
                model.logPending = item
            }
            .disabled(blocked || model.working || model.scanning)
        }.panel()
    }
}
