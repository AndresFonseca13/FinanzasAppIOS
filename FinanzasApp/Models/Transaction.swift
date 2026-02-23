import Foundation
import SwiftData

@Model
final class Transaction {
    var id: UUID
    var type: TransactionType
    var amount: Double
    var category: Category?
    var wallet: Wallet?
    var descriptionText: String
    var date: Date
    var note: String

    init(
        type: TransactionType,
        amount: Double,
        category: Category? = nil,
        wallet: Wallet? = nil,
        descriptionText: String,
        date: Date = .now,
        note: String = ""
    ) {
        self.id = UUID()
        self.type = type
        self.amount = amount
        self.category = category
        self.wallet = wallet
        self.descriptionText = descriptionText
        self.date = date
        self.note = note
    }
}
