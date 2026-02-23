import SwiftUI
import SwiftData

struct WalletListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Wallet> { $0.isActive }) private var wallets: [Wallet]
    @State private var viewModel = WalletViewModel()
    @State private var showingAddWallet = false
    @State private var showingTransfer = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Total Balance Card
                    totalBalanceCard

                    // Wallets Grid
                    if wallets.isEmpty {
                        EmptyStateView(
                            icon: "wallet.pass",
                            title: "Sin billeteras",
                            message: "Agrega tu primera billetera para comenzar a llevar el control",
                            actionTitle: "Agregar billetera",
                            action: { showingAddWallet = true }
                        )
                        .frame(height: 250)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(wallets) { wallet in
                                NavigationLink(destination: WalletDetailView(wallet: wallet)) {
                                    walletCard(wallet)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Billeteras")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(destination: SavingGoalsListView()) {
                        Image(systemName: "flag.fill")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showingAddWallet = true
                        } label: {
                            Label("Nueva billetera", systemImage: "plus")
                        }
                        Button {
                            showingTransfer = true
                        } label: {
                            Label("Transferir", systemImage: "arrow.left.arrow.right")
                        }
                        .disabled(wallets.count < 2)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showingAddWallet) {
                AddWalletView()
            }
            .sheet(isPresented: $showingTransfer) {
                TransferView(wallets: wallets, viewModel: viewModel)
            }
        }
    }

    private var totalBalanceCard: some View {
        VStack(spacing: 8) {
            Text("Balance Total")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
            Text(CurrencyFormatter.format(viewModel.totalBalance(wallets)))
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
            Text("\(wallets.count) billeteras")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(AppTheme.gradientPrimary)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal)
    }

    private func walletCard(_ wallet: Wallet) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: wallet.icon)
                    .font(.title3)
                    .foregroundStyle(wallet.color)
                Spacer()
            }

            Text(wallet.name)
                .font(.subheadline)
                .fontWeight(.medium)

            Text(CurrencyFormatter.format(wallet.balance))
                .font(.headline)
                .fontWeight(.bold)
                .foregroundStyle(wallet.balance >= 0 ? .primary : AppTheme.dangerRed)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

// MARK: - Transfer View
struct TransferView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let wallets: [Wallet]
    let viewModel: WalletViewModel

    @State private var sourceWallet: Wallet?
    @State private var destinationWallet: Wallet?
    @State private var amount = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Desde") {
                    Picker("Origen", selection: $sourceWallet) {
                        Text("Seleccionar").tag(nil as Wallet?)
                        ForEach(wallets) { wallet in
                            HStack {
                                Image(systemName: wallet.icon)
                                Text("\(wallet.name) — \(CurrencyFormatter.format(wallet.balance))")
                            }
                            .tag(wallet as Wallet?)
                        }
                    }
                }

                Section("Hacia") {
                    Picker("Destino", selection: $destinationWallet) {
                        Text("Seleccionar").tag(nil as Wallet?)
                        ForEach(wallets.filter { $0.id != sourceWallet?.id }) { wallet in
                            HStack {
                                Image(systemName: wallet.icon)
                                Text(wallet.name)
                            }
                            .tag(wallet as Wallet?)
                        }
                    }
                }

                Section("Monto") {
                    HStack {
                        Text("$")
                            .font(.title2)
                            .fontWeight(.bold)
                        TextField("0", text: $amount)
                            .keyboardType(.numberPad)
                            .font(.title2)
                    }
                }
            }
            .navigationTitle("Transferir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Transferir") {
                        transfer()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
        }
    }

    private var isValid: Bool {
        guard let amountValue = Double(amount), amountValue > 0,
              sourceWallet != nil, destinationWallet != nil,
              sourceWallet?.id != destinationWallet?.id else { return false }
        return true
    }

    private func transfer() {
        guard let amountValue = Double(amount),
              let source = sourceWallet,
              let dest = destinationWallet else { return }
        viewModel.transferBetweenWallets(from: source, to: dest, amount: amountValue, context: modelContext)
        dismiss()
    }
}
