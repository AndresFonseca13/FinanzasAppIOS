import Foundation
import SwiftData
import SwiftUI

@Model
final class SavingGoal {
    var id: UUID
    var name: String
    var icon: String
    var colorHex: String
    var targetAmount: Double
    var deadline: Date?
    var note: String
    var createdDate: Date

    @Relationship(deleteRule: .cascade, inverse: \SavingDeposit.goal)
    var deposits: [SavingDeposit]?

    init(
        name: String,
        icon: String,
        colorHex: String,
        targetAmount: Double,
        deadline: Date? = nil,
        note: String = ""
    ) {
        self.id = UUID()
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.targetAmount = targetAmount
        self.deadline = deadline
        self.note = note
        self.createdDate = .now
    }

    // MARK: - Computed

    var color: Color { Color(hex: colorHex) }

    var currentAmount: Double {
        deposits?.reduce(0) { $0 + $1.amount } ?? 0
    }

    var progress: Double {
        guard targetAmount > 0 else { return 0 }
        return min(currentAmount / targetAmount, 1.0)
    }

    var remainingAmount: Double {
        max(targetAmount - currentAmount, 0)
    }

    var isGoalReached: Bool { currentAmount >= targetAmount }

    var daysRemaining: Int? {
        guard let deadline else { return nil }
        let days = Calendar.current.dateComponents([.day], from: .now, to: deadline).day ?? 0
        return days
    }

    var monthsRemaining: Int? {
        guard let deadline else { return nil }
        let months = Calendar.current.dateComponents([.month], from: .now, to: deadline).month ?? 0
        return months > 0 ? months : nil
    }
}
