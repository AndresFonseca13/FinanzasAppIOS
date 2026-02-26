import SwiftUI
import SwiftData

struct AddWalletView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("theme.mode")   private var themeMode = "system"

    @State private var name           = ""
    @State private var selectedIcon   = "wallet.pass.fill"
    @State private var selectedColor  = "#3F51B5"
    @State private var initialBalance = ""

    // Confirmation
    @State private var showConfirmation = false
    @State private var cardScale        = 0.82
    @State private var cardOpacity      = 0.0
    @State private var iconScale        = 0.4
    @State private var textOpacity      = 0.0

    private let icons  = WalletOptions.icons
    private let colors = WalletOptions.colors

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
        Double(initialBalance.filter { $0.isNumber }) ?? 0
    }

    private var isValid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }
    private var previewColor: Color { Color(hex: selectedColor) }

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
                        previewCard
                        nameCard
                        colorCard
                        iconCard
                        balanceCard
                        Spacer(minLength: 88)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Nueva Billetera")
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

            if showConfirmation {
                confirmationOverlay
            }
        }
    }

    // MARK: - Live preview card

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11)
                        .fill(.white.opacity(0.18))
                        .frame(width: 44, height: 44)
                    Image(systemName: selectedIcon)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(name.isEmpty ? "Nombre de billetera" : name)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(name.isEmpty ? .white.opacity(0.4) : .white)
                    Text("Vista previa")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }

                Spacer()

                Text(amountDouble > 0 ? CurrencyFormatter.format(amountDouble) : "$0")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(.white.opacity(0.15))
                        .frame(height: 4)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(.white.opacity(0.85))
                        .frame(width: amountDouble > 0 ? geo.size.width * 0.62 : geo.size.width * 0.10, height: 4)
                        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: amountDouble > 0)
                }
            }
            .frame(height: 4)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [previewColor.opacity(0.88), previewColor.opacity(0.55)],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: previewColor.opacity(colorScheme == .dark ? 0.28 : 0.38), radius: 14, y: 5)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: selectedIcon)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: selectedColor)
        .animation(.easeInOut(duration: 0.2), value: name)
    }

    // MARK: - Name card

    private var nameCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("NOMBRE")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(1.5)
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 10)

            TextField("Nequi, Bancolombia, Efectivo…", text: $name)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .padding(.horizontal, 20)
                .padding(.bottom, 16)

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

    // MARK: - Color card

    private var colorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("COLOR")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(1.5)
                .padding(.horizontal, 20)
                .padding(.top, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(colors, id: \.self) { hex in
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.68)) {
                                selectedColor = hex
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(
                                        width: selectedColor == hex ? 48 : 38,
                                        height: selectedColor == hex ? 48 : 38
                                    )
                                if selectedColor == hex {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .shadow(color: selectedColor == hex ? Color(hex: hex).opacity(0.5) : .clear, radius: 6, y: 2)
                        }
                        .buttonStyle(.plain)
                        .animation(.spring(response: 0.3, dampingFraction: 0.68), value: selectedColor)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Icon card

    private var iconCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ÍCONO")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(1.5)
                .padding(.horizontal, 20)
                .padding(.top, 20)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6),
                spacing: 10
            ) {
                ForEach(icons, id: \.self) { icon in
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.68)) {
                            selectedIcon = icon
                        }
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(selectedIcon == icon ? previewColor : Color(.secondarySystemBackground))
                                .frame(height: 48)
                            Image(systemName: icon)
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(selectedIcon == icon ? .white : .secondary)
                        }
                        .scaleEffect(selectedIcon == icon ? 1.08 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .animation(.spring(response: 0.28, dampingFraction: 0.68), value: selectedIcon)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Balance card

    private var balanceCard: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "banknote.fill")
                    .foregroundStyle(previewColor)
                    .frame(width: 22)
                Text("Saldo inicial")
                    .font(.subheadline)
                Spacer()
                Text("opcional")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Rectangle()
                .fill(Color(.separator))
                .frame(height: 1)
                .padding(.leading, 62)

            HStack(spacing: 6) {
                Text("$")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                TextField("0", text: $initialBalance)
                    .keyboardType(.numberPad)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .onChange(of: initialBalance) { _, new in
                        let fmt = Self.fmtInput(new)
                        if fmt != new { initialBalance = fmt }
                    }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Text("Se registrará como un ingreso inicial")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Save button

    private var saveButton: some View {
        Button(action: saveWallet) {
            Text("Crear Billetera")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(
                        colors: [previewColor, previewColor.opacity(0.75)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // MARK: - Confirmation overlay

    private var confirmationOverlay: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .transition(.opacity)

            VStack(spacing: 22) {
                // Icon badge with glow
                ZStack {
                    Circle()
                        .fill(previewColor.opacity(0.15))
                        .frame(width: 104, height: 104)
                    RoundedRectangle(cornerRadius: 22)
                        .fill(
                            LinearGradient(
                                colors: [previewColor, previewColor.opacity(0.72)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 70, height: 70)
                        .shadow(color: previewColor.opacity(0.45), radius: 12, y: 4)
                    Image(systemName: selectedIcon)
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(.white)
                }
                .scaleEffect(iconScale)

                VStack(spacing: 5) {
                    Text("¡Billetera creada!")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text(name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if amountDouble > 0 {
                        Text(CurrencyFormatter.format(amountDouble))
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundStyle(previewColor)
                            .padding(.top, 4)
                    }
                }
                .opacity(textOpacity)
            }
            .padding(36)
            .background(AppTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 30))
            .shadow(color: .black.opacity(0.22), radius: 28, y: 10)
            .scaleEffect(cardScale)
            .opacity(cardOpacity)
            .padding(.horizontal, 40)
        }
        .transition(.opacity)
    }

    // MARK: - Save logic

    private func saveWallet() {
        let wallet = Wallet(
            name: name.trimmingCharacters(in: .whitespaces),
            icon: selectedIcon,
            colorHex: selectedColor
        )
        modelContext.insert(wallet)

        if amountDouble > 0 {
            let transaction = Transaction(
                type: .ingreso,
                amount: amountDouble,
                wallet: wallet,
                descriptionText: "Saldo inicial \(name)",
                date: .now,
                note: "Saldo inicial al crear la billetera"
            )
            modelContext.insert(transaction)
        }

        try? modelContext.save()

        withAnimation(.easeIn(duration: 0.18)) { showConfirmation = true }
        withAnimation(.spring(response: 0.44, dampingFraction: 0.70)) {
            cardScale = 1.0
            cardOpacity = 1.0
        }
        withAnimation(.spring(response: 0.40, dampingFraction: 0.55).delay(0.10)) {
            iconScale = 1.0
        }
        withAnimation(.easeOut(duration: 0.32).delay(0.22)) {
            textOpacity = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { dismiss() }
    }
}
