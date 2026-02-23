import SwiftUI
import SwiftData
import Charts

struct TopCategoriesChartView: View {
    let transactions: [Transaction]

    struct CategoryBar: Identifiable {
        let id = UUID()
        let name: String
        let amount: Double
        let color: Color
    }

    private var topCategories: [CategoryBar] {
        let expenses = transactions.filter { $0.type == .gasto }
        var categoryAmounts: [String: (Double, Color)] = [:]

        for t in expenses {
            let name = t.category?.name ?? "Sin categoria"
            let color = t.category?.color ?? .gray
            let existing = categoryAmounts[name]?.0 ?? 0
            categoryAmounts[name] = (existing + t.amount, color)
        }

        return categoryAmounts
            .map { CategoryBar(name: $0.key, amount: $0.value.0, color: $0.value.1) }
            .sorted { $0.amount > $1.amount }
            .prefix(5)
            .map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Top 5 Categorias de Gasto")
                .font(.headline)

            if topCategories.isEmpty {
                Text("Sin datos para mostrar")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                Chart(topCategories) { item in
                    BarMark(
                        x: .value("Monto", item.amount),
                        y: .value("Categoria", item.name)
                    )
                    .foregroundStyle(item.color)
                    .cornerRadius(6)
                    .annotation(position: .trailing) {
                        Text(CurrencyFormatter.format(item.amount))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .chartXAxis(.hidden)
                .frame(height: CGFloat(topCategories.count * 44))
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

// MARK: - Charts Tab View (combines all charts)
struct ChartsTabView: View {
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                CategoryPieChartView(transactions: transactions, type: .gasto)
                IncomeVsExpenseChartView(transactions: transactions)
                ExpenseChartView(transactions: transactions)
                TopCategoriesChartView(transactions: transactions)
                CategoryPieChartView(transactions: transactions, type: .ingreso)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Graficos")
    }
}
