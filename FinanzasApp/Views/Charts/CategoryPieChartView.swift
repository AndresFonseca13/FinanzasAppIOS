import SwiftUI
import SwiftData
import Charts

struct CategoryPieChartView: View {
    let transactions: [Transaction]
    var type: TransactionType = .gasto

    struct CategorySlice: Identifiable {
        let id = UUID()
        let name: String
        let amount: Double
        let percentage: Double
        let color: Color
    }

    private var slices: [CategorySlice] {
        let filtered = transactions.filter { $0.type == type }
        let total = filtered.reduce(0.0) { $0 + $1.amount }
        guard total > 0 else { return [] }

        var categoryAmounts: [String: (Double, Color)] = [:]
        for t in filtered {
            let name = t.category?.name ?? "Sin categoria"
            let color = t.category?.color ?? .gray
            let existing = categoryAmounts[name]?.0 ?? 0
            categoryAmounts[name] = (existing + t.amount, color)
        }

        return categoryAmounts
            .map { CategorySlice(name: $0.key, amount: $0.value.0, percentage: ($0.value.0 / total) * 100, color: $0.value.1) }
            .sorted { $0.amount > $1.amount }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(type == .gasto ? "Gastos por Categoria" : "Ingresos por Categoria")
                .font(.headline)

            if slices.isEmpty {
                Text("Sin datos para mostrar")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                Chart(slices) { slice in
                    SectorMark(
                        angle: .value("Monto", slice.amount),
                        innerRadius: .ratio(0.5),
                        angularInset: 2
                    )
                    .foregroundStyle(slice.color)
                    .cornerRadius(4)
                }
                .frame(height: 200)

                // Legend
                VStack(spacing: 8) {
                    ForEach(slices) { slice in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(slice.color)
                                .frame(width: 10, height: 10)
                            Text(slice.name)
                                .font(.caption)
                            Spacer()
                            Text(CurrencyFormatter.format(slice.amount))
                                .font(.caption)
                                .fontWeight(.medium)
                            Text(String(format: "%.1f%%", slice.percentage))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .frame(width: 45, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}
