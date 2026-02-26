import SwiftUI
import SwiftData

struct AddStockView: View {
    @Environment(\.modelContext)      private var modelContext
    @Environment(\.dismiss)           private var dismiss
    @Environment(\.stockPriceService) private var priceService
    @Environment(\.colorScheme)       private var colorScheme
    @AppStorage("theme.mode")         private var themeMode = "system"

    // User input
    @State private var symbol        = ""
    @State private var shares        = ""
    @State private var purchasePrice = ""
    @State private var purchaseDate  = Date.now
    @State private var note          = ""

    // Auto-fetched from API
    @State private var companyName   = ""
    @State private var currentPrice: Double? = nil
    @State private var logoDomain    = ""

    // Lookup state
    @State private var isSearching   = false
    @State private var stockFound    = false
    @State private var lookupError: String? = nil
    @State private var symbolTask: Task<Void, Never>? = nil

    // Confirmation overlay
    @State private var showConfirmation  = false
    @State private var logoScale         = 0.0
    @State private var logoOpacity       = 0.0
    @State private var ringScale         = 0.8
    @State private var ringOpacity       = 0.0
    @State private var textOpacity       = 0.0
    @State private var metricsOpacity    = 0.0
    // Captured values for overlay display
    @State private var confirmedSymbol   = ""
    @State private var confirmedName     = ""
    @State private var confirmedShares   = 0.0
    @State private var confirmedInvested = 0.0
    @State private var confirmedPL       = 0.0
    @State private var confirmedPLPct    = 0.0
    @State private var confirmedDomain   = ""

    // MARK: - Computed

