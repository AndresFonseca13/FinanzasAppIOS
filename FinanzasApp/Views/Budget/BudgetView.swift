import SwiftUI
import SwiftData

private enum BudgetStatus: Comparable {
    case exceeded, warning, ok, noBudget

    var color: Color {
        switch self {
        case .exceeded:  return AppTheme.dangerRed
        case .warning:   return AppTheme.warningOrange
        case .ok:        return AppTheme.successGreen
        case .noBudget:  return .secondary
        }
    }
}

struct BudgetView: View {
    @Query private var allCategories: [Category]
    @Query private var allTransactions: [Transaction]
    @State private var selectedCategory: Category?
    @Environment(\.colorScheme) private var colorScheme

    private var cardBackground: Color { colorScheme == .dark ? Color(hex: "#131720") : AppTheme.cardBackground }
    private var cardText: Color { colorScheme == .dark ? .white : .primary }
    private var cardSubtext: Color { colorScheme == .dark ? .white.opacity(0.7) : .secondary }
    private var cardDimtext: Color { colorScheme == .dark ? .white.opacity(0.45) : Color.secondary.opacity(0.7) }
    private var cardTrack: Color { colorScheme == .dark ? .white.opacity(0.10) : Color(.separator).opacity(0.5) }

    // MARK: - Helpers

    private var expenseCategories: [Category] {
        allCategories.filter { $0.type == .gasto || $0.type == .ambos }
    }

