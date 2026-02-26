import Foundation
import SwiftData

@Model
final class StockPosition {
    var id: UUID
    var symbol: String
    var companyName: String
    var shares: Double
    var purchasePrice: Double
    var currentPrice: Double
    var purchaseDate: Date
    var note: String
    var logoDomain: String = ""

    init(
        symbol: String,
        companyName: String,
        shares: Double,
        purchasePrice: Double,
        currentPrice: Double,
        purchaseDate: Date = .now,
        note: String = ""
    ) {
        self.id = UUID()
        self.symbol = symbol
        self.companyName = companyName
        self.shares = shares
        self.purchasePrice = purchasePrice
        self.currentPrice = currentPrice
        self.purchaseDate = purchaseDate
        self.note = note
    }

    var totalInvested: Double {
        shares * purchasePrice
    }

    var currentValue: Double {
        shares * currentPrice
    }

    var profitLoss: Double {
        currentValue - totalInvested
    }

    var profitLossPercentage: Double {
        guard totalInvested > 0 else { return 0 }
        return (profitLoss / totalInvested) * 100
    }
}
