import Foundation

struct CurrencyFormatter {
    static let cop: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencySymbol = "$"
        formatter.currencyGroupingSeparator = "."
        formatter.currencyDecimalSeparator = ","
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        formatter.locale = Locale(identifier: "es_CO")
        return formatter
    }()

    static func format(_ value: Double) -> String {
        cop.string(from: NSNumber(value: value)) ?? "$0"
    }

    static func formatWithSign(_ value: Double) -> String {
        let formatted = format(abs(value))
        if value >= 0 {
            return "+\(formatted)"
        } else {
            return "-\(formatted)"
        }
    }

    static let usd: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencySymbol = "US$"
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        formatter.locale = Locale(identifier: "en_US")
        return formatter
    }()

    static func formatUSD(_ value: Double) -> String {
        usd.string(from: NSNumber(value: value)) ?? "US$0.00"
    }
}