    private func spentAmount(for category: Category) -> Double {
        if category.budgetIsWeekly {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: .now)
            guard let weekAgo = calendar.date(byAdding: .day, value: -6, to: today),
                  let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return 0 }
            return allTransactions
                .filter { $0.type == .gasto && $0.date >= weekAgo && $0.date < tomorrow && $0.category?.id == category.id }
                .reduce(0) { $0 + $1.amount }
        } else {
            let start = DateHelper.shared.startOfMonth()
            guard let end = Calendar.current.date(byAdding: .month, value: 1, to: start) else { return 0 }
            return allTransactions
                .filter { $0.type == .gasto && $0.date >= start && $0.date < end && $0.category?.id == category.id }
                .reduce(0) { $0 + $1.amount }
        }
    }

    private func status(spent: Double, budget: Double?) -> BudgetStatus {
        guard let budget, budget > 0 else { return .noBudget }
        let ratio = spent / budget
        if ratio > 1.0 { return .exceeded }
        if ratio >= 0.7 { return .warning }
        return .ok
    }

    private var sortedCategories: [Category] {
        expenseCategories.sorted { a, b in
            let spentA = spentAmount(for: a)
            let spentB = spentAmount(for: b)
            let statusA = status(spent: spentA, budget: a.budget)
            let statusB = status(spent: spentB, budget: b.budget)
            if statusA != statusB { return statusA < statusB }
            if let bA = a.budget, let bB = b.budget, bA > 0, bB > 0 {
                return (spentA / bA) > (spentB / bB)
            }
            return a.name < b.name
        }
    }

    private var categoriesWithBudget: Int {
        expenseCategories.filter { $0.budget != nil }.count
    }

    private var totalBudgeted: Double {
        expenseCategories.compactMap { $0.budget }.reduce(0, +)
    }

    private var totalSpent: Double {
        expenseCategories.filter { $0.budget != nil }.reduce(0) { $0 + spentAmount(for: $1) }
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if categoriesWithBudget > 0 {
                    summaryCard
                } else {
                    emptyStateHint
                }
                LazyVStack(spacing: 12) {
                    ForEach(sortedCategories) { category in
                        let spent = spentAmount(for: category)
                        let st = status(spent: spent, budget: category.budget)
                        Button { selectedCategory = category } label: {
                            budgetCard(category: category, spent: spent, status: st)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
        .navigationTitle("Presupuestos")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $selectedCategory) { category in
            BudgetDetailView(category: category)
        }
    }

    // MARK: - Summary card

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Resumen general")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.65))

            let remaining = totalBudgeted - totalSpent
            let ratio = totalBudgeted > 0 ? min(totalSpent / totalBudgeted, 1.0) : 0
            let progressColor: Color = remaining < 0 ? AppTheme.dangerRed
                : ratio >= 0.7 ? AppTheme.warningOrange
                : AppTheme.successGreen

            Text(CurrencyFormatter.format(totalSpent))
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text("de \(CurrencyFormatter.format(totalBudgeted)) presupuestado")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))

            VStack(spacing: 8) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(.white.opacity(0.18))
                            .frame(height: 8)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(progressColor)
                            .frame(width: geo.size.width * ratio, height: 8)
                    }
                }
                .frame(height: 8)

                HStack {
                    Text(remaining >= 0 ? "Disponible" : "Excedido")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                    Spacer()
                    Text(CurrencyFormatter.format(abs(remaining)))
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(progressColor)
                }
            }
        }
        .padding(20)
        .background {
            if colorScheme == .dark {
                Color(hex: "#131720")
            } else {
                AppTheme.gradientPrimary
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal)
    }

    // MARK: - Budget card

    private func budgetCard(category: Category, spent: Double, status: BudgetStatus) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(category.color.opacity(0.18))
                        .frame(width: 38, height: 38)
                    Image(systemName: category.icon)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(category.color)
                }
                Text(category.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(cardText)
                Spacer()
                // Period badge
                if category.budget != nil {
                    Text(category.budgetIsWeekly ? "Semanal" : "Mensual")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(cardSubtext)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(cardTrack)
                        )
                }
                if category.budget == nil {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(AppTheme.accentBlue.opacity(0.8))
                        .font(.system(size: 20))
                }
            }

            if let budget = category.budget, budget > 0 {
                // Amounts
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text(CurrencyFormatter.format(spent))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(cardText)
                    Text("/ \(CurrencyFormatter.format(budget))")
                        .font(.caption)
                        .foregroundStyle(cardDimtext)
                }

                // Progress bar
                let ratio = min(spent / budget, 1.0)
                VStack(spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(cardTrack)
                                .frame(height: 6)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(status.color)
                                .frame(width: geo.size.width * ratio, height: 6)
                        }
                    }
                    .frame(height: 6)

                    // Disponible
                    let available = budget - spent
                    HStack {
                        Text(available >= 0 ? "Disponible" : "Excedido")
                            .font(.caption2)
                            .foregroundStyle(cardDimtext)
                        Spacer()
                        Text(CurrencyFormatter.format(abs(available)))
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundStyle(status.color)
                    }
                }
            } else {
                Text("Sin presupuesto · Gastado \(CurrencyFormatter.format(spent))")
                    .font(.caption)
                    .foregroundStyle(cardDimtext)
            }
        }
        .padding(16)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.06), radius: 6, y: 2)
    }

    // MARK: - Empty state

    private var emptyStateHint: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.bar.fill")
                .font(.system(size: 44))
                .foregroundStyle(AppTheme.accentBlue.opacity(0.7))
            Text("Sin presupuestos configurados")
                .font(.headline)
            Text("Toca cualquier categoría para asignarle un límite de gasto.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
    }
}

// MARK: - Budget Detail View

