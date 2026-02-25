import SwiftUI
import SwiftData

struct WalletListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Wallet> { $0.isActive }) private var wallets: [Wallet]
    @State private var viewModel = WalletViewModel()
    @State private var showingAddWallet = false
    @State private var showingTransfer = false
    @Environment(\.colorScheme) private var colorScheme

    private var totalBalance: Double {
        viewModel.totalBalance(wallets)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    totalBalanceCard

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
                        LazyVStack(spacing: 12) {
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
                .padding(.vertical)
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

    // MARK: - Total balance card

    private var totalBalanceCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Balance total")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.55))

            Text(CurrencyFormatter.format(totalBalance))
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            HStack(spacing: 6) {
                Image(systemName: "wallet.pass.fill")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                Text("\(wallets.count) \(wallets.count == 1 ? "billetera" : "billeteras") activa\(wallets.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background {
            if colorScheme == .dark {
                Color(hex: "#131720")
            } else {
                AppTheme.gradientPrimary
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .padding(.horizontal)
    }

    // MARK: - Wallet card

    private func walletCard(_ wallet: Wallet) -> some View {
        let total = totalBalance
        let ratio: Double = total > 0 ? min(max(wallet.balance / total, 0), 1.0) : 0
        let percentage = total > 0 ? Int((wallet.balance / total * 100).rounded()) : 0

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(.white.opacity(0.15))
                        .frame(width: 42, height: 42)
                    Image(systemName: wallet.icon)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(wallet.name)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                    Text("\(percentage)% del total")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                }

                Spacer()

                Text(CurrencyFormatter.format(wallet.balance))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(wallet.balance >= 0 ? .white : AppTheme.dangerRed)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.white.opacity(0.15))
                        .frame(height: 5)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.white.opacity(0.9))
                        .frame(width: geo.size.width * ratio, height: 5)
                }
            }
            .frame(height: 5)
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: colorScheme == .dark
                    ? [wallet.color.opacity(0.55), wallet.color.opacity(0.20)]
                    : [wallet.color.opacity(0.85), wallet.color.opacity(0.55)],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .background(colorScheme == .dark ? Color(hex: "#131720") : Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18))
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
