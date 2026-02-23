import SwiftUI
import SwiftData

struct WalletDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Transaction.date, order: .reverse) private var allTransactions: [Transaction]
    @Bindable var wallet: Wallet
    @State private var viewModel = WalletViewModel()
    @State private var showingEditWallet = false

    var walletTransactions: [Transaction] {
        viewModel.transactionsForWallet(wallet, allTransactions: allTransactions)
    }

    var body: some View {
        List {
            // Balance Header
            Section {
                VStack(spacing: 8) {
                    Image(systemName: wallet.icon)
                        .font(.system(size: 40))
                        .foregroundStyle(wallet.color)
                        .frame(width: 72, height: 72)
                        .background(wallet.color.opacity(0.1))
                        .clipShape(Circle())

                    Text(wallet.name)
                        .font(.title2)
                        .fontWeight(.semibold)

                    Text(CurrencyFormatter.format(wallet.balance))
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(wallet.balance >= 0 ? .primary : AppTheme.dangerRed)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .listRowBackground(Color.clear)
            }

            // Quick Stats
            Section("Resumen") {
                let income = walletTransactions.filter { $0.type == .ingreso }.reduce(0.0) { $0 + $1.amount }
                let expenses = walletTransactions.filter { $0.type == .gasto }.reduce(0.0) { $0 + $1.amount }

                HStack {
                    Text("Total ingresos")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(CurrencyFormatter.format(income))
                        .foregroundStyle(AppTheme.successGreen)
                        .fontWeight(.medium)
                }

                HStack {
                    Text("Total gastos")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(CurrencyFormatter.format(expenses))
                        .foregroundStyle(AppTheme.dangerRed)
                        .fontWeight(.medium)
                }

                HStack {
                    Text("Transacciones")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(walletTransactions.count)")
                        .fontWeight(.medium)
                }
            }

            // Transaction History
            Section("Historial") {
                if walletTransactions.isEmpty {
                    Text("Sin transacciones en esta billetera")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding()
                } else {
                    ForEach(walletTransactions) { transaction in
                        NavigationLink(destination: TransactionDetailView(transaction: transaction)) {
                            TransactionRowView(transaction: transaction)
                        }
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingEditWallet = true
                } label: {
                    Image(systemName: "pencil.circle.fill")
                }
            }
        }
        .sheet(isPresented: $showingEditWallet) {
            EditWalletView(wallet: wallet)
        }
    }
}
