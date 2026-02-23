import SwiftUI
import SwiftData
import Charts

struct ExpenseChartView: View {
    let transactions: [Transaction]

    private var monthlyExpenses: [(month: String, amount: Double)] {
        let calendar = Calendar.current
        let helper = DateHelper.shared
        var result: [(String, Double)] = []

        for i in (0..<6).reversed() {
            guard let monthDate = calendar.date(byAdding: .month, value: -i, to: .now) else { continue }
            let start = helper.startOfMonth(monthDate)
            guard let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start) else { continue }

            let total = transactions
                .filter { $0.type == .gasto && $0.date >= start && $0.date <= end }
                .reduce(0.0) { $0 + $1.amount }

            let monthName = DateHelper.shortMonthFormatter.string(from: monthDate).capitalized
            result.append((monthName, total))
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tendencia de Gastos (6 meses)")
                .font(.headline)

            if monthlyExpenses.isEmpty || monthlyExpenses.allSatisfy({ $0.amount == 0 }) {
                Text("Sin datos suficientes")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                Chart(monthlyExpenses, id: \.month) { item in
                    LineMark(
                        x: .value("Mes", item.month),
                        y: .value("Gastos", item.amount)
                    )
                    .foregroundStyle(AppTheme.dangerRed)
                    .interpolationMethod(.catmullRom)

                    AreaMark(
                        x: .value("Mes", item.month),
                        y: .value("Gastos", item.amount)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [AppTheme.dangerRed.opacity(0.3), AppTheme.dangerRed.opacity(0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Mes", item.month),
                        y: .value("Gastos", item.amount)
                    )
                    .foregroundStyle(AppTheme.dangerRed)
                }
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
                .frame(height: 200)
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
