import Foundation
import SwiftData

@Model
final class SavingDeposit {
    var id: UUID
    var amount: Double
    var date: Date
    var note: String
    var goal: SavingGoal?

    init(amount: Double, date: Date = .now, note: String = "", goal: SavingGoal? = nil) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.note = note
        self.goal = goal
    }
}