    private var sharesVal: Double        { Double(shares) ?? 0 }
    private var purchasePriceVal: Double { Double(purchasePrice.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    private var invested: Double         { sharesVal * purchasePriceVal }
    private var currentValue: Double     { sharesVal * (currentPrice ?? 0) }
    private var profitLoss: Double       { currentValue - invested }
    private var profitLossPct: Double    { invested > 0 ? (profitLoss / invested) * 100 : 0 }

    private var isValid: Bool {
        stockFound && currentPrice != nil && sharesVal > 0 && purchasePriceVal > 0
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
                        symbolSection
                        if stockFound {
                            companyCard
                                .transition(.asymmetric(
                                    insertion: .push(from: .top).combined(with: .opacity),
                                    removal: .opacity
                                ))
                            positionCard
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                            detailsCard
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                        if isValid {
                            summaryCard
                                .transition(.opacity)
                        }
                        Spacer(minLength: 88)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .animation(.spring(response: 0.4, dampingFraction: 0.82), value: stockFound)
                    .animation(.easeInOut(duration: 0.25), value: isValid)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Nueva Posición")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancelar") { dismiss() }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    if isValid { saveButton }
                }
            }
            .preferredColorScheme(preferredScheme)

            // Confirmation overlay on top
            if showConfirmation {
                confirmationOverlay
            }
        }
    }

    // MARK: - Symbol section

    private var symbolSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Label
            Text("SÍMBOLO")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(1.5)
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 10)

            // Input row
            HStack(spacing: 12) {
                TextField("AAPL, MSFT, GOOGL…", text: $symbol)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .onChange(of: symbol) { _, new in
                        scheduleLookup(for: new.uppercased())
                    }

                // Status indicator
                ZStack {
                    if isSearching {
                        ProgressView().controlSize(.small).tint(AppTheme.accentBlue)
                    } else if stockFound {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(AppTheme.successGreen)
                            .font(.title3)
                            .transition(.scale.combined(with: .opacity))
                    } else if lookupError != nil {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(AppTheme.dangerRed)
                            .font(.title3)
                    }
                }
                .frame(width: 28)
                .animation(.spring(response: 0.3), value: stockFound)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)

            // Divider + error
            Rectangle()
                .fill(lookupError != nil ? AppTheme.dangerRed : Color(.separator))
                .frame(height: 1)
                .padding(.horizontal, 20)
                .animation(.easeInOut(duration: 0.2), value: lookupError != nil)

            if let error = lookupError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(AppTheme.dangerRed)
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 16)
                    .transition(.opacity)
            } else {
                Spacer().frame(height: 16)
            }
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Company card

    private var companyCard: some View {
        HStack(spacing: 14) {
            // Logo
            logoView
                .frame(width: 52, height: 52)

            // Name + symbol
            VStack(alignment: .leading, spacing: 3) {
                Text(companyName)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                Text(symbol.uppercased())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Live price
            if let price = currentPrice {
                VStack(alignment: .trailing, spacing: 3) {
                    Text("PRECIO ACTUAL")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .kerning(0.8)
                    Text(CurrencyFormatter.formatUSD(price))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.accentBlue)
                }
            }
        }
        .padding(20)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    @ViewBuilder
    private var logoView: some View {
        if let fmpURL = URL(string: "https://financialmodelingprep.com/image-stock/\(symbol.uppercased()).png") {
            AsyncImage(url: fmpURL) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                case .failure:
                    clearbitOrBadge
                default:
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(.secondarySystemBackground))
                }
            }
        } else {
            clearbitOrBadge
        }
    }

    @ViewBuilder
    private var clearbitOrBadge: some View {
        if !logoDomain.isEmpty, let url = URL(string: "https://logo.clearbit.com/\(logoDomain)") {
            AsyncImage(url: url) { phase in
                if case .success(let img) = phase {
                    img.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                } else {
                    symbolBadgeView
                }
            }
        } else {
            symbolBadgeView
        }
    }

    private var symbolBadgeView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(AppTheme.accentBlue.opacity(0.15))
            Text(String(symbol.prefix(4)))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(AppTheme.accentBlue)
        }
    }

    // MARK: - Position card

    private var positionCard: some View {
        VStack(spacing: 0) {
            // Shares + Purchase price (2 columns)
            HStack(spacing: 0) {
                // Acciones
                VStack(alignment: .leading, spacing: 8) {
                    Text("ACCIONES")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .kerning(1.2)
                    TextField("0", text: $shares)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(Color(.separator))
                    .frame(width: 1, height: 64)

                // Precio compra
                VStack(alignment: .leading, spacing: 8) {
                    Text("PRECIO COMPRA")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .kerning(1.2)
                    HStack(spacing: 4) {
                        Text("$")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextField("0.00", text: $purchasePrice)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Details card (date + note)

    private var detailsCard: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "calendar")
                    .foregroundStyle(AppTheme.accentBlue)
                    .frame(width: 22)
                Text("Fecha de compra")
                    .font(.subheadline)
                Spacer()
                DatePicker("", selection: $purchaseDate, displayedComponents: .date)
                    .labelsHidden()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Rectangle()
                .fill(Color(.separator))
                .frame(height: 1)
                .padding(.leading, 62)

            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "note.text")
                    .foregroundStyle(.secondary)
                    .frame(width: 22)
                    .padding(.top, 2)
                TextField("Nota adicional (opcional)", text: $note, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(1...3)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Summary card

    private var summaryCard: some View {
        HStack(spacing: 0) {
            summaryMetric(
                label: "INVERTIDO",
                value: CurrencyFormatter.formatUSD(invested),
                color: .primary
            )
            Divider().frame(height: 44)
            summaryMetric(
                label: "VALOR ACTUAL",
                value: CurrencyFormatter.formatUSD(currentValue),
                color: AppTheme.accentBlue
            )
            Divider().frame(height: 44)
            let sign = profitLoss >= 0 ? "+" : ""
            summaryMetric(
                label: "GANANCIA",
                value: "\(sign)\(String(format: "%.1f%%", profitLossPct))",
                color: profitLoss >= 0 ? AppTheme.successGreen : AppTheme.dangerRed
            )
        }
        .padding(.vertical, 18)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    private func summaryMetric(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 5) {
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(1.0)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Save button

    private var saveButton: some View {
        Button(action: saveStock) {
            Text("Guardar Posición")
                .font(.headline)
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
            // Solid dark backdrop — fully opaque for maximum contrast
            Color(hex: "#080C14")
                .ignoresSafeArea()
                .transition(.opacity)

            VStack(spacing: 28) {

                // Logo with pulsing ring
                ZStack {
                    // Expanding ring
                    Circle()
                        .strokeBorder(.white.opacity(0.18), lineWidth: 1.5)
                        .frame(width: 136, height: 136)
                        .scaleEffect(ringScale)
                        .opacity(ringOpacity)

                    // Outer glow ring
                    Circle()
                        .strokeBorder(AppTheme.accentBlue.opacity(0.25), lineWidth: 0.8)
                        .frame(width: 120, height: 120)
                        .scaleEffect(ringScale * 0.92)
                        .opacity(ringOpacity * 0.6)

                    // Logo
                    confirmationLogoView
                        .frame(width: 96, height: 96)
                        .scaleEffect(logoScale)
                        .opacity(logoOpacity)
                }

                // Text block
                VStack(spacing: 6) {
                    Text("POSICIÓN REGISTRADA")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                        .kerning(2.8)

                    Text(confirmedSymbol)
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .foregroundStyle(.white)

                    Text(confirmedName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                        .padding(.horizontal, 32)
                }
                .opacity(textOpacity)

                // Metrics row
                HStack(spacing: 10) {
                    confirmationChip(
                        label: "ACCIONES",
                        value: String(format: "%.4g", confirmedShares),
                        color: .white
                    )
                    confirmationChip(
                        label: "INVERTIDO",
                        value: CurrencyFormatter.formatUSD(confirmedInvested),
                        color: AppTheme.accentBlue
                    )
                    let sign = confirmedPL >= 0 ? "+" : ""
                    confirmationChip(
                        label: "GANANCIA",
                        value: "\(sign)\(String(format: "%.1f%%", confirmedPLPct))",
                        color: confirmedPL >= 0 ? AppTheme.successGreen : AppTheme.dangerRed
                    )
                }
                .padding(.horizontal, 28)
                .opacity(metricsOpacity)
            }
        }
    }

    private func confirmationChip(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 5) {
            Text(label)
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.white.opacity(0.4))
                .kerning(1.2)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(.white.opacity(0.08), lineWidth: 0.5)
        )
    }

    // MARK: - Confirmation logo helpers

    @ViewBuilder
    private var confirmationLogoView: some View {
        if let fmpURL = URL(string: "https://financialmodelingprep.com/image-stock/\(confirmedSymbol).png") {
            AsyncImage(url: fmpURL) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                case .failure:
                    confirmationClearbitOrBadge
                default:
                    RoundedRectangle(cornerRadius: 22)
                        .fill(Color.white.opacity(0.08))
                }
            }
        } else {
            confirmationClearbitOrBadge
        }
    }

    @ViewBuilder
    private var confirmationClearbitOrBadge: some View {
        if !confirmedDomain.isEmpty,
           let url = URL(string: "https://logo.clearbit.com/\(confirmedDomain)") {
            AsyncImage(url: url) { phase in
                if case .success(let img) = phase {
                    img.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                } else {
                    confirmationSymbolBadge
                }
            }
        } else {
            confirmationSymbolBadge
        }
    }

    private var confirmationSymbolBadge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(AppTheme.accentBlue.opacity(0.25))
            Text(String(confirmedSymbol.prefix(4)))
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(.white)
        }
    }

    // MARK: - Confirmation animation

    private func animateConfirmationIn() {
        // Logo bounces in with dramatic overshoot
        withAnimation(.spring(response: 0.52, dampingFraction: 0.52)) {
            logoScale   = 1.0
            logoOpacity = 1.0
        }
        // Ring expands outward and fades away
        withAnimation(.easeOut(duration: 0.75).delay(0.08)) {
            ringScale   = 1.55
            ringOpacity = 0.7
        }
        withAnimation(.easeIn(duration: 0.45).delay(0.72)) {
            ringOpacity = 0
        }
        // Text slides in
        withAnimation(.spring(response: 0.45, dampingFraction: 0.78).delay(0.18)) {
            textOpacity = 1.0
        }
        // Metrics pop up last
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75).delay(0.34)) {
            metricsOpacity = 1.0
        }
        // Auto-dismiss
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            dismiss()
        }
    }

    // MARK: - Lookup logic

    private func scheduleLookup(for newSymbol: String) {
        symbolTask?.cancel()
        stockFound    = false
        lookupError   = nil
        currentPrice  = nil
        companyName   = ""
        logoDomain    = ""

        let trimmed = newSymbol.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 1 else { return }

        symbolTask = Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            await lookupSymbol(trimmed)
        }
    }

    @MainActor
    private func lookupSymbol(_ sym: String) async {
        isSearching = true
        if let info = await priceService.fetchStockInfo(for: sym) {
            currentPrice = info.price
            companyName  = info.name
            logoDomain   = info.domain
            stockFound   = true
            lookupError  = nil
        } else {
            lookupError = "No se encontró \"\(sym)\". Verifica el símbolo."
        }
        isSearching = false
    }

    // MARK: - Save

    private func saveStock() {
        guard let price = currentPrice,
              let sharesDouble = Double(shares),
              let purchasePriceDouble = Double(purchasePrice.replacingOccurrences(of: ",", with: ".")) else { return }

        let investedAmt = sharesDouble * purchasePriceDouble
        let currentVal  = sharesDouble * price
        let pl          = currentVal - investedAmt
        let plPct       = investedAmt > 0 ? (pl / investedAmt) * 100 : 0

        // Capture values for confirmation overlay before any state resets
        confirmedSymbol   = symbol.uppercased().trimmingCharacters(in: .whitespaces)
        confirmedName     = companyName
        confirmedShares   = sharesDouble
        confirmedInvested = investedAmt
        confirmedPL       = pl
        confirmedPLPct    = plPct
        confirmedDomain   = logoDomain

        let position = StockPosition(
            symbol:        confirmedSymbol,
            companyName:   companyName,
            shares:        sharesDouble,
            purchasePrice: purchasePriceDouble,
            currentPrice:  price,
            purchaseDate:  purchaseDate,
            note:          note
        )
        position.logoDomain = logoDomain
        modelContext.insert(position)
        try? modelContext.save()

        withAnimation(.easeIn(duration: 0.2)) {
            showConfirmation = true
        }
        animateConfirmationIn()
    }
}
