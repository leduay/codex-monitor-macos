import Foundation

extension Kind {
    var icon: String {
        switch self {
        case .sessions: return "bubble.left.and.bubble.right"
        case .archive: return "archivebox"
        case .history: return "cylinder.split.1x2"
        case .recovery: return "arrow.counterclockwise.circle"
        case .images: return "photo.stack"
        case .worktrees: return "point.3.connected.trianglepath.dotted"
        case .plugins: return "puzzlepiece.extension"
        case .other: return "shippingbox"
        case .browser: return "globe"
        case .mcp, .mcpCache: return "square.grid.3x3"
        case .app: return "macwindow"
        case .browserCache, .appCache: return "bolt.horizontal.circle"
        case .update: return "arrow.down.circle"
        case .logs: return "doc.text"
        case .runtime: return "terminal"
        }
    }
    var explanation: String {
        switch self {
        case .sessions:
            return
                "Los archivos JSONL guardan eventos de una conversación, uno por línea. Zstandard (.zst) comprime esos mismos datos. Una sesión antigua todavía puede ser necesaria."
        case .archive:
            return
                "El historial archivado sigue ocupando espacio local. La extensión .zst indica compresión y no implica que una conversación se pueda borrar."
        case .history:
            return
                "SQLite organiza información en una base de datos. El archivo WAL puede contener cambios recientes y SHM coordina las lecturas. Una copia de un solo archivo puede quedar incompleta."
        case .recovery:
            return
                "Datos auxiliares para recuperar el trabajo después de una interrupción. Su antigüedad no basta para saber si se necesitan."
        case .browser:
            return
                "Las cookies mantienen accesos. IndexedDB y el almacenamiento local pueden guardar borradores, preferencias y trabajo sin sincronizar. Los Service Workers también permiten trabajar sin conexión."
        case .mcp:
            return
                "Las interfaces de conectores pueden mantener datos independientes de los del navegador. El tamaño de un perfil local no indica cuánto usa su servidor."
        case .browserCache:
            return
                "Archivos web y código compilado que aceleran las visitas. Algunos sitios los necesitan sin conexión. Los datos persistentes del navegador se miden por separado."
        case .appCache, .mcpCache:
            return
                "Recursos auxiliares que aceleran la carga. Volver a descargarlos requiere conexión y algunas interfaces tardarán más en abrirse."
        case .logs:
            return
                "Registros de diagnóstico que ayudan a investigar fallos. Pueden incluir rutas y detalles privados. La antigüedad se calcula por fecha de modificación."
        case .update:
            return
                "Paquetes de instalación y componentes del actualizador. El tamaño puede subir temporalmente al preparar una versión nueva."
        case .plugins, .runtime:
            return
                "Complementos, habilidades y herramientas locales que pueden usarse en más de un proyecto. El tamaño no indica si siguen en uso."
        case .images: return "Resultados generados que pueden ser la única copia de un entregable."
        case .worktrees: return "Carpetas de trabajo de Git que pueden contener cambios sin confirmar."
        case .other, .app:
            return
                "Recursos con funciones distintas. Se mantienen juntos y fuera de las operaciones de mantenimiento."
        }
    }
}

struct Finding: Identifiable {
    let id: String
    let title: String
    let body: String
    let category: Kind?
}

extension Audit {
    func findings(previous: Sample?, limit: Int, rendererTrend: RendererTrend? = nil) -> [Finding] {
        var items: [Finding] = []
        if sample.issues > 0 || !indexOK {
            items.append(
                Finding(
                    id: "partial", title: "Medición parcial",
                    body:
                        "Algunos datos no están disponibles. Repite la medición antes de tomar decisiones sobre los tamaños.",
                    category: nil))
        }
        if let free = sample.free, free < Int64(limit) * GiB {
            items.append(
                Finding(
                    id: "free", title: "Quedan \(size(free)) libres",
                    body:
                        "Estás por debajo de tu aviso de \(limit) GiB. Antes de iniciar una descarga grande, elige un destino con espacio suficiente.",
                    category: nil))
        }
        if let trend = rendererTrend, trend.points.last?.date == sample.id, let finding = trend.finding {
            items.append(finding)
        }
        if let report = StorageComparison(previous: previous, current: sample) {
            if let top = report.rows.max(by: { $0.difference < $1.difference }),
                top.difference >= 64 * 1024 * 1024
            {
                let kind = top.kind
                let diff = top.difference
                items.append(
                    Finding(
                        id: "growth", title: "\(kind.rawValue) creció \(size(diff))", body: kind.advice,
                        category: kind))
            }
            if let signal = report.swapCoincidence {
                items.append(signal)
            } else if let used = report.disk, used > GiB / 2, report.codex < used / 4 {
                items.append(
                    Finding(
                        id: "outside", title: "El disco perdió \(size(used)) libres",
                        body:
                            "Los datos medidos de Codex explican menos de una cuarta parte del cambio neto. Compara el swap y la actividad de otras aplicaciones.",
                        category: nil))
            }
        }
        if let amount = buckets[.update]?.bytes, amount > GiB {
            items.append(
                Finding(
                    id: "update", title: "\(size(amount)) en el área del actualizador",
                    body:
                        "Vuelve a medir después de la próxima actualización. Intervenir durante la instalación podría interrumpirla.",
                    category: .update))
        }
        if let swap = sample.swap, swap > Int64(ProcessInfo.processInfo.physicalMemory) / 3 {
            items.append(
                Finding(
                    id: "swap", title: "macOS usa \(size(swap)) para intercambio",
                    body:
                        "Antes de lanzar más tareas en paralelo, comprueba la presión de memoria. Esta cifra incluye todas las apps.",
                    category: nil))
        }
        let known = ranked.filter { !$0.id.isEmpty }
        if let largest = known.first {
            items.append(
                Finding(
                    id: "largest", title: "\(size(largest.bytes)) en el proyecto más grande",
                    body:
                        "Incluye \(largest.files.count) archivos de sesión. Revisa los de mayor tamaño y respalda las conversaciones importantes antes de tomar decisiones.",
                    category: .sessions))
        }
        if let data = buckets[.browserCache], let profile = buckets[.browser] {
            items.append(
                Finding(
                    id: "web", title: "\(size(data.bytes)) en recursos web temporales",
                    body:
                        "Los \(size(profile.bytes)) del perfil quedan protegidos. Si debes seguir trabajando sin conexión, conserva también la caché.",
                    category: .browserCache))
        }
        return items
    }
}
