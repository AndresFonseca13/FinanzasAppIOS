import SwiftUI

struct AmountText: View {
    let amount: Double
    let type: TransactionType?
    var font: Font = .body
    var showSign: Bool = true

    init(amount: Double, type: TransactionType? = nil, font: Font = .body, showSign: Bool = true) {
        self.amount = amount
        self.type = type
        self.font = font
        self.showSign = showSign
    }

    var body: some View {
        Text(formattedAmount)
            .font(font)
            .fontWeight(.semibold)
            .foregroundStyle(amountColor)
    }

    private var formattedAmount: String {
        if showSign, let type {
            switch type {
            case .ingreso:
                return "+\(CurrencyFormatter.format(amount))"
            case .gasto:
                return "-\(CurrencyFormatter.format(amount))"
            }
        }
        return CurrencyFormatter.format(amount)
    }

    private var amountColor: Color {
        guard let type else {
            return amount >= 0 ? AppTheme.successGreen : AppTheme.dangerRed
        }
        return type == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed
    }
}
