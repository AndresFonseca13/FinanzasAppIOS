import Foundation
import SwiftData
import Observation
import SwiftUI

@Observable
final class StockPriceService {
    var isLoading = false
    var lastUpdated: Date?
    var exchangeRate: Double = 4200
    var error: String?

    private let refreshInterval: TimeInterval = 600

    @MainActor
    func fetchAll(positions: [StockPosition], context: ModelContext) async {
        guard !isLoading else { return }
        isLoading = true
        error = nil

        await fetchExchangeRate()

        let symbols = Set(positions.map(\.symbol))
        for symbol in symbols {
            if let price = await fetchPrice(for: symbol) {
                for position in positions where position.symbol == symbol {
                    position.currentPrice = price
                }
            }
        }

        try? context.save()
        lastUpdated = Date()
        isLoading = false
    }

    func fetchPrice(for symbol: String) async -> Double? {
        let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol
        let urlString = "https://query1.finance.yahoo.com/v8/finance/chart/\(encoded)?range=1d&interval=1d"
        guard let url = URL(string: urlString) else { return nil }

        do {
            var request = URLRequest(url: url)
            request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                return nil
            }

            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let chart = json?["chart"] as? [String: Any]
            let results = (chart?["result"] as? [[String: Any]])?.first
            let meta = results?["meta"] as? [String: Any]
            return meta?["regularMarketPrice"] as? Double
        } catch {
            print("Error fetching price for \(symbol): \(error.localizedDescription)")
            return nil
        }
    }

    private func fetchExchangeRate() async {
        if let rate = await fetchPrice(for: "USDCOP=X") {
            await MainActor.run {
                exchangeRate = rate
            }
        }
    }

    var lastUpdatedText: String {
        guard let lastUpdated else { return "Nunca" }
        let interval = Date().timeIntervalSince(lastUpdated)
        if interval < 60 {
            return "Hace un momento"
        } else if interval < 3600 {
            let mins = Int(interval / 60)
            return "Hace \(mins) min"
        } else {
            let hours = Int(interval / 3600)
            return "Hace \(hours)h"
        }
    }
}

// Environment key for dependency injection
struct StockPriceServiceKey: EnvironmentKey {
    static let defaultValue = StockPriceService()
}

extension EnvironmentValues {
    var stockPriceService: StockPriceService {
        get { self[StockPriceServiceKey.self] }
        set { self[StockPriceServiceKey.self] = newValue }
    }
}
