import SwiftUI
import SwiftData

struct TransactionListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query private var categories: [Category]
    @State private var viewModel = TransactionViewModel()
    @State private var showingAddTransaction = false
    @State private var showingFilters = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterBar
                summaryBar

                let filtered = viewModel.filteredTransactions(transactions)
                if filtered.isEmpty {
                    EmptyStateView(
                        icon: "tray",
                        title: "Sin transacciones",
                        message: "No hay transacciones para el periodo seleccionado. Agrega una nueva!",
                        actionTitle: "Agregar transaccion",
                        action: { showingAddTransaction = true }
                    )
                } else {
                    List {
                        ForEach(filtered) { transaction in
                            NavigationLink(destination: TransactionDetailView(transaction: transaction)) {
                                TransactionRowView(transaction: transaction)
                            }
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        }
                        .onDelete { indexSet in
                            for index in indexSet {
                                viewModel.deleteTransaction(filtered[index], context: modelContext)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Transacciones")
            .searchable(text: $viewModel.searchText, prompt: "Buscar transaccion...")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddTransaction = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingFilters.toggle()
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(destination: RecurringListView()) {
                        Image(systemName: "repeat")
                    }
                }
            }
            .sheet(isPresented: $showingAddTransaction) {
                AddTransactionView()
            }
            .sheet(isPresented: $showingFilters) {
                filterSheet
            }
        }
    }

    // MARK: - Filter Bar
    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TransactionViewModel.FilterPeriod.allCases) { period in
                    Button {
                        withAnimation { viewModel.filterPeriod = period }
                    } label: {
                        Text(period.rawValue)
                            .font(.caption)
                            .fontWeight(.medium)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(viewModel.filterPeriod == period ? AppTheme.accentBlue : Color(.tertiarySystemFill))
                            .foregroundStyle(viewModel.filterPeriod == period ? .white : .primary)
                            .clipShape(Capsule())
                    }
                }

                if viewModel.selectedType != nil {
                    Button {
                        viewModel.selectedType = nil
                    } label: {
                        HStack(spacing: 4) {
                            Text(viewModel.selectedType!.rawValue)
                            Image(systemName: "xmark.circle.fill")
                        }
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(AppTheme.warningOrange.opacity(0.2))
                        .foregroundStyle(AppTheme.warningOrange)
                        .clipShape(Capsule())
                    }
                }

                if viewModel.selectedCategory != nil {
                    Button {
                        viewModel.selectedCategory = nil
                    } label: {
                        HStack(spacing: 4) {
                            Text(viewModel.selectedCategory!.name)
                            Image(systemName: "xmark.circle.fill")
                        }
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(viewModel.selectedCategory!.color.opacity(0.2))
                        .foregroundStyle(viewModel.selectedCategory!.color)
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Summary Bar
    private var summaryBar: some View {
        let income = viewModel.totalForType(.ingreso, in: transactions)
        let expense = viewModel.totalForType(.gasto, in: transactions)
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Ingresos")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(CurrencyFormatter.format(income))
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(AppTheme.successGreen)
            }
            Spacer()
            VStack(spacing: 2) {
                Text("Balance")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(CurrencyFormatter.format(income - expense))
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(income - expense >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Gastos")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(CurrencyFormatter.format(expense))
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(AppTheme.dangerRed)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground))
    }

    // MARK: - Filter Sheet
    private var filterSheet: some View {
        NavigationStack {
            List {
                Section("Tipo") {
                    ForEach(TransactionType.allCases) { type in
                        Button {
                            viewModel.selectedType = viewModel.selectedType == type ? nil : type
                        } label: {
                            HStack {
                                Text(type.rawValue)
                                Spacer()
                                if viewModel.selectedType == type {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppTheme.accentBlue)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }

                Section("Categoria") {
                    ForEach(categories) { category in
                        Button {
                            viewModel.selectedCategory = viewModel.selectedCategory?.id == category.id ? nil : category
                        } label: {
                            HStack {
                                Image(systemName: category.icon)
                                    .foregroundStyle(category.color)
                                Text(category.name)
                                Spacer()
                                if viewModel.selectedCategory?.id == category.id {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppTheme.accentBlue)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }

                if viewModel.filterPeriod == .custom {
                    Section("Rango de Fechas") {
                        DatePicker("Desde", selection: $viewModel.customStartDate, displayedComponents: .date)
                        DatePicker("Hasta", selection: $viewModel.customEndDate, displayedComponents: .date)
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Promedios del periodo")
                            .font(.headline)
                        HStack {
                            Text("Gasto diario:")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(CurrencyFormatter.format(viewModel.averageDaily(for: .gasto, in: transactions)))
                        }
                        .font(.subheadline)
                        HStack {
                            Text("Gasto semanal:")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(CurrencyFormatter.format(viewModel.averageWeekly(for: .gasto, in: transactions)))
                        }
                        .font(.subheadline)
                        HStack {
                            Text("Ingreso mensual:")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(CurrencyFormatter.format(viewModel.averageMonthly(for: .ingreso, in: transactions)))
                        }
                        .font(.subheadline)
                    }
                }
            }
            .navigationTitle("Filtros")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") {
                        showingFilters = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
