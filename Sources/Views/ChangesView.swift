import SwiftUI

extension Dashboard {
    var changesView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Cambios de espacio").font(.title.bold())
                    Spacer()
                    Picker("Comparar con", selection: $model.period) {
                        ForEach(ComparisonPeriod.allCases, id: \.self) { period in
                            Text(
                                period == .reference
                                    ? (model.baseline == nil ? "Anterior" : "Fijada") : period.rawValue
                            )
                            .tag(period)
                        }
                    }.labelsHidden().pickerStyle(.segmented).fixedSize()
                }
                if let report = model.changes {
                    HStack {
                        Label(dateText(report.previous.id) + "  →  " + dateText(sample.id), systemImage: "clock")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Elegir en Evolución") { model.page = .timeline }
                    }
                    HStack(spacing: 12) {
                        changeMetric("Disco ocupado", "internaldrive", report.disk, "Cambio total en la Mac")
                        changeMetric(
                            "Datos de Codex", "square.stack.3d.up", report.codex, "Seis ubicaciones locales")
                        changeMetric("Sin atribuir", "questionmark.circle", report.residual, "Disco menos Codex")
                    }
                    memoryContext(report)
                    HStack {
                        Text("Por categoría").font(.title3.bold())
                        Spacer()
                        Toggle("Incluir sin cambios", isOn: $model.includeUnchanged).toggleStyle(.checkbox)
                        Button("Mi plan (\(model.selected.count))") { model.page = .plan }
                    }
                    changeTable(report)
                    Text(
                        "Elige una fila para ver qué contiene y qué conviene conservar. Cada intervalo usa las mediciones mostradas arriba."
                    )
                    .font(.callout).foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 15) {
                        Image(systemName: "clock.arrow.circlepath").font(.largeTitle).foregroundStyle(.indigo)
                        Text("Sin comparación disponible").font(.title3.bold())
                        Text(model.comparisonHint).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        HStack {
                            if model.period != .reference {
                                Button(model.baseline == nil ? "Usar medición anterior" : "Usar referencia fija") {
                                    model.period = .reference
                                }.buttonStyle(.borderedProminent)
                            } else {
                                Button("Medir ahora") { model.refresh() }.disabled(model.scanning || model.working)
                                    .buttonStyle(.borderedProminent)
                            }
                            Button("Ver historial") { model.page = .timeline }
                        }
                    }.padding(.vertical, 54).frame(maxWidth: .infinity).panel()
                }
            }.padding(22)
        }
    }

    private func memoryContext(_ report: StorageComparison) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                Label("Swap de macOS", systemImage: "arrow.left.arrow.right")
                Text(sample.swap.map { delta($0, report.previous.swap) } ?? "—")
                    .monospacedDigit().bold()
                Divider().frame(height: 14)
                Text("RAM del grupo")
                Text(sample.rss.map { delta($0, report.previous.rss) } ?? "—")
                    .monospacedDigit().bold()
                Spacer()
                Button("Ver swap") {
                    model.metric = "Swap"
                    model.page = .timeline
                }
                Button("Procesos") { showJobs() }
            }
            if let signal = report.swapCoincidence {
                Label(signal.title, systemImage: "arrow.left.arrow.right").font(.headline).foregroundStyle(.orange)
                Text(signal.body).fixedSize(horizontal: false, vertical: true)
            }
            Text(
                report.disk == nil
                    ? "Faltan datos del disco o cambió su capacidad. El swap corresponde a toda la Mac."
                    : "El swap es de toda la Mac. Puede influir en el disco junto con otras apps y los bloques compartidos de APFS. La RAM no se suma al disco."
            )
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.panel()
    }

    private func changeMetric(_ title: String, _ icon: String, _ difference: Int64?, _ detail: String) -> some View
    {
        VStack(alignment: .leading, spacing: 9) {
            Label(title, systemImage: icon).font(.callout.weight(.medium)).foregroundStyle(.secondary)
            Text(difference.map { delta($0, 0) } ?? "—")
                .font(.system(size: 25, weight: .semibold, design: .rounded)).monospacedDigit()
                .minimumScaleFactor(0.75).lineLimit(1)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }.panel()
    }

    private func changeTable(_ report: StorageComparison) -> some View {
        let rows = report.rows.filter { model.includeUnchanged || $0.difference != 0 }
        let largest = max(1, rows.map { abs($0.difference) }.max() ?? 0)
        return VStack(spacing: 0) {
            if rows.isEmpty {
                Label("No se registraron cambios de tamaño en Codex.", systemImage: "equal.circle")
                    .padding(24).frame(maxWidth: .infinity)
            } else {
                HStack(spacing: 10) {
                    Text("Recurso").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Antes").frame(width: 90, alignment: .trailing)
                    Text("Ahora").frame(width: 90, alignment: .trailing)
                    Text("Cambio").frame(width: 98, alignment: .trailing)
                    Text("Bajó  ·  Subió").frame(width: 108)
                    Spacer().frame(width: 14)
                }.font(.callout.weight(.medium)).foregroundStyle(.secondary).padding(.bottom, 10)
                ForEach(rows) { row in
                    Divider()
                    changeRow(row, largest)
                }
            }
        }.panel()
    }

    private func changeRow(_ row: CategoryChange, _ largest: Int64) -> some View {
        let k = row.kind
        let expanded = model.expandedCategory == k
        let color: Color = row.difference > 0 ? .indigo : .teal
        let extent = max(2, 52 * Double(abs(row.difference)) / Double(largest))
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                model.expandedCategory = expanded ? nil : k
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: k.icon).foregroundStyle(k.tint).frame(width: 19)
                    Text(k.rawValue).fontWeight(.medium).frame(maxWidth: .infinity, alignment: .leading)
                    Text(size(row.previous)).frame(width: 90, alignment: .trailing)
                    Text(size(row.current)).frame(width: 90, alignment: .trailing)
                    Text(delta(row.current, row.previous)).fontWeight(.semibold).frame(
                        width: 98, alignment: .trailing)
                    ZStack {
                        Rectangle().fill(.secondary.opacity(0.4)).frame(width: 1, height: 16)
                        if row.difference != 0 {
                            Capsule().fill(color).frame(width: extent, height: 7)
                                .offset(x: row.difference > 0 ? extent / 2 : -extent / 2)
                        }
                    }.frame(width: 108).accessibilityHidden(true)
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.caption).foregroundStyle(.secondary).frame(width: 14)
                }.monospacedDigit().padding(.vertical, 13).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel(
                    "\(k.rawValue), antes \(size(row.previous)), ahora \(size(row.current)), cambio \(delta(row.current, row.previous))"
                )
                .accessibilityHint(expanded ? "Ocultar detalle" : "Mostrar detalle")
            if expanded {
                VStack(alignment: .leading, spacing: 10) {
                    Text(k.explanation).fixedSize(horizontal: false, vertical: true)
                    Text(k.advice).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if audit.buckets[k] != nil {
                        HStack {
                            Button("Ver desglose") { model.inspect(k) }
                            if k == .sessions || k == .archive {
                                Button("Ver proyectos") {
                                    model.query = ""
                                    model.fileFilter = k == .archive ? "Archivadas" : "Todas"
                                    model.project = nil
                                    model.page = .projects
                                }
                            }
                            Spacer()
                            if k.review && !model.locked.contains(k) {
                                pick(k)
                            } else {
                                Label("Protegido", systemImage: "lock.fill").foregroundStyle(.teal)
                            }
                        }
                    } else {
                        Text("Esta categoría ya no figura en la medición actual.").font(.callout.bold())
                    }
                }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10)).padding(
                        .bottom, 12)
            }
        }
    }
}