struct BudgetDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("theme.mode") private var themeMode = "system"

    @Bindable var category: Category
    @Query private var allTransactions: [Transaction]
    @State private var showingEditBudget = false

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case "dark":  return .dark
        case "light": return .light
        default:      return nil
        }
    }

    // MARK: - Filtered transactions for the budget period

    private var periodTransactions: [Transaction] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        if category.budgetIsWeekly {
            guard let weekStart = calendar.date(byAdding: .day, value: -6, to: today),
                  let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return [] }
            return allTransactions
                .filter { $0.type == .gasto && $0.category?.id == category.id && $0.date >= weekStart && $0.date < tomorrow }
                .sorted { $0.date > $1.date }
        } else {
            let start = DateHelper.shared.startOfMonth()
            guard let end = calendar.date(byAdding: .month, value: 1, to: start) else { return [] }
            return allTransactions
                .filter { $0.type == .gasto && $0.category?.id == category.id && $0.date >= start && $0.date < end }
                .sorted { $0.date > $1.date }
        }
    }

    private var totalSpent: Double {
        periodTransactions.reduce(0) { $0 + $1.amount }
    }

    private var periodTitle: String {
        category.budgetIsWeekly ? "Esta semana" : DateHelper.monthYearFormatter.string(from: .now).capitalized
    }

    private var dateRangeLabel: String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        if category.budgetIsWeekly {
            guard let weekStart = calendar.date(byAdding: .day, value: -6, to: today) else { return "" }
            return "\(DateHelper.dayMonthFormatter.string(from: weekStart)) – \(DateHelper.dayMonthFormatter.string(from: today))"
        } else {
            let start = DateHelper.shared.startOfMonth()
            let end = DateHelper.shared.endOfMonth()
            return "\(DateHelper.dayMonthFormatter.string(from: start)) – \(DateHelper.dayMonthFormatter.string(from: end))"
        }
    }

    private var budgetStatus: BudgetStatus {
        guard let budget = category.budget, budget > 0 else { return .noBudget }
        let ratio = totalSpent / budget
        if ratio > 1.0 { return .exceeded }
        if ratio >= 0.7 { return .warning }
        return .ok
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    heroSection
                    transactionSection
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(category.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingEditBudget = true
                    } label: {
                        Label("Editar presupuesto", systemImage: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $showingEditBudget) {
                SetBudgetView(category: category, currentSpent: totalSpent)
            }
        }
        .preferredColorScheme(preferredScheme)
    }

    // MARK: - Hero section

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Icon + period badge
            HStack {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.2))
                        .frame(width: 52, height: 52)
                    Image(systemName: category.icon)
                        .font(.title2)
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(category.budgetIsWeekly ? "Semanal" : "Mensual")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.white.opacity(0.2)))
            }

            // Spent amount
            Text(CurrencyFormatter.format(totalSpent))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            if let budget = category.budget, budget > 0 {
                Text("de \(CurrencyFormatter.format(budget)) presupuestado")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))

                // Progress bar
                let ratio = min(totalSpent / budget, 1.0)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(.white.opacity(0.2))
                            .frame(height: 8)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(budgetStatus == .exceeded ? AppTheme.dangerRed
                                  : budgetStatus == .warning ? AppTheme.warningOrange
                                  : .white)
                            .frame(width: geo.size.width * ratio, height: 8)
                    }
                }
                .frame(height: 8)

                // Disponible / Excedido + date range
                HStack {
                    let remaining = budget - totalSpent
                    Text(remaining >= 0
                         ? "Disponible \(CurrencyFormatter.format(remaining))"
                         : "Excedido \(CurrencyFormatter.format(abs(remaining)))")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(remaining >= 0 ? .white.opacity(0.85) : AppTheme.dangerRed)
                    Spacer()
                    Text(dateRangeLabel)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                }
            } else {
                Text("Sin límite de presupuesto")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                Text(dateRangeLabel)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [category.color, category.color.opacity(0.65)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    // MARK: - Transaction section

    private var transactionSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if periodTransactions.isEmpty {
                EmptyStateView(
                    icon: "tray",
                    title: "Sin transacciones",
                    message: "No hay gastos en \(category.name) para \(periodTitle.lowercased())"
                )
                .frame(height: 220)
                .padding()
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(periodTitle)
                            .font(.headline)
                        Spacer()
                        Text("\(periodTransactions.count) transaccion\(periodTransactions.count == 1 ? "" : "es")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal)
                    .padding(.top, 24)
                    .padding(.bottom, 12)

                    LazyVStack(spacing: 0) {
                        ForEach(periodTransactions) { transaction in
                            NavigationLink(destination: TransactionDetailView(transaction: transaction)) {
                                transactionRow(transaction)
                            }
                            .buttonStyle(.plain)

                            if transaction.id != periodTransactions.last?.id {
                                Divider()
                                    .padding(.leading, 60)
                            }
                        }
                    }
                    .background(AppTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
                    .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 5, y: 2)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    private func transactionRow(_ transaction: Transaction) -> some View {
        HStack(spacing: 12) {
            Image(systemName: transaction.category?.icon ?? "questionmark.circle")
                .font(.title3)
                .foregroundStyle(transaction.category?.color ?? .secondary)
                .frame(width: 36, height: 36)
                .background((transaction.category?.color ?? .secondary).opacity(0.1))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.descriptionText)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                if let wallet = transaction.wallet {
                    Text(wallet.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                AmountText(amount: transaction.amount, type: transaction.type, font: .subheadline)
                Text(DateHelper.dayMonthFormatter.string(from: transaction.date))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
    }
}
