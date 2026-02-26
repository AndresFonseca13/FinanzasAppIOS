import SwiftUI
import SwiftData

struct AITransactionConfirmView: View {
    let extracted: ExtractedTransaction
    @Binding var isPresented: Bool

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss
    @Environment(\.colorScheme)  private var colorScheme
    @AppStorage("theme.mode")    private var themeMode = "system"

    @Query private var categories: [Category]
    @Query(filter: #Predicate<Wallet> { $0.isActive }) private var wallets: [Wallet]

    // Editable state
    @State private var type:             TransactionType
    @State private var amount:           String
    @State private var descriptionText:  String
    @State private var selectedCategory: Category?
    @State private var selectedWallet:   Wallet?
    @State private var date:             Date
    @State private var note:             String

    // Confirmation animation
    @State private var showConfirmation = false
    @State private var cardScale: CGFloat  = 0.82
    @State private var cardOpacity: Double = 0
    @State private var iconScale: CGFloat  = 0.3
    @State private var dotRadius: CGFloat  = 26
    @State private var dotOpacity: Double  = 0

    // MARK: - Thousands formatter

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

    // MARK: - Init

    init(extracted: ExtractedTransaction, isPresented: Binding<Bool>) {
        self.extracted = extracted
        self._isPresented = isPresented

        _type = State(initialValue: extracted.tipo)
        let raw       = Int(extracted.monto)
        let formatted = AITransactionConfirmView.groupFormatter.string(from: NSNumber(value: raw)) ?? String(raw)
        _amount           = State(initialValue: formatted)
        _descriptionText  = State(initialValue: extracted.descripcion)
        _selectedCategory = State(initialValue: extracted.categoria)
        _selectedWallet   = State(initialValue: extracted.billetera)
        _date             = State(initialValue: extracted.fecha)
        _note             = State(initialValue: extracted.nota)
    }

    // MARK: - Helpers

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case "dark":  return .dark
        case "light": return .light
        default:      return nil
        }
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(hex: "#131720") : AppTheme.cardBackground
    }

    private var accentColor: Color {
        type == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed
    }

    private var accentGradient: LinearGradient {
        type == .ingreso ? AppTheme.gradientGreen : AppTheme.gradientRed
    }

    private var amountDouble: Double? {
        let digits = amount.filter { $0.isNumber }
        return Double(digits)
    }

    private var filteredCategories: [Category] {
        categories.filter {
            $0.type == .ambos ||
            (type == .gasto   && $0.type == .gasto) ||
            (type == .ingreso && $0.type == .ingreso)
        }
    }

    private var isValid: Bool {
        guard let v = amountDouble, v > 0 else { return false }
        return !descriptionText.trimmingCharacters(in: .whitespaces).isEmpty && selectedWallet != nil
    }

    // MARK: - Confidence badge

    private var confidenceColor: Color {
        if extracted.confianza >= 0.8 { return AppTheme.successGreen }
        if extracted.confianza >= 0.5 { return AppTheme.warningOrange }
        return AppTheme.dangerRed
    }

    private var confidenceIcon: String {
        if extracted.confianza >= 0.8 { return "checkmark.circle.fill" }
        if extracted.confianza >= 0.5 { return "exclamationmark.circle.fill" }
        return "questionmark.circle.fill"
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                interpretationCard.padding(.horizontal, 20)
                typeToggle.padding(.horizontal, 20)
                amountCard.padding(.horizontal, 20)
                categorySection
                VStack(alignment: .leading, spacing: 10) {
                    sectionLabel("BILLETERA").padding(.horizontal, 20)
                    walletCard.padding(.horizontal, 20)
                }
                VStack(alignment: .leading, spacing: 10) {
                    sectionLabel("DETALLES").padding(.horizontal, 20)
                    detailsCard.padding(.horizontal, 20)
                }
                Spacer(minLength: 96)
            }
            .padding(.top, 12)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Confirmar transacción")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Volver") { dismiss() }
                    .disabled(showConfirmation)
            }
        }
        .onChange(of: type) { _, _ in
            if let cat = selectedCategory,
               !filteredCategories.contains(where: { $0.id == cat.id }) {
                selectedCategory = nil
            }
        }
        .onChange(of: amount) { _, new in
            let fmt = Self.fmtInput(new)
            if fmt != new { amount = fmt }
        }
        .safeAreaInset(edge: .bottom) { saveButton }
        .overlay { if showConfirmation { confirmationOverlay } }
        .preferredColorScheme(preferredScheme)
    }

    // MARK: - Interpretation Card

    private var interpretationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.accentBlue)
                Text("Lo que entendí:")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Spacer()
                confidenceBadge
            }
            Text(extracted.interpretacion)
                .font(.body)
                .foregroundStyle(colorScheme == .dark ? .white : .primary)
                .fixedSize(horizontal: false, vertical: true)

            if extracted.confianza < 0.7 {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(AppTheme.warningOrange)
                    Text("Baja confianza — revisa los campos antes de guardar")
                        .font(.caption)
                        .foregroundStyle(AppTheme.warningOrange)
                }
                .padding(.top, 2)
            }
        }
        .padding(16)
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    private var confidenceBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: confidenceIcon).font(.caption2)
            Text("\(Int(extracted.confianza * 100))%").font(.caption2).fontWeight(.semibold)
        }
        .foregroundStyle(confidenceColor)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(confidenceColor.opacity(0.15)))
    }

    // MARK: - Type Toggle

    private var typeToggle: some View {
        HStack(spacing: 6) {
            typeButton(for: .gasto,   label: "Gasto",   icon: "arrow.down.right")
            typeButton(for: .ingreso, label: "Ingreso", icon: "arrow.up.right")
        }
        .padding(5)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func typeButton(for t: TransactionType, label: String, icon: String) -> some View {
        let color: Color = t == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed
        let selected = type == t
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { type = t }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                Text(label).font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(selected ? .white : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(selected ? color : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Amount Card

    private var amountCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("$")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(accentColor.opacity(0.55))
                    .padding(.bottom, 2)
                TextField("0", text: $amount)
                    .keyboardType(.numberPad)
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(accentColor)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
            .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 16)

            Rectangle().fill(Color(.separator)).frame(height: 1).padding(.horizontal, 20)

            TextField(
                type == .ingreso ? "¿De dónde viene?" : "¿En qué lo gastaste?",
                text: $descriptionText
            )
            .font(.system(size: 17))
            .padding(.horizontal, 20).padding(.vertical, 18)
        }
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
        .animation(.easeInOut(duration: 0.25), value: type)
    }

    // MARK: - Category Section

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("CATEGORÍA").padding(.horizontal, 20)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(filteredCategories) { cat in categoryChip(cat) }
                }
                .padding(.horizontal, 20).padding(.vertical, 2)
            }
        }
    }

    private func categoryChip(_ cat: Category) -> some View {
        let selected = selectedCategory?.id == cat.id
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) {
                selectedCategory = selected ? nil : cat
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: cat.icon).font(.system(size: 13, weight: .medium))
                Text(cat.name).font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(selected ? .white : cat.color)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(selected ? cat.color : cat.color.opacity(0.13)))
            .scaleEffect(selected ? 1.04 : 1.0)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Wallet Card

    private var walletCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(wallets.enumerated()), id: \.element.id) { idx, wallet in
                walletRow(wallet)
                if idx < wallets.count - 1 { Divider().padding(.leading, 70) }
            }
        }
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    private func walletRow(_ wallet: Wallet) -> some View {
        let selected = selectedWallet?.id == wallet.id
        return Button {
            withAnimation(.spring(response: 0.25)) { selectedWallet = wallet }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(wallet.color.opacity(0.15)).frame(width: 38, height: 38)
                    Image(systemName: wallet.icon)
                        .font(.system(size: 15, weight: .medium)).foregroundStyle(wallet.color)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(wallet.name).font(.subheadline).fontWeight(.medium)
                    Text(CurrencyFormatter.format(wallet.balance)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(accentColor).font(.title3)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(selected ? accentColor.opacity(0.07) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.25), value: selected)
    }

    // MARK: - Details Card

    private var detailsCard: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "calendar").foregroundStyle(accentColor).frame(width: 22)
                Text("Fecha").font(.subheadline)
                Spacer()
                DatePicker("", selection: $date, displayedComponents: .date).labelsHidden()
            }
            .padding(.horizontal, 18).padding(.vertical, 14)

            Rectangle().fill(Color(.separator)).frame(height: 1).padding(.leading, 58)

            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "note.text").foregroundStyle(.secondary).frame(width: 22).padding(.top, 2)
                TextField("Nota adicional (opcional)", text: $note, axis: .vertical)
                    .font(.subheadline).lineLimit(1...3)
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
        }
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Save Button

    private var saveButton: some View {
        Button(action: saveTransaction) {
            HStack(spacing: 8) {
                Image(systemName: type == .ingreso ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 14, weight: .bold))
                Text(type == .ingreso ? "Confirmar Ingreso" : "Confirmar Gasto")
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: 16).fill(accentGradient))
            .opacity(isValid ? 1 : 0.5)
        }
        .disabled(!isValid || showConfirmation)
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .animation(.easeInOut(duration: 0.2), value: type)
    }

    // MARK: - Confirmation Overlay

    private var confirmationOverlay: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .opacity(cardOpacity)

            VStack(spacing: 28) {
                ZStack {
                    ForEach(0..<3) { i in
                        Circle()
                            .fill(accentColor.opacity(0.45))
                            .frame(width: 7, height: 7)
                            .offset(y: -dotRadius)
                            .rotationEffect(.degrees(Double(i) * 120))
                            .opacity(dotOpacity)
                    }
                    Circle()
                        .fill(accentColor.opacity(0.12))
                        .frame(width: 90, height: 90)
                    Image(systemName: selectedCategory?.icon ?? (type == .ingreso ? "arrow.up.right" : "arrow.down.right"))
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(accentColor)
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white)
                        .background(Circle().fill(accentColor).frame(width: 22, height: 22))
                        .offset(x: 30, y: -30)
                }
                .scaleEffect(iconScale)

                VStack(spacing: 10) {
                    Text(type == .ingreso ? "Ingreso registrado" : "Gasto registrado")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .kerning(0.5)
                    Text("$\(amount)")
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .foregroundStyle(accentColor)
                    if !descriptionText.isEmpty {
                        Text(descriptionText)
                            .font(.headline)
                            .foregroundStyle(.primary)
                    }
                    if let cat = selectedCategory {
                        HStack(spacing: 6) {
                            Image(systemName: cat.icon).font(.caption)
                            Text(cat.name).font(.subheadline)
                        }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Capsule().fill(cat.color.opacity(0.12)))
                    }
                }
            }
            .padding(40)
            .background(
                RoundedRectangle(cornerRadius: 28)
                    .fill(AppTheme.cardBackground)
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.4 : 0.1), radius: 30, y: 10)
            )
            .padding(.horizontal, 32)
            .scaleEffect(cardScale)
            .opacity(cardOpacity)
        }
        .onAppear { animateConfirmationIn() }
    }

    private func animateConfirmationIn() {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.7)) {
            cardScale   = 1.0
            cardOpacity = 1.0
        }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.52).delay(0.08)) {
            iconScale = 1.0
        }
        withAnimation(.easeOut(duration: 0.5).delay(0.15)) {
            dotRadius  = 58
            dotOpacity = 0.6
        }
        withAnimation(.easeIn(duration: 0.35).delay(0.55)) {
            dotOpacity = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
            isPresented = false
        }
    }

    // MARK: - Helpers

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .kerning(1.5)
    }

    // MARK: - Save

    private func saveTransaction() {
        guard let amountValue = amountDouble else { return }

        modelContext.insert(Transaction(
            type:            type,
            amount:          amountValue,
            category:        selectedCategory,
            wallet:          selectedWallet,
            descriptionText: descriptionText,
            date:            date,
            note:            note
        ))
        try? modelContext.save()

        if type == .gasto {
            NotificationService.checkBudgetsIfNeeded(context: modelContext)
        }

        withAnimation { showConfirmation = true }
    }
}
