import SwiftUI
import SwiftData

struct TransactionListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme)  private var colorScheme

    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query private var categories: [Category]

    @State private var viewModel             = TransactionViewModel()
    @State private var showingAddTransaction = false
    @State private var showingFilters        = false

    // MARK: - Formatters

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CO")
        f.dateFormat = "h:mm a"
        return f
    }()

    private func dayLabel(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date)     { return "Hoy" }
        if cal.isDateInYesterday(date) { return "Ayer" }
        let df = DateFormatter()
        df.locale = Locale(identifier: "es_CO")
        if cal.isDate(date, equalTo: .now, toGranularity: .weekOfYear) {
            df.dateFormat = "EEEE, d MMM"
        } else if cal.component(.year, from: date) == cal.component(.year, from: .now) {
            df.dateFormat = "d 'de' MMMM"
        } else {
            df.dateFormat = "d MMM yyyy"
        }
        return df.string(from: date).capitalized
    }

    // MARK: - Grouping

    private var grouped: [(date: Date, items: [Transaction])] {
        let filtered = viewModel.filteredTransactions(transactions)
        let cal = Calendar.current
        var dict: [Date: [Transaction]] = [:]
        for t in filtered {
            let day = cal.startOfDay(for: t.date)
            dict[day, default: []].append(t)
        }
        return dict.keys
            .sorted(by: >)
            .map { d in (date: d, items: dict[d]!.sorted { $0.date > $1.date }) }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                periodFilterBar

                ScrollView {
                    LazyVStack(spacing: 20) {
                        summaryCard
                            .padding(.top, 8)

                        if viewModel.selectedType != nil || viewModel.selectedCategory != nil {
                            activeFilterChips
                        }

                        let grp = grouped
                        if grp.isEmpty {
                            EmptyStateView(
                                icon: "tray",
                                title: "Sin movimientos",
                                message: "No hay transacciones para el periodo seleccionado.",
                                actionTitle: "Agregar movimiento",
                                action: { showingAddTransaction = true }
                            )
                            .frame(height: 280)
                        } else {
                            ForEach(grp, id: \.date) { group in
                                dateGroup(group)
                            }
                        }

                        Spacer(minLength: 80)
                    }
                    .padding(.horizontal, 20)
                }
                .background(Color(.systemGroupedBackground))
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Movimientos")
            .searchable(text: $viewModel.searchText, prompt: "Buscar movimiento…")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingFilters = true } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                            if viewModel.selectedType != nil || viewModel.selectedCategory != nil {
                                Circle()
                                    .fill(AppTheme.dangerRed)
                                    .frame(width: 7, height: 7)
                                    .offset(x: 2, y: -2)
                            }
                        }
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
            .safeAreaInset(edge: .bottom) {
                addButton
            }
        }
    }

    // MARK: - Period filter bar

    private var periodFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TransactionViewModel.FilterPeriod.allCases) { period in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            viewModel.filterPeriod = period
                        }
                    } label: {
                        Text(period.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                viewModel.filterPeriod == period
                                    ? AppTheme.accentBlue
                                    : Color(.secondarySystemBackground)
                            )
                            .foregroundStyle(viewModel.filterPeriod == period ? .white : .secondary)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .background(Color(.systemBackground))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(.separator).opacity(0.5))
                .frame(height: 0.5)
        }
    }

    // MARK: - Summary card

    private var summaryCard: some View {
        let income  = viewModel.totalForType(.ingreso, in: transactions)
        let expense = viewModel.totalForType(.gasto,   in: transactions)
        let net     = income - expense

        return HStack(spacing: 0) {
            summaryMetric("INGRESOS", value: income,  color: AppTheme.successGreen)
            Rectangle().fill(Color(.separator)).frame(width: 1, height: 44)
            summaryMetric("BALANCE",  value: net,     color: net >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
            Rectangle().fill(Color(.separator)).frame(width: 1, height: 44)
            summaryMetric("GASTOS",   value: expense, color: AppTheme.dangerRed)
        }
        .padding(.vertical, 18)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    private func summaryMetric(_ label: String, value: Double, color: Color) -> some View {
        VStack(spacing: 5) {
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(1.0)
            Text(CurrencyFormatter.format(value))
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Active filter chips

    @ViewBuilder
    private var activeFilterChips: some View {
        HStack(spacing: 8) {
            if let type = viewModel.selectedType {
                filterChip(
                    label: type.rawValue,
                    color: type == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed
                ) { viewModel.selectedType = nil }
            }
            if let cat = viewModel.selectedCategory {
                filterChip(label: cat.name, color: cat.color) {
                    viewModel.selectedCategory = nil
                }
            }
            Spacer()
        }
    }

    private func filterChip(label: String, color: Color, onRemove: @escaping () -> Void) -> some View {
        Button(action: onRemove) {
            HStack(spacing: 5) {
                Text(label)
                    .font(.caption)
                    .fontWeight(.semibold)
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
            }
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
        }
    }

    // MARK: - Date group

    private func dateGroup(_ group: (date: Date, items: [Transaction])) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Day header
            HStack(alignment: .firstTextBaseline) {
                Text(dayLabel(group.date))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                let net = group.items.reduce(0.0) { s, t in
                    t.type == .ingreso ? s + t.amount : s - t.amount
                }
                let sign = net >= 0 ? "+" : ""
                Text("\(sign)\(CurrencyFormatter.format(net))")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(net >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
            }
            .padding(.horizontal, 4)

            // Cards block
            VStack(spacing: 0) {
                ForEach(Array(group.items.enumerated()), id: \.element.id) { idx, t in
                    NavigationLink(destination: TransactionDetailView(transaction: t)) {
                        transactionRow(t)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            viewModel.deleteTransaction(t, context: modelContext)
                        } label: {
                            Label("Eliminar", systemImage: "trash")
                        }
                    }

                    if idx < group.items.count - 1 {
                        Rectangle()
                            .fill(Color(.separator).opacity(0.5))
                            .frame(height: 0.5)
                            .padding(.leading, 76)
                    }
                }
            }
            .background(AppTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
        }
    }

    private func transactionRow(_ t: Transaction) -> some View {
        HStack(spacing: 14) {
            // Category icon
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill((t.category?.color ?? AppTheme.accentBlue).opacity(0.12))
                    .frame(width: 44, height: 44)
                Image(systemName: t.category?.icon ?? "creditcard.fill")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(t.category?.color ?? AppTheme.accentBlue)
            }

            // Description + meta
            VStack(alignment: .leading, spacing: 3) {
                Text(t.descriptionText)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .foregroundStyle(.primary)
                HStack(spacing: 5) {
                    if let cat = t.category {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(cat.color)
                                .frame(width: 5, height: 5)
                            Text(cat.name)
                        }
                    }
                    if let wallet = t.wallet {
                        Text("· \(wallet.name)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            // Amount + time
            VStack(alignment: .trailing, spacing: 3) {
                let sign = t.type == .ingreso ? "+" : "−"
                Text("\(sign)\(CurrencyFormatter.format(t.amount))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(t.type == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed)
                Text(Self.timeFormatter.string(from: t.date))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    // MARK: - Add button

    private var addButton: some View {
        Button { showingAddTransaction = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                Text("Nuevo movimiento")
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(AppTheme.gradientPrimary)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // MARK: - Filter sheet

    private var filterSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Type
                    VStack(alignment: .leading, spacing: 12) {
                        Text("TIPO")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .kerning(1.5)
                            .padding(.horizontal, 20)
                            .padding(.top, 20)

                        HStack(spacing: 10) {
                            ForEach(TransactionType.allCases) { type in
                                let isSelected = viewModel.selectedType == type
                                let accent: Color = type == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed
                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        viewModel.selectedType = isSelected ? nil : type
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: type == .ingreso ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                                        Text(type.rawValue).fontWeight(.semibold)
                                    }
                                    .font(.subheadline)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .foregroundStyle(isSelected ? .white : accent)
                                    .background(isSelected ? accent : accent.opacity(0.10))
                                    .clipShape(RoundedRectangle(cornerRadius: 13))
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 18)
                    }
                    .background(AppTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.04), radius: 6, y: 2)

                    // Categories
                    if !categories.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("CATEGORÍA")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .kerning(1.5)
                                .padding(.horizontal, 20)
                                .padding(.top, 20)

                            LazyVGrid(
                                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2),
                                spacing: 8
                            ) {
                                ForEach(categories) { cat in
                                    let isSel = viewModel.selectedCategory?.id == cat.id
                                    Button {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                            viewModel.selectedCategory = isSel ? nil : cat
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 9)
                                                    .fill(cat.color.opacity(0.15))
                                                    .frame(width: 32, height: 32)
                                                Image(systemName: cat.icon)
                                                    .font(.system(size: 13, weight: .medium))
                                                    .foregroundStyle(cat.color)
                                            }
                                            Text(cat.name)
                                                .font(.subheadline)
                                                .fontWeight(.medium)
                                                .lineLimit(1)
                                            Spacer()
                                            if isSel {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundStyle(cat.color)
                                                    .font(.caption)
                                            }
                                        }
                                        .padding(10)
                                        .background(isSel ? cat.color.opacity(0.10) : Color(.secondarySystemBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .strokeBorder(isSel ? cat.color.opacity(0.4) : .clear, lineWidth: 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 18)
                        }
                        .background(AppTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.04), radius: 6, y: 2)
                    }

                    // Custom date range
                    if viewModel.filterPeriod == .custom {
                        VStack(spacing: 0) {
                            HStack {
                                Image(systemName: "calendar")
                                    .foregroundStyle(AppTheme.accentBlue).frame(width: 22)
                                Text("Desde").font(.subheadline)
                                Spacer()
                                DatePicker("", selection: $viewModel.customStartDate, displayedComponents: .date)
                                    .labelsHidden()
                            }
                            .padding(.horizontal, 20).padding(.vertical, 14)
                            Rectangle().fill(Color(.separator)).frame(height: 0.5).padding(.leading, 62)
                            HStack {
                                Image(systemName: "calendar.badge.checkmark")
                                    .foregroundStyle(AppTheme.accentBlue).frame(width: 22)
                                Text("Hasta").font(.subheadline)
                                Spacer()
                                DatePicker("", selection: $viewModel.customEndDate, displayedComponents: .date)
                                    .labelsHidden()
                            }
                            .padding(.horizontal, 20).padding(.vertical, 14)
                        }
                        .background(AppTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.04), radius: 6, y: 2)
                    }

                    // Stats
                    VStack(spacing: 0) {
                        statsRow(label: "Gasto diario promedio",
                                 value: viewModel.averageDaily(for: .gasto, in: transactions))
                        Rectangle().fill(Color(.separator)).frame(height: 0.5).padding(.horizontal, 20)
                        statsRow(label: "Gasto semanal promedio",
                                 value: viewModel.averageWeekly(for: .gasto, in: transactions))
                        Rectangle().fill(Color(.separator)).frame(height: 0.5).padding(.horizontal, 20)
                        statsRow(label: "Ingreso del periodo",
                                 value: viewModel.averageMonthly(for: .ingreso, in: transactions))
                    }
                    .background(AppTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.04), radius: 6, y: 2)

                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Filtros")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Limpiar") {
                        viewModel.selectedType     = nil
                        viewModel.selectedCategory = nil
                    }
                    .foregroundStyle(AppTheme.dangerRed)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { showingFilters = false }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func statsRow(label: String, value: Double) -> some View {
        HStack {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(CurrencyFormatter.format(value)).font(.subheadline).fontWeight(.semibold)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }
}
