import Foundation
import SwiftData
import Observation

@Observable
final class TransactionViewModel {
    var searchText = ""
    var selectedType: TransactionType?
    var selectedCategory: Category?
    var filterPeriod: FilterPeriod = .month
    var customStartDate: Date = DateHelper.shared.startOfMonth()
    var customEndDate: Date = .now

    enum FilterPeriod: String, CaseIterable, Identifiable {
        case day = "Hoy"
        case week = "Semana"
        case month = "Mes"
        case custom = "Personalizado"

        var id: String { rawValue }
    }

    var dateRange: (start: Date, end: Date) {
        let helper = DateHelper.shared
        switch filterPeriod {
        case .day:
            return (helper.startOfDay(), .now)
        case .week:
            return (helper.startOfWeek(), .now)
        case .month:
            return (helper.startOfMonth(), .now)
        case .custom:
            return (customStartDate, customEndDate)
        }
    }

    func filteredTransactions(_ transactions: [Transaction]) -> [Transaction] {
        let range = dateRange
        return transactions.filter { t in
            let inDateRange = t.date >= range.start && t.date <= Calendar.current.date(byAdding: .day, value: 1, to: range.end)!
            let matchesType = selectedType == nil || t.type == selectedType
            let matchesCategory = selectedCategory == nil || t.category?.id == selectedCategory?.id
            let matchesSearch = searchText.isEmpty ||
                t.descriptionText.localizedCaseInsensitiveContains(searchText) ||
                (t.category?.name.localizedCaseInsensitiveContains(searchText) ?? false)
            return inDateRange && matchesType && matchesCategory && matchesSearch
        }
        .sorted { $0.date > $1.date }
    }

    func totalForType(_ type: TransactionType, in transactions: [Transaction]) -> Double {
        filteredTransactions(transactions)
            .filter { $0.type == type }
            .reduce(0) { $0 + $1.amount }
    }

    func categoryBreakdown(for type: TransactionType, in transactions: [Transaction]) -> [(category: Category, amount: Double, percentage: Double)] {
        let filtered = filteredTransactions(transactions).filter { $0.type == type }
        let total = filtered.reduce(0.0) { $0 + $1.amount }
        guard total > 0 else { return [] }

        var categoryAmounts: [UUID: (Category, Double)] = [:]
        for t in filtered {
            guard let cat = t.category else { continue }
            let existing = categoryAmounts[cat.id]?.1 ?? 0
            categoryAmounts[cat.id] = (cat, existing + t.amount)
        }

        return categoryAmounts.values
            .map { (category: $0.0, amount: $0.1, percentage: ($0.1 / total) * 100) }
            .sorted { $0.amount > $1.amount }
    }

    func averageDaily(for type: TransactionType, in transactions: [Transaction]) -> Double {
        let range = dateRange
        let total = totalForType(type, in: transactions)
        let days = DateHelper.shared.daysInRange(from: range.start, to: range.end)
        return total / Double(days)
    }

    func averageWeekly(for type: TransactionType, in transactions: [Transaction]) -> Double {
        let range = dateRange
        let total = totalForType(type, in: transactions)
        let weeks = DateHelper.shared.weeksInRange(from: range.start, to: range.end)
        return total / Double(weeks)
    }

    func averageMonthly(for type: TransactionType, in transactions: [Transaction]) -> Double {
        totalForType(type, in: transactions)
    }

    func deleteTransaction(_ transaction: Transaction, context: ModelContext) {
        context.delete(transaction)
        try? context.save()
    }
}
