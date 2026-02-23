import SwiftUI
import SwiftData

struct AddRecurringView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var categories: [Category]
    @Query(filter: #Predicate<Wallet> { $0.isActive }) private var wallets: [Wallet]

    var itemToEdit: RecurringTransaction? = nil
    private var isEditing: Bool { itemToEdit != nil }

    @State private var type: TransactionType
    @State private var amount: String
    @State private var selectedCategory: Category?
    @State private var selectedWallet: Wallet?
    @State private var descriptionText: String
    @State private var frequency: RecurrenceFrequency
    @State private var startDate: Date
    @State private var hasEndDate: Bool
    @State private var endDate: Date
    @State private var note: String

    init(itemToEdit: RecurringTransaction? = nil) {
        self.itemToEdit = itemToEdit
        if let item = itemToEdit {
            _type = State(initialValue: item.type)
            let amt = item.amount.truncatingRemainder(dividingBy: 1) == 0
                ? String(Int(item.amount)) : String(item.amount)
            _amount = State(initialValue: amt)
            _selectedCategory = State(initialValue: item.category)
            _selectedWallet = State(initialValue: item.wallet)
            _descriptionText = State(initialValue: item.descriptionText)
            _frequency = State(initialValue: item.frequency)
            _startDate = State(initialValue: item.startDate)
            _hasEndDate = State(initialValue: item.endDate != nil)
            _endDate = State(initialValue: item.endDate ?? Calendar.current.date(byAdding: .year, value: 1, to: item.startDate) ?? .now)
            _note = State(initialValue: item.note)
        } else {
            _type = State(initialValue: .gasto)
            _amount = State(initialValue: "")
            _selectedCategory = State(initialValue: nil)
            _selectedWallet = State(initialValue: nil)
            _descriptionText = State(initialValue: "")
            _frequency = State(initialValue: .monthly)
            _startDate = State(initialValue: Date.now)
            _hasEndDate = State(initialValue: false)
            _endDate = State(initialValue: Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now)
            _note = State(initialValue: "")
        }
    }

    private var filteredCategories: [Category] {
        categories.filter {
            $0.type == .ambos
            || (type == .gasto && $0.type == .gasto)
            || (type == .ingreso && $0.type == .ingreso)
        }
    }

    private var isValid: Bool {
        guard let value = Double(amount), value > 0 else { return false }
        return !descriptionText.isEmpty && selectedWallet != nil
    }

    private var previewNextDate: Date {
        if isEditing, let item = itemToEdit, item.lastGeneratedDate != nil {
            return item.nextDueDate
        }
        return startDate
    }

    var body: some View {
        NavigationStack {
            Form {
                // Type picker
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
                    TextField("Ej: Netflix, Arriendo, Salario", text: $descriptionText)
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
                                            .background(selectedCategory?.id == category.id
                                                        ? category.color : category.color.opacity(0.15))
                                            .foregroundStyle(selectedCategory?.id == category.id
                                                             ? .white : category.color)
                                            .clipShape(Circle())
                                        Text(category.name)
                                            .font(.caption2)
                                            .foregroundStyle(selectedCategory?.id == category.id
                                                             ? category.color : .secondary)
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
                                Image(systemName: wallet.icon).foregroundStyle(wallet.color)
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

                // Frequency
                Section("Frecuencia") {
                    Picker("Frecuencia", selection: $frequency) {
                        ForEach(RecurrenceFrequency.allCases) { f in
                            Label(f.rawValue, systemImage: f.icon).tag(f)
                        }
                    }
                    .pickerStyle(.menu)
                }

                // Dates
                Section("Fechas") {
                    DatePicker("Inicio", selection: $startDate, displayedComponents: .date)

                    Toggle("Fecha de fin", isOn: $hasEndDate)

                    if hasEndDate {
                        DatePicker("Fin", selection: $endDate,
                                   in: startDate..., displayedComponents: .date)
                    }
                }

                // Preview
                Section {
                    HStack {
                        Image(systemName: "repeat.circle.fill")
                            .foregroundStyle(AppTheme.accentBlue)
                        Text(isEditing ? "Próxima ocurrencia" : "Primera generación")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(DateHelper.shortDateFormatter.string(from: previewNextDate))
                            .fontWeight(.medium)
                    }
                }

                // Note
                Section("Nota (opcional)") {
                    TextField("Nota adicional...", text: $note, axis: .vertical)
                        .lineLimit(3)
                }
            }
            .navigationTitle(isEditing ? "Editar recurrente" : "Nuevo recurrente")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save() }
                        .fontWeight(.semibold)
                        .disabled(!isValid)
                }
            }
        }
    }

    private func save() {
        guard let amountValue = Double(amount), amountValue > 0 else { return }
        let finalEndDate: Date? = hasEndDate ? endDate : nil

        if isEditing, let item = itemToEdit {
            item.type = type
            item.amount = amountValue
            item.descriptionText = descriptionText
            item.category = selectedCategory
            item.wallet = selectedWallet
            item.frequency = frequency
            item.startDate = startDate
            item.endDate = finalEndDate
            item.note = note
            try? modelContext.save()
        } else {
            let item = RecurringTransaction(
                type: type,
                amount: amountValue,
                category: selectedCategory,
                wallet: selectedWallet,
                descriptionText: descriptionText,
                note: note,
                frequency: frequency,
                startDate: startDate,
                endDate: finalEndDate
            )
            modelContext.insert(item)
            try? modelContext.save()

            // Generar inmediatamente si la fecha inicio ya llegó
            RecurringTransactionService.processAll([item], context: modelContext)
        }

        dismiss()
    }
}
