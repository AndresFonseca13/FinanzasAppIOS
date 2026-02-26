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
    @Environment(\.dismiss)      private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("theme.mode")   private var themeMode = "system"

    let wallets: [Wallet]
    let viewModel: WalletViewModel

    @State private var sourceWallet: Wallet?
    @State private var destWallet:   Wallet?
    @State private var amount = ""

    @State private var selectingSource = false
    @State private var selectingDest   = false

    // Confirmation
    @State private var showConfirmation = false
    @State private var overlayOpacity   = 0.0
    @State private var contentOpacity   = 0.0
    @State private var arrowOffset      = -24.0
    @State private var arrowOpacity     = 0.0
    @State private var confirmedAmount: Double = 0
    @State private var confirmedSource: Wallet?
    @State private var confirmedDest:   Wallet?

    // Amount formatting
    private static let groupFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        f.maximumFractionDigits = 0
        return f
    }()

    private static func fmtInput(_ raw: String) -> String {
        let digits = raw.filter { $0.isNumber }
        guard !digits.isEmpty, let v = Int(digits) else { return digits }
        return groupFormatter.string(from: NSNumber(value: v)) ?? digits
    }

    private var amountDouble: Double {
        Double(amount.filter { $0.isNumber }) ?? 0
    }

    private var isValid: Bool {
        amountDouble > 0 && sourceWallet != nil && destWallet != nil
            && sourceWallet?.id != destWallet?.id
    }

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case "dark":  return .dark
        case "light": return .light
        default:      return nil
        }
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 16) {
                        amountCard
                        flowCard
                        if selectingSource {
                            walletPickerCard(forSource: true)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        if selectingDest {
                            walletPickerCard(forSource: false)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        Spacer(minLength: 88)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .animation(.spring(response: 0.38, dampingFraction: 0.82), value: selectingSource)
                    .animation(.spring(response: 0.38, dampingFraction: 0.82), value: selectingDest)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Transferencia")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancelar") { dismiss() }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    if isValid { transferButton }
                }
            }
            .preferredColorScheme(preferredScheme)

            if showConfirmation {
                confirmationOverlay
            }
        }
    }

    // MARK: - Amount card

    private var amountCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("MONTO")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(1.5)
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 10)

            HStack(spacing: 6) {
                Text("$")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                TextField("0", text: $amount)
                    .keyboardType(.numberPad)
                    .font(.system(size: 46, weight: .black, design: .rounded))
                    .onChange(of: amount) { _, new in
                        let fmt = Self.fmtInput(new)
                        if fmt != new { amount = fmt }
                    }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)

            Rectangle()
                .fill(Color(.separator))
                .frame(height: 1)
                .padding(.horizontal, 20)

            Spacer().frame(height: 8)
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Flow card (DESDE → HACIA)

    private var flowCard: some View {
        HStack(spacing: 0) {
            walletSlot(wallet: sourceWallet, label: "DESDE", isActive: selectingSource) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    selectingSource.toggle()
                    if selectingSource { selectingDest = false }
                }
            }

            VStack(spacing: 0) {
                Image(systemName: "arrow.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isValid ? AppTheme.accentBlue : Color(.tertiaryLabel))
                    .animation(.easeInOut(duration: 0.2), value: isValid)
            }
            .frame(width: 42)

            walletSlot(wallet: destWallet, label: "HACIA", isActive: selectingDest) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    selectingDest.toggle()
                    if selectingDest { selectingSource = false }
                }
            }
        }
        .padding(.vertical, 22)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    @ViewBuilder
    private func walletSlot(wallet: Wallet?, label: String, isActive: Bool, onTap: @escaping () -> Void) -> some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                Text(label)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(isActive ? AppTheme.accentBlue : .secondary)
                    .kerning(1.6)

                if let w = wallet {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(w.color.opacity(0.15))
                            .frame(width: 54, height: 54)
                        Image(systemName: w.icon)
                            .font(.system(size: 21, weight: .medium))
                            .foregroundStyle(w.color)
                    }
                    Text(w.name)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(CurrencyFormatter.format(w.balance))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(
                                isActive ? AppTheme.accentBlue : Color(.separator),
                                style: StrokeStyle(lineWidth: 1.5, dash: [5])
                            )
                            .frame(width: 54, height: 54)
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(isActive ? AppTheme.accentBlue : .secondary)
                    }
                    Text("Seleccionar")
                        .font(.caption)
                        .foregroundStyle(isActive ? AppTheme.accentBlue : .secondary)
                    Spacer().frame(height: 14)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: wallet?.id)
    }

    // MARK: - Inline wallet picker

    private func walletPickerCard(forSource: Bool) -> some View {
        let available = forSource
            ? wallets
            : wallets.filter { $0.id != sourceWallet?.id }

        return VStack(spacing: 0) {
            ForEach(Array(available.enumerated()), id: \.element.id) { idx, w in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        if forSource {
                            sourceWallet   = w
                            selectingSource = false
                            if destWallet?.id == w.id { destWallet = nil }
                        } else {
                            destWallet   = w
                            selectingDest = false
                        }
                    }
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(w.color.opacity(0.18))
                                .frame(width: 40, height: 40)
                            Image(systemName: w.icon)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(w.color)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(w.name)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(.primary)
                            Text(CurrencyFormatter.format(w.balance))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        let isSelected = forSource ? (sourceWallet?.id == w.id) : (destWallet?.id == w.id)
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(AppTheme.accentBlue)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 13)
                }
                .buttonStyle(.plain)

                if idx < available.count - 1 {
                    Rectangle()
                        .fill(Color(.separator))
                        .frame(height: 1)
                        .padding(.leading, 74)
                }
            }
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Transfer button

    private var transferButton: some View {
        Button(action: transfer) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.headline.bold())
                Text("Confirmar Transferencia")
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(AppTheme.gradientPrimary)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // MARK: - Confirmation overlay

    private var confirmationOverlay: some View {
        ZStack {
            Color(hex: "#080C14")
                .ignoresSafeArea()
                .transition(.opacity)

            VStack(spacing: 36) {
                // Wallet flow visual
                HStack(spacing: 0) {
                    if let src = confirmedSource {
                        walletConfirmWidget(src)
                    }

                    ZStack {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(AppTheme.accentBlue)
                            .offset(x: arrowOffset)
                            .opacity(arrowOpacity)
                    }
                    .frame(width: 56)

                    if let dst = confirmedDest {
                        walletConfirmWidget(dst)
                    }
                }
                .opacity(contentOpacity)

                // Amount + label
                VStack(spacing: 8) {
                    Text("TRANSFERENCIA COMPLETADA")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                        .kerning(2.6)
                    Text(CurrencyFormatter.format(confirmedAmount))
                        .font(.system(size: 44, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
                .opacity(contentOpacity)
            }
            .opacity(overlayOpacity)
        }
        .transition(.opacity)
    }

    private func walletConfirmWidget(_ wallet: Wallet) -> some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(wallet.color.opacity(0.22))
                    .frame(width: 76, height: 76)
                Image(systemName: wallet.icon)
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(wallet.color)
            }
            Text(wallet.name)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
            Text(CurrencyFormatter.format(wallet.balance))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Transfer logic

    private func transfer() {
        guard let src = sourceWallet, let dst = destWallet else { return }

        confirmedAmount = amountDouble
        confirmedSource = src
        confirmedDest   = dst

        viewModel.transferBetweenWallets(from: src, to: dst, amount: amountDouble, context: modelContext)

        withAnimation(.easeIn(duration: 0.2)) { showConfirmation = true }
        withAnimation(.easeOut(duration: 0.38).delay(0.12)) {
            overlayOpacity  = 1.0
            contentOpacity  = 1.0
        }
        withAnimation(.spring(response: 0.52, dampingFraction: 0.65).delay(0.28)) {
            arrowOffset = 0
            arrowOpacity = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { dismiss() }
    }
}
