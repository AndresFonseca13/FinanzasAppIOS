import Foundation
import SwiftData
import Observation

@Observable
final class StockViewModel {

    func totalInvested(_ positions: [StockPosition]) -> Double {
        positions.reduce(0) { $0 + $1.totalInvested }
    }

    func totalCurrentValue(_ positions: [StockPosition]) -> Double {
        positions.reduce(0) { $0 + $1.currentValue }
    }

    func totalProfitLoss(_ positions: [StockPosition]) -> Double {
        totalCurrentValue(positions) - totalInvested(positions)
    }

    func totalProfitLossPercentage(_ positions: [StockPosition]) -> Double {
        let invested = totalInvested(positions)
        guard invested > 0 else { return 0 }
        return (totalProfitLoss(positions) / invested) * 100
    }

    func groupedBySymbol(_ positions: [StockPosition]) -> [String: [StockPosition]] {
        Dictionary(grouping: positions) { $0.symbol }
    }

    func averagePosition(for symbol: String, in positions: [StockPosition]) -> (shares: Double, avgPrice: Double, currentPrice: Double) {
        let symbolPositions = positions.filter { $0.symbol == symbol }
        let totalShares = symbolPositions.reduce(0.0) { $0 + $1.shares }
        let totalCost = symbolPositions.reduce(0.0) { $0 + $1.totalInvested }
        let avgPrice = totalShares > 0 ? totalCost / totalShares : 0
        let currentPrice = symbolPositions.last?.currentPrice ?? 0
        return (totalShares, avgPrice, currentPrice)
    }

    func deletePosition(_ position: StockPosition, context: ModelContext) {
        context.delete(position)
        try? context.save()
    }
}
