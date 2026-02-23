import Foundation
import SwiftData

enum RecurrenceFrequency: String, Codable, CaseIterable, Identifiable {
    case daily   = "Diario"
    case weekly  = "Semanal"
    case monthly = "Mensual"
    case yearly  = "Anual"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .daily:   return "sun.max.fill"
        case .weekly:  return "calendar.badge.clock"
        case .monthly: return "calendar"
        case .yearly:  return "star.fill"
        }
    }
}

@Model
final class RecurringTransaction {
    var id: UUID
    var type: TransactionType
    var amount: Double
    var category: Category?
    var wallet: Wallet?
    var descriptionText: String
    var note: String
    var frequency: RecurrenceFrequency
    var startDate: Date
    var endDate: Date?
    var isActive: Bool
    var lastGeneratedDate: Date?

    init(
        type: TransactionType,
        amount: Double,
        category: Category? = nil,
        wallet: Wallet? = nil,
        descriptionText: String,
        note: String = "",
        frequency: RecurrenceFrequency,
        startDate: Date,
        endDate: Date? = nil
    ) {
        self.id = UUID()
        self.type = type
        self.amount = amount
        self.category = category
        self.wallet = wallet
        self.descriptionText = descriptionText
        self.note = note
        self.frequency = frequency
        self.startDate = startDate
        self.endDate = endDate
        self.isActive = true
        self.lastGeneratedDate = nil
    }

    // MARK: - Date helpers

    func nextDate(after date: Date) -> Date {
        let cal = Calendar.current
        switch frequency {
        case .daily:   return cal.date(byAdding: .day, value: 1, to: date) ?? date
        case .weekly:  return cal.date(byAdding: .weekOfYear, value: 1, to: date) ?? date
        case .monthly: return cal.date(byAdding: .month, value: 1, to: date) ?? date
        case .yearly:  return cal.date(byAdding: .year, value: 1, to: date) ?? date
        }
    }

    /// Primera fecha pendiente de generar
    var firstPendingDate: Date {
        guard let last = lastGeneratedDate else { return startDate }
        return nextDate(after: last)
    }

    /// Próxima fecha visible en la UI
    var nextDueDate: Date { firstPendingDate }
}
