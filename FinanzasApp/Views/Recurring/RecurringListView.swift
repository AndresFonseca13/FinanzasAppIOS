import SwiftUI
import SwiftData

struct RecurringListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \RecurringTransaction.startDate, order: .reverse)
    private var allItems: [RecurringTransaction]

    @State private var showingAdd = false
    @State private var itemToEdit: RecurringTransaction?

    private var activeItems: [RecurringTransaction] { allItems.filter { $0.isActive } }
    private var inactiveItems: [RecurringTransaction] { allItems.filter { !$0.isActive } }

    var body: some View {
        Group {
            if allItems.isEmpty {
                EmptyStateView(
                    icon: "repeat.circle",
                    title: "Sin recurrentes",
                    message: "Crea un gasto o ingreso recurrente para que se genere automáticamente.",
                    actionTitle: "Crear recurrente",
                    action: { showingAdd = true }
                )
            } else {
                List {
                    if !activeItems.isEmpty {
                        Section("Activas") {
                            ForEach(activeItems) { item in
                                recurringRow(item)
                            }
                            .onDelete { indexSet in
                                for i in indexSet { modelContext.delete(activeItems[i]) }
                                try? modelContext.save()
                            }
                        }
                    }

                    if !inactiveItems.isEmpty {
                        Section("Inactivas") {
                            ForEach(inactiveItems) { item in
                                recurringRow(item)
                            }
                            .onDelete { indexSet in
                                for i in indexSet { modelContext.delete(inactiveItems[i]) }
                                try? modelContext.save()
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Recurrentes")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingAdd = true } label: {
                    Image(systemName: "plus.circle.fill")
                }
            }
        }
        .sheet(isPresented: $showingAdd) {
            AddRecurringView()
        }
        .sheet(item: $itemToEdit) { item in
            AddRecurringView(itemToEdit: item)
        }
    }

    // MARK: - Row

    @ViewBuilder
    private func recurringRow(_ item: RecurringTransaction) -> some View {
        HStack(spacing: 12) {
            // Tap area → editar
            Button { itemToEdit = item } label: {
                HStack(spacing: 12) {
                    Image(systemName: item.category?.icon ?? "repeat")
                        .font(.system(size: 16))
                        .frame(width: 40, height: 40)
                        .background((item.category?.color ?? AppTheme.accentBlue).opacity(0.15))
                        .foregroundStyle(item.category?.color ?? AppTheme.accentBlue)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.descriptionText)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundStyle(.primary)

                        HStack(spacing: 6) {
                            Text(item.frequency.rawValue)
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(AppTheme.accentBlue.opacity(0.15))
                                .foregroundStyle(AppTheme.accentBlue)
                                .clipShape(Capsule())

                            if item.isActive {
                                Text("Próx: \(DateHelper.dayMonthFormatter.string(from: item.nextDueDate))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Inactiva")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Spacer()

                    Text("\(item.type == .ingreso ? "+" : "-")\(CurrencyFormatter.format(item.amount))")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(item.type == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed)
                }
            }
            .buttonStyle(.plain)

            // Toggle activo/inactivo
            Toggle("", isOn: Binding(
                get: { item.isActive },
                set: { newValue in
                    item.isActive = newValue
                    try? modelContext.save()
                }
            ))
            .labelsHidden()
        }
    }
}
