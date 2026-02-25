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
            if let position = positions.first(where: { $0.symbol == symbol }), position.logoDomain.isEmpty {
                if let domain = await fetchProfile(for: symbol) {
                    for position in positions where position.symbol == symbol {
                        position.logoDomain = domain
                    }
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

    // Combined fetch: price + company name + logo domain in parallel
    func fetchStockInfo(for symbol: String) async -> (price: Double, name: String, domain: String)? {
        async let priceAndName = fetchPriceWithName(for: symbol)
        async let domain       = fetchProfile(for: symbol)
        guard let (price, name) = await priceAndName else { return nil }
        return (price, name, await domain ?? "")
    }

    private func fetchPriceWithName(for symbol: String) async -> (Double, String)? {
        let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol
        let urlString = "https://query1.finance.yahoo.com/v8/finance/chart/\(encoded)?range=1d&interval=1d"
        guard let url = URL(string: urlString) else { return nil }
        do {
            var request = URLRequest(url: url)
            request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            let json    = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let meta    = ((json?["chart"] as? [String: Any])?["result"] as? [[String: Any]])?.first?["meta"] as? [String: Any]
            guard let price = meta?["regularMarketPrice"] as? Double else { return nil }
            let name = (meta?["shortName"] as? String) ?? (meta?["longName"] as? String) ?? symbol
            return (price, name)
        } catch { return nil }
    }

    func fetchProfile(for symbol: String) async -> String? {
        let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol
        let urlStr = "https://query2.finance.yahoo.com/v10/finance/quoteSummary/\(encoded)?modules=assetProfile"
        guard let url = URL(string: urlStr) else { return nil }
        do {
            var req = URLRequest(url: url)
            req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: req)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let result = ((json?["quoteSummary"] as? [String: Any])?["result"] as? [[String: Any]])?.first
            guard let website = (result?["assetProfile"] as? [String: Any])?["website"] as? String,
                  let host = URL(string: website)?.host else { return nil }
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        } catch {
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
