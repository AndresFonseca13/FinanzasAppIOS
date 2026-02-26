import Foundation
import SwiftData
import Observation

@Observable
final class DashboardViewModel {
    private let dateHelper = DateHelper.shared

    func monthlyIncome(_ transactions: [Transaction]) -> Double {
        let start = dateHelper.startOfMonth()
        return transactions
            .filter { $0.type == .ingreso && $0.date >= start }
            .reduce(0) { $0 + $1.amount }
    }

    func monthlyExpenses(_ transactions: [Transaction]) -> Double {
        let start = dateHelper.startOfMonth()
        return transactions
            .filter { $0.type == .gasto && $0.date >= start }
            .reduce(0) { $0 + $1.amount }
    }

    func monthlyBalance(_ transactions: [Transaction]) -> Double {
        monthlyIncome(transactions) - monthlyExpenses(transactions)
    }

    func recentTransactions(_ transactions: [Transaction], count: Int = 5) -> [Transaction] {
        Array(transactions.sorted { $0.date > $1.date }.prefix(count))
    }

    func weeklyData(_ transactions: [Transaction]) -> [(day: String, income: Double, expenses: Double)] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let daySymbols = ["dom", "lun", "mar", "mié", "jue", "vie", "sáb"]
        var result: [(day: String, income: Double, expenses: Double)] = []

        for i in (0..<7).reversed() {
            guard let dayStart = calendar.date(byAdding: .day, value: -i, to: today),
                  let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { continue }
            let dayTx = transactions.filter { $0.date >= dayStart && $0.date < dayEnd }
            let income = dayTx.filter { $0.type == .ingreso }.reduce(0.0) { $0 + $1.amount }
            let expenses = dayTx.filter { $0.type == .gasto }.reduce(0.0) { $0 + $1.amount }
            let weekday = calendar.component(.weekday, from: dayStart)
            result.append((daySymbols[weekday - 1], income, expenses))
        }
        return result
    }

    func monthlyData(_ transactions: [Transaction], months: Int = 6) -> [(month: String, income: Double, expenses: Double)] {
        let calendar = Calendar.current
        var result: [(month: String, income: Double, expenses: Double)] = []

        for i in (0..<months).reversed() {
            guard let monthDate = calendar.date(byAdding: .month, value: -i, to: .now) else { continue }
            let startOfMonth = dateHelper.startOfMonth(monthDate)
            guard let endOfMonth = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth) else { continue }

            let monthTransactions = transactions.filter { $0.date >= startOfMonth && $0.date <= endOfMonth }
            let income = monthTransactions.filter { $0.type == .ingreso }.reduce(0.0) { $0 + $1.amount }
            let expenses = monthTransactions.filter { $0.type == .gasto }.reduce(0.0) { $0 + $1.amount }
            let monthName = DateHelper.shortMonthFormatter.string(from: monthDate).capitalized

            result.append((monthName, income, expenses))
        }

        return result
    }
}
