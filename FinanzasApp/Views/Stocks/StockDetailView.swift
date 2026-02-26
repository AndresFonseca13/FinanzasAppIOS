import SwiftUI
import SwiftData

// MARK: - Detail View

struct StockDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("theme.mode")   private var themeMode = "system"

    @Bindable var position: StockPosition

    @State private var showingDeleteAlert = false
    @State private var showingEdit        = false

    private var isGain: Bool   { position.profitLoss >= 0 }
    private var plColor: Color { isGain ? AppTheme.successGreen : AppTheme.dangerRed }
    private var plSign: String { isGain ? "+" : "" }

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case "dark":  return .dark
        case "light": return .light
        default:      return nil
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                heroCard
                metricsStrip
                priceComparisonCard
                dateNoteCard
                deleteButton
                Spacer(minLength: 32)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Editar") { showingEdit = true }
                    .fontWeight(.semibold)
            }
        }
        .sheet(isPresented: $showingEdit) {
            EditStockView(position: position)
        }
        .alert("Eliminar Posición", isPresented: $showingDeleteAlert) {
            Button("Cancelar", role: .cancel) {}
            Button("Eliminar", role: .destructive) {
                modelContext.delete(position)
                try? modelContext.save()
                dismiss()
            }
        } message: {
            Text("Se eliminará esta posición permanentemente.")
        }
        .preferredColorScheme(preferredScheme)
    }

    // MARK: - Hero card

    private var heroCard: some View {
        VStack(spacing: 22) {
            // Logo with glow ring
            ZStack {
                Circle()
                    .fill(plColor.opacity(0.10))
                    .frame(width: 106, height: 106)
                Circle()
                    .strokeBorder(plColor.opacity(0.18), lineWidth: 1)
                    .frame(width: 106, height: 106)
                logoView
                    .frame(width: 80, height: 80)
            }

            // Identity
            VStack(spacing: 5) {
                Text(position.symbol)
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text(position.companyName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }

            Rectangle()
                .fill(.white.opacity(0.08))
                .frame(height: 1)

            // Price + P&L
            HStack(spacing: 0) {
                VStack(spacing: 5) {
                    Text("PRECIO ACTUAL")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.42))
                        .kerning(1.6)
                    Text(CurrencyFormatter.formatUSD(position.currentPrice))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(.white.opacity(0.10))
                    .frame(width: 1, height: 48)

                VStack(spacing: 5) {
                    Text("RENDIMIENTO")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.42))
                        .kerning(1.6)
                    HStack(spacing: 3) {
                        Image(systemName: isGain ? "arrow.up.right" : "arrow.down.right")
                            .font(.caption.bold())
                        Text(String(format: "%@%.1f%%", plSign, position.profitLossPercentage))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(plColor)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .background {
            if colorScheme == .dark {
                Color(hex: "#0D1117")
            } else {
                AppTheme.gradientPrimary
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.12), radius: 12, y: 4)
    }

    // MARK: - Metrics strip

    private var metricsStrip: some View {
        HStack(spacing: 10) {
            metricChip(
                label: "ACCIONES",
                value: String(format: "%.4g", position.shares),
                color: .primary
            )
            metricChip(
                label: "INVERTIDO",
                value: CurrencyFormatter.formatUSD(position.totalInvested),
                color: AppTheme.accentBlue
            )
            metricChip(
                label: "VALOR HOY",
                value: CurrencyFormatter.formatUSD(position.currentValue),
                color: .primary
            )
        }
    }

    private func metricChip(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(0.8)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 15)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Price comparison card

    private var priceComparisonCard: some View {
        VStack(spacing: 0) {
            // Compra vs Actual
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("PRECIO COMPRA")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .kerning(1.2)
                    Text(CurrencyFormatter.formatUSD(position.purchasePrice))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(Color(.separator))
                    .frame(width: 1, height: 54)

                VStack(alignment: .leading, spacing: 7) {
                    Text("PRECIO ACTUAL")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .kerning(1.2)
                    Text(CurrencyFormatter.formatUSD(position.currentPrice))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(plColor)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Rectangle()
                .fill(Color(.separator))
                .frame(height: 1)
                .padding(.horizontal, 20)

            // Ganancia + progress bar
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("GANANCIA / PÉRDIDA")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .kerning(1.0)
                    Text("\(plSign)\(CurrencyFormatter.formatUSD(position.profitLoss))")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(plColor)
                }

                Spacer()

                // Visual progress bar
                VStack(alignment: .trailing, spacing: 6) {
                    Text(String(format: "%@%.1f%%", plSign, position.profitLossPercentage))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(plColor)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(.secondarySystemBackground))
                                .frame(height: 6)
                            let pct = min(max(
                                (position.currentPrice - position.purchasePrice) / max(position.purchasePrice, 0.01),
                                -1.0), 1.0)
                            let barW = abs(CGFloat(pct)) * geo.size.width
                            let offset = pct < 0 ? geo.size.width - barW : geo.size.width / 2
                            RoundedRectangle(cornerRadius: 4)
                                .fill(plColor)
                                .frame(width: max(barW, 4), height: 6)
                                .offset(x: pct < 0 ? geo.size.width / 2 - barW : geo.size.width / 2)
                        }
                    }
                    .frame(width: 90, height: 6)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Date + Note card

    private var dateNoteCard: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "calendar")
                    .foregroundStyle(AppTheme.accentBlue)
                    .frame(width: 22)
                Text("Fecha de compra")
                    .font(.subheadline)
                Spacer()
                Text(DateHelper.shortDateFormatter.string(from: position.purchaseDate))
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            if !position.note.isEmpty {
                Rectangle()
                    .fill(Color(.separator))
                    .frame(height: 1)
                    .padding(.leading, 62)

                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "note.text")
                        .foregroundStyle(.secondary)
                        .frame(width: 22)
                        .padding(.top, 2)
                    Text(position.note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Delete button

    private var deleteButton: some View {
        Button(role: .destructive) {
            showingDeleteAlert = true
        } label: {
            Label("Eliminar posición", systemImage: "trash")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(AppTheme.dangerRed)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(AppTheme.dangerRed.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - Logo helpers

    @ViewBuilder
    private var logoView: some View {
        if let url = URL(string: "https://financialmodelingprep.com/image-stock/\(position.symbol).png") {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                case .failure:
                    clearbitOrBadge
                default:
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.white.opacity(0.08))
                }
            }
        } else {
            clearbitOrBadge
        }
    }

    @ViewBuilder
    private var clearbitOrBadge: some View {
        if !position.logoDomain.isEmpty,
           let url = URL(string: "https://logo.clearbit.com/\(position.logoDomain)") {
            AsyncImage(url: url) { phase in
                if case .success(let img) = phase {
                    img.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                } else {
                    symbolBadge
                }
            }
        } else {
            symbolBadge
        }
    }

    private var symbolBadge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(AppTheme.accentBlue.opacity(0.22))
            Text(String(position.symbol.prefix(4)))
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Edit Sheet

struct EditStockView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("theme.mode")   private var themeMode = "system"

    @Bindable var position: StockPosition

    @State private var shares        = ""
    @State private var purchasePrice = ""
    @State private var purchaseDate  = Date.now
    @State private var note          = ""

    private var sharesVal: Double        { Double(shares.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    private var purchasePriceVal: Double { Double(purchasePrice.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    private var isValid: Bool            { sharesVal > 0 && purchasePriceVal > 0 }

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case "dark":  return .dark
        case "light": return .light
        default:      return nil
        }
    }

    init(position: StockPosition) {
        self.position   = position
        _shares         = State(initialValue: String(format: "%.4g", position.shares))
        _purchasePrice  = State(initialValue: String(format: "%.2f", position.purchasePrice))
        _purchaseDate   = State(initialValue: position.purchaseDate)
        _note           = State(initialValue: position.note)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    identityCard
                    positionCard
                    detailsCard
                    Spacer(minLength: 88)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Editar Posición")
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
    }

    // MARK: - Identity card (read-only)

    private var identityCard: some View {
        HStack(spacing: 14) {
            editLogoView
                .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(position.companyName)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                Text(position.symbol)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text("PRECIO ACTUAL")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .kerning(0.8)
                Text(CurrencyFormatter.formatUSD(position.currentPrice))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.accentBlue)
            }
        }
        .padding(20)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Position card

    private var positionCard: some View {
        HStack(spacing: 0) {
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
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Details card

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

    // MARK: - Save button

    private var saveButton: some View {
        Button(action: save) {
            Text("Guardar Cambios")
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

    // MARK: - Logo helpers

    @ViewBuilder
    private var editLogoView: some View {
        if let url = URL(string: "https://financialmodelingprep.com/image-stock/\(position.symbol).png") {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                case .failure:
                    editClearbitOrBadge
                default:
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(.secondarySystemBackground))
                }
            }
        } else {
            editClearbitOrBadge
        }
    }

    @ViewBuilder
    private var editClearbitOrBadge: some View {
        if !position.logoDomain.isEmpty,
           let url = URL(string: "https://logo.clearbit.com/\(position.logoDomain)") {
            AsyncImage(url: url) { phase in
                if case .success(let img) = phase {
                    img.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                } else {
                    editSymbolBadge
                }
            }
        } else {
            editSymbolBadge
        }
    }

    private var editSymbolBadge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(AppTheme.accentBlue.opacity(0.15))
            Text(String(position.symbol.prefix(4)))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(AppTheme.accentBlue)
        }
    }

    // MARK: - Save

    private func save() {
        if sharesVal > 0        { position.shares = sharesVal }
        if purchasePriceVal > 0 { position.purchasePrice = purchasePriceVal }
        position.purchaseDate = purchaseDate
        position.note         = note
        try? modelContext.save()
        dismiss()
    }
}
