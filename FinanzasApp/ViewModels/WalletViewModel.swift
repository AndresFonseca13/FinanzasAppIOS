import Foundation
import SwiftData
import Observation

@Observable
final class WalletViewModel {

    func totalBalance(_ wallets: [Wallet]) -> Double {
        wallets.filter(\.isActive).reduce(0) { $0 + $1.balance }
    }

    func transactionsForWallet(_ wallet: Wallet, allTransactions: [Transaction]) -> [Transaction] {
        allTransactions
            .filter { $0.wallet?.id == wallet.id }
            .sorted { $0.date > $1.date }
    }

    func transferBetweenWallets(
        from source: Wallet,
        to destination: Wallet,
        amount: Double,
        context: ModelContext
    ) {
        let expense = Transaction(
            type: .gasto,
            amount: amount,
            wallet: source,
            descriptionText: "Transferencia a \(destination.name)",
            date: .now,
            note: "Transferencia entre billeteras"
        )

        let income = Transaction(
            type: .ingreso,
            amount: amount,
            wallet: destination,
            descriptionText: "Transferencia desde \(source.name)",
            date: .now,
            note: "Transferencia entre billeteras"
        )

        context.insert(expense)
        context.insert(income)
        try? context.save()
    }

    func deleteWallet(_ wallet: Wallet, context: ModelContext) {
        wallet.isActive = false
        try? context.save()
    }
}
