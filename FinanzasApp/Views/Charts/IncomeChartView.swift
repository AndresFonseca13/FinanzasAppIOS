import SwiftUI
import SwiftData
import Charts

struct IncomeVsExpenseChartView: View {
    let transactions: [Transaction]

    struct MonthlyData: Identifiable {
        let id = UUID()
        let month: String
        let type: String
        let amount: Double
    }

    private var monthlyData: [MonthlyData] {
        let calendar = Calendar.current
        let helper = DateHelper.shared
        var result: [MonthlyData] = []

        for i in (0..<6).reversed() {
            guard let monthDate = calendar.date(byAdding: .month, value: -i, to: .now) else { continue }
            let start = helper.startOfMonth(monthDate)
            guard let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start) else { continue }

            let monthTransactions = transactions.filter { $0.date >= start && $0.date <= end }
            let income = monthTransactions.filter { $0.type == .ingreso }.reduce(0.0) { $0 + $1.amount }
            let expenses = monthTransactions.filter { $0.type == .gasto }.reduce(0.0) { $0 + $1.amount }

            let monthName = DateHelper.shortMonthFormatter.string(from: monthDate).capitalized
            result.append(MonthlyData(month: monthName, type: "Ingresos", amount: income))
            result.append(MonthlyData(month: monthName, type: "Gastos", amount: expenses))
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ingresos vs Gastos")
                .font(.headline)

            if monthlyData.isEmpty {
                Text("Sin datos suficientes")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                Chart(monthlyData) { item in
                    BarMark(
                        x: .value("Mes", item.month),
                        y: .value("Monto", item.amount)
                    )
                    .foregroundStyle(by: .value("Tipo", item.type))
                    .position(by: .value("Tipo", item.type))
                }
                .chartForegroundStyleScale([
                    "Ingresos": AppTheme.successGreen,
                    "Gastos": AppTheme.dangerRed
                ])
                .chartLegend(position: .top)
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisValueLabel {
                            if let v = value.as(Double.self) {
                                Text(abbreviateAmount(v))
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .frame(height: 220)
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private func abbreviateAmount(_ value: Double) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM", value / 1_000_000)
        } else if value >= 1_000 {
            return String(format: "%.0fK", value / 1_000)
        }
        return String(format: "%.0f", value)
    }
}
