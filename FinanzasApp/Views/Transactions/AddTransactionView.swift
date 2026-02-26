import SwiftUI
import SwiftData

struct AddTransactionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss
    @Environment(\.colorScheme)  private var colorScheme
    @AppStorage("theme.mode")    private var themeMode = "system"

    @Query private var categories: [Category]
    @Query(filter: #Predicate<Wallet> { $0.isActive }) private var wallets: [Wallet]

    var transactionToEdit: Transaction? = nil
    private var isEditing: Bool { transactionToEdit != nil }

    @State private var type:             TransactionType
    @State private var amount:           String
    @State private var selectedCategory: Category?
    @State private var selectedWallet:   Wallet?
    @State private var descriptionText:  String
    @State private var date:             Date
    @State private var note:             String

    @FocusState private var amountFocused: Bool

    init(transactionToEdit: Transaction? = nil, defaultType: TransactionType = .gasto) {
        self.transactionToEdit = transactionToEdit
        if let t = transactionToEdit {
            _type            = State(initialValue: t.type)
            let fmt          = t.amount.truncatingRemainder(dividingBy: 1) == 0
                               ? String(Int(t.amount)) : String(t.amount)
            _amount          = State(initialValue: fmt)
            _selectedCategory = State(initialValue: t.category)
            _selectedWallet   = State(initialValue: t.wallet)
            _descriptionText  = State(initialValue: t.descriptionText)
            _date             = State(initialValue: t.date)
            _note             = State(initialValue: t.note)
        } else {
            _type            = State(initialValue: defaultType)
            _amount          = State(initialValue: "")
            _selectedCategory = State(initialValue: nil)
            _selectedWallet   = State(initialValue: nil)
            _descriptionText  = State(initialValue: "")
            _date             = State(initialValue: .now)
            _note             = State(initialValue: "")
        }
    }

    // MARK: - Helpers

    private var accentColor: Color {
        type == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed
    }

    private var accentGradient: LinearGradient {
        type == .ingreso ? AppTheme.gradientGreen : AppTheme.gradientRed
    }

    private var filteredCategories: [Category] {
        categories.filter {
            $0.type == .ambos ||
            (type == .gasto   && $0.type == .gasto) ||
            (type == .ingreso && $0.type == .ingreso)
        }
    }

    private var isValid: Bool {
        guard let v = Double(amount), v > 0 else { return false }
        return !descriptionText.trimmingCharacters(in: .whitespaces).isEmpty && selectedWallet != nil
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
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 1 · Type toggle
                    typeToggle
                        .padding(.horizontal, 20)

                    // 2 · Amount + description
                    amountCard
                        .padding(.horizontal, 20)

                    // 3 · Category scroll (edge-to-edge)
                    categorySection

                    // 4 · Wallet
                    VStack(alignment: .leading, spacing: 10) {
                        sectionLabel("BILLETERA")
                        walletCard
                            .padding(.horizontal, 20)
                    }

                    // 5 · Date + note
                    VStack(alignment: .leading, spacing: 10) {
                        sectionLabel("DETALLES")
                        detailsCard
                            .padding(.horizontal, 20)
                    }

                    Spacer(minLength: 96)
                }
                .padding(.top, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(isEditing ? "Editar" : (type == .ingreso ? "Nuevo Ingreso" : "Nuevo Gasto"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
            .onChange(of: type) { _, _ in
                if let cat = selectedCategory,
                   !filteredCategories.contains(where: { $0.id == cat.id }) {
                    selectedCategory = nil
                }
            }
            .safeAreaInset(edge: .bottom) { saveButton }
        }
        .preferredColorScheme(preferredScheme)
    }

    // MARK: - Type toggle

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
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(label)
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(selected ? .white : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(selected ? color : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Amount card

    private var amountCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Amount row
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("$")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(accentColor.opacity(0.55))
                    .padding(.bottom, 2)

                TextField("0", text: $amount)
                    .keyboardType(.numberPad)
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(accentColor)
                    .focused($amountFocused)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 16)
            .onTapGesture { amountFocused = true }

            Rectangle()
                .fill(Color(.separator))
                .frame(height: 1)
                .padding(.horizontal, 20)

            // Description
            TextField(
                type == .ingreso ? "¿De dónde viene?" : "¿En qué lo gastaste?",
                text: $descriptionText
            )
            .font(.system(size: 17))
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
        .animation(.easeInOut(duration: 0.25), value: type)
    }

    // MARK: - Category section

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("CATEGORÍA")
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(filteredCategories) { cat in
                        categoryChip(cat)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 2)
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
                Image(systemName: cat.icon)
                    .font(.system(size: 13, weight: .medium))
                Text(cat.name)
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(selected ? .white : cat.color)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                Capsule().fill(selected ? cat.color : cat.color.opacity(0.13))
            )
            .scaleEffect(selected ? 1.04 : 1.0)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Wallet card

    private var walletCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(wallets.enumerated()), id: \.element.id) { idx, wallet in
                walletRow(wallet)
                if idx < wallets.count - 1 {
                    Divider().padding(.leading, 70)
                }
            }
        }
        .background(AppTheme.cardBackground)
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
                        .fill(wallet.color.opacity(0.15))
                        .frame(width: 38, height: 38)
                    Image(systemName: wallet.icon)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(wallet.color)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(wallet.name)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Text(CurrencyFormatter.format(wallet.balance))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(accentColor)
                        .font(.title3)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(selected ? accentColor.opacity(0.07) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.25), value: selected)
    }

    // MARK: - Details card

    private var detailsCard: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "calendar")
                    .foregroundStyle(accentColor)
                    .frame(width: 22)
                Text("Fecha")
                    .font(.subheadline)
                Spacer()
                DatePicker("", selection: $date, displayedComponents: .date)
                    .labelsHidden()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Rectangle()
                .fill(Color(.separator))
                .frame(height: 1)
                .padding(.leading, 58)

            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "note.text")
                    .foregroundStyle(.secondary)
                    .frame(width: 22)
                    .padding(.top, 2)
                TextField("Nota adicional (opcional)", text: $note, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(1...3)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Save button

    private var saveButton: some View {
        Button(action: saveTransaction) {
            HStack(spacing: 8) {
                Image(systemName: type == .ingreso ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 14, weight: .bold))
                Text(isEditing ? "Guardar cambios"
                     : (type == .ingreso ? "Guardar Ingreso" : "Guardar Gasto"))
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(accentGradient)
            )
            .opacity(isValid ? 1 : 0.5)
        }
        .disabled(!isValid)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .animation(.easeInOut(duration: 0.2), value: type)
    }

    // MARK: - Helpers

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .kerning(1.5)
    }

    // MARK: - Save logic

    private func saveTransaction() {
        guard let amountValue = Double(amount) else { return }

        if isEditing, let t = transactionToEdit {
            t.type            = type
            t.amount          = amountValue
            t.descriptionText = descriptionText
            t.category        = selectedCategory
            t.wallet          = selectedWallet
            t.date            = date
            t.note            = note
        } else {
            let transaction = Transaction(
                type:            type,
                amount:          amountValue,
                category:        selectedCategory,
                wallet:          selectedWallet,
                descriptionText: descriptionText,
                date:            date,
                note:            note
            )
            modelContext.insert(transaction)
        }
        try? modelContext.save()

        if type == .gasto {
            NotificationService.checkBudgetsIfNeeded(context: modelContext)
        }
        dismiss()
    }
}
