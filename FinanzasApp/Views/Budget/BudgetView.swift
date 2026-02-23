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

    // MARK: - Computed data

    private var expenseCategories: [Category] {
        allCategories.filter { $0.type == .gasto || $0.type == .ambos }
    }

    private var currentMonthExpenses: [Transaction] {
        let helper = DateHelper.shared
        let start = helper.startOfMonth()
        let end = helper.monthsAgo(-1, from: start)
        return allTransactions.filter { $0.type == .gasto && $0.date >= start && $0.date < end }
    }

    private func spentAmount(for category: Category) -> Double {
        currentMonthExpenses
            .filter { $0.category?.id == category.id }
            .reduce(0) { $0 + $1.amount }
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

            // Same status: sort by % used descending for budget categories
            if let bA = a.budget, let bB = b.budget, bA > 0, bB > 0 {
                return (spentA / bA) > (spentB / bB)
            }
            return a.name < b.name
        }
    }

    private var totalBudgeted: Double {
        expenseCategories.compactMap { $0.budget }.reduce(0, +)
    }

    private var totalSpentOnBudgeted: Double {
        expenseCategories
            .filter { $0.budget != nil }
            .reduce(0) { $0 + spentAmount(for: $1) }
    }

    private var categoriesWithBudget: Int {
        expenseCategories.filter { $0.budget != nil }.count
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

                categoryList
            }
            .padding(.vertical)
        }
        .navigationTitle("Presupuestos")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $selectedCategory) { category in
            SetBudgetView(category: category, currentSpent: spentAmount(for: category))
        }
    }

    // MARK: - Summary card

    private var summaryCard: some View {
        VStack(spacing: 16) {
            HStack {
                Text(DateHelper.monthYearFormatter.string(from: .now).capitalized)
                    .font(.headline)
                Spacer()
                Text("\(categoriesWithBudget) categoría\(categoriesWithBudget == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 0) {
                summaryColumn(title: "Presupuestado", value: CurrencyFormatter.format(totalBudgeted))
                Divider().frame(height: 40)
                summaryColumn(title: "Gastado", value: CurrencyFormatter.format(totalSpentOnBudgeted))
                Divider().frame(height: 40)
                let remaining = totalBudgeted - totalSpentOnBudgeted
                summaryColumn(
                    title: remaining >= 0 ? "Disponible" : "Excedido",
                    value: CurrencyFormatter.format(abs(remaining)),
                    valueColor: remaining >= 0 ? AppTheme.successGreen : AppTheme.dangerRed
                )
            }

            if totalBudgeted > 0 {
                let ratio = min(totalSpentOnBudgeted / totalBudgeted, 1.0)
                let overBudget = totalSpentOnBudgeted > totalBudgeted
                let progressColor: Color = overBudget ? AppTheme.dangerRed
                    : ratio >= 0.7 ? AppTheme.warningOrange
                    : AppTheme.successGreen

                VStack(spacing: 6) {
                    ProgressView(value: ratio)
                        .tint(progressColor)
                        .scaleEffect(x: 1, y: 1.5)

                    HStack {
                        Text("0%")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(min((totalSpentOnBudgeted / totalBudgeted) * 100, 999)))% del total")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(progressColor)
                        Spacer()
                        Text("100%")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        .padding(.horizontal)
    }

    private func summaryColumn(title: String, value: String, valueColor: Color = .primary) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(valueColor)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Category list

    private var categoryList: some View {
        VStack(spacing: 0) {
            ForEach(sortedCategories) { category in
                let spent = spentAmount(for: category)
                let st = status(spent: spent, budget: category.budget)

                Button { selectedCategory = category } label: {
                    budgetRow(category: category, spent: spent, status: st)
                }
                .buttonStyle(.plain)

                if category.id != sortedCategories.last?.id {
                    Divider().padding(.leading, 72)
                }
            }
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        .padding(.horizontal)
    }

    @ViewBuilder
    private func budgetRow(category: Category, spent: Double, status: BudgetStatus) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: category.icon)
                    .font(.system(size: 18))
                    .frame(width: 44, height: 44)
                    .background(category.color.opacity(0.15))
                    .foregroundStyle(category.color)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(category.name)
                        .font(.subheadline)
                        .fontWeight(.medium)

                    if let budget = category.budget {
                        Text("\(CurrencyFormatter.format(spent)) / \(CurrencyFormatter.format(budget))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Gastado: \(CurrencyFormatter.format(spent))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if let budget = category.budget, budget > 0 {
                    Text("\(Int((spent / budget) * 100))%")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(status.color)
                } else {
                    Image(systemName: "plus.circle")
                        .foregroundStyle(AppTheme.accentBlue)
                }
            }

            if let budget = category.budget, budget > 0 {
                ProgressView(value: min(spent / budget, 1.0))
                    .tint(status.color)
                    .padding(.leading, 56)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
    }

    // MARK: - Empty state hint

    private var emptyStateHint: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.bar.fill")
                .font(.system(size: 44))
                .foregroundStyle(AppTheme.accentBlue.opacity(0.7))
            Text("Sin presupuestos configurados")
                .font(.headline)
            Text("Toca cualquier categoría para asignarle un límite mensual de gasto.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
    }
}
