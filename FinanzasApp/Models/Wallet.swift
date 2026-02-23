import Foundation
import SwiftData
import SwiftUI

@Model
final class Wallet {
    var id: UUID
    var name: String
    var icon: String
    var colorHex: String
    var isActive: Bool

    @Relationship(deleteRule: .nullify, inverse: \Transaction.wallet)
    var transactions: [Transaction]?

    init(name: String, icon: String, colorHex: String, isActive: Bool = true) {
        self.id = UUID()
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.isActive = isActive
    }

    var color: Color {
        Color(hex: colorHex)
    }

    var balance: Double {
        guard let transactions else { return 0 }
        return transactions.reduce(0) { result, transaction in
            switch transaction.type {
            case .ingreso:
                return result + transaction.amount
            case .gasto:
                return result - transaction.amount
            }
        }
    }
}
