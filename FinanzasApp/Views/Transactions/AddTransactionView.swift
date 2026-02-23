import SwiftUI
import SwiftData

struct AddTransactionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var categories: [Category]
    @Query(filter: #Predicate<Wallet> { $0.isActive }) private var wallets: [Wallet]

    var transactionToEdit: Transaction? = nil
    private var isEditing: Bool { transactionToEdit != nil }

    @State private var type: TransactionType
    @State private var amount: String
    @State private var selectedCategory: Category?
    @State private var selectedWallet: Wallet?
    @State private var descriptionText: String
    @State private var date: Date
    @State private var note: String

    init(transactionToEdit: Transaction? = nil, defaultType: TransactionType = .gasto) {
        self.transactionToEdit = transactionToEdit
        if let t = transactionToEdit {
            _type = State(initialValue: t.type)
            let formattedAmount = t.amount.truncatingRemainder(dividingBy: 1) == 0
                ? String(Int(t.amount))
                : String(t.amount)
            _amount = State(initialValue: formattedAmount)
            _selectedCategory = State(initialValue: t.category)
            _selectedWallet = State(initialValue: t.wallet)
            _descriptionText = State(initialValue: t.descriptionText)
            _date = State(initialValue: t.date)
            _note = State(initialValue: t.note)
        } else {
            _type = State(initialValue: defaultType)
            _amount = State(initialValue: "")
            _selectedCategory = State(initialValue: nil)
            _selectedWallet = State(initialValue: nil)
            _descriptionText = State(initialValue: "")
            _date = State(initialValue: Date.now)
            _note = State(initialValue: "")
        }
    }

    var filteredCategories: [Category] {
        categories.filter { cat in
            cat.type == .ambos ||
            (type == .gasto && cat.type == .gasto) ||
            (type == .ingreso && cat.type == .ingreso)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                // Type Picker
                Section {
                    Picker("Tipo", selection: $type) {
                        ForEach(TransactionType.allCases) { t in
                            Text(t.rawValue).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .padding()
                }

                // Amount
                Section("Monto") {
                    HStack {
                        Text("$")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(type == .ingreso ? AppTheme.successGreen : AppTheme.dangerRed)
                        TextField("0", text: $amount)
                            .keyboardType(.numberPad)
                            .font(.title2)
                            .fontWeight(.bold)
                    }
                }

                // Description
                Section("Descripcion") {
                    TextField("Ej: Almuerzo en restaurante", text: $descriptionText)
                }

                // Category
                Section("Categoria") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(filteredCategories) { category in
                                Button {
                                    selectedCategory = category
                                } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: category.icon)
                                            .font(.title3)
                                            .frame(width: 44, height: 44)
                                            .background(selectedCategory?.id == category.id ? category.color : category.color.opacity(0.15))
                                            .foregroundStyle(selectedCategory?.id == category.id ? .white : category.color)
                                            .clipShape(Circle())
                                        Text(category.name)
                                            .font(.caption2)
                                            .foregroundStyle(selectedCategory?.id == category.id ? category.color : .secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                // Wallet
                Section("Billetera") {
                    ForEach(wallets) { wallet in
                        Button {
                            selectedWallet = wallet
                        } label: {
                            HStack {
                                Image(systemName: wallet.icon)
                                    .foregroundStyle(wallet.color)
                                Text(wallet.name)
                                Spacer()
                                if selectedWallet?.id == wallet.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(AppTheme.accentBlue)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }

                // Date
                Section("Fecha") {
                    DatePicker("Fecha", selection: $date, displayedComponents: [.date])
                }

                // Note
                Section("Nota (opcional)") {
                    TextField("Nota adicional...", text: $note, axis: .vertical)
                        .lineLimit(3)
                }
            }
            .navigationTitle(isEditing ? "Editar Transaccion" : (type == .gasto ? "Nuevo Gasto" : "Nuevo Ingreso"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        saveTransaction()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
        }
    }

    private var isValid: Bool {
        guard let amountValue = Double(amount), amountValue > 0 else { return false }
        return !descriptionText.isEmpty && selectedWallet != nil
    }

    private func saveTransaction() {
        guard let amountValue = Double(amount) else { return }

        if isEditing, let t = transactionToEdit {
            t.type = type
            t.amount = amountValue
            t.descriptionText = descriptionText
            t.category = selectedCategory
            t.wallet = selectedWallet
            t.date = date
            t.note = note
        } else {
            let transaction = Transaction(
                type: type,
                amount: amountValue,
                category: selectedCategory,
                wallet: selectedWallet,
                descriptionText: descriptionText,
                date: date,
                note: note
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
