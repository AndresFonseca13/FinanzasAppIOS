import SwiftUI
import SwiftData

struct AddSavingGoalView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var goalToEdit: SavingGoal? = nil
    private var isEditing: Bool { goalToEdit != nil }

    @State private var name: String
    @State private var selectedIcon: String
    @State private var selectedColor: String
    @State private var targetAmount: String
    @State private var hasDeadline: Bool
    @State private var deadline: Date
    @State private var note: String

    init(goalToEdit: SavingGoal? = nil) {
        self.goalToEdit = goalToEdit
        if let g = goalToEdit {
            _name = State(initialValue: g.name)
            _selectedIcon = State(initialValue: g.icon)
            _selectedColor = State(initialValue: g.colorHex)
            let amt = g.targetAmount.truncatingRemainder(dividingBy: 1) == 0
                ? String(Int(g.targetAmount)) : String(g.targetAmount)
            _targetAmount = State(initialValue: amt)
            _hasDeadline = State(initialValue: g.deadline != nil)
            _deadline = State(initialValue: g.deadline ?? Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now)
            _note = State(initialValue: g.note)
        } else {
            _name = State(initialValue: "")
            _selectedIcon = State(initialValue: WalletOptions.icons[18]) // piggybank.fill
            _selectedColor = State(initialValue: WalletOptions.colors[5]) // verde
            _targetAmount = State(initialValue: "")
            _hasDeadline = State(initialValue: false)
            _deadline = State(initialValue: Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now)
            _note = State(initialValue: "")
        }
    }

    private var isValid: Bool {
        guard let value = Double(targetAmount), value > 0 else { return false }
        return !name.isEmpty
    }

    private var monthlyNeeded: Double? {
        guard hasDeadline,
              let months = Calendar.current.dateComponents([.month], from: .now, to: deadline).month,
              months > 0,
              let amount = Double(targetAmount), amount > 0 else { return nil }
        return amount / Double(months)
    }

    var body: some View {
        NavigationStack {
            Form {
                // Name
                Section("Nombre de la meta") {
                    TextField("Ej: Vacaciones, Emergencias, Laptop", text: $name)
                }

                // Amount
                Section("Monto objetivo") {
                    HStack {
                        Text("$")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(Color(hex: selectedColor))
                        TextField("0", text: $targetAmount)
                            .keyboardType(.numberPad)
                            .font(.title2)
                            .fontWeight(.bold)
                    }

                    if let monthly = monthlyNeeded {
                        HStack {
                            Image(systemName: "calendar")
                                .foregroundStyle(.secondary)
                            Text("Ahorro mensual necesario")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(CurrencyFormatter.format(monthly))
                                .fontWeight(.semibold)
                                .foregroundStyle(Color(hex: selectedColor))
                        }
                        .font(.subheadline)
                    }
                }

                // Icon
                Section("Icono") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(WalletOptions.icons, id: \.self) { icon in
                            Button {
                                selectedIcon = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(selectedIcon == icon
                                                ? Color(hex: selectedColor)
                                                : Color(.tertiarySystemFill))
                                    .foregroundStyle(selectedIcon == icon ? .white : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Color
                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(WalletOptions.colors, id: \.self) { colorHex in
                            Button {
                                selectedColor = colorHex
                            } label: {
                                Circle()
                                    .fill(Color(hex: colorHex))
                                    .frame(width: 40, height: 40)
                                    .overlay {
                                        if selectedColor == colorHex {
                                            Image(systemName: "checkmark")
                                                .font(.caption.bold())
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Deadline
                Section("Fecha límite") {
                    Toggle("Tiene fecha límite", isOn: $hasDeadline)
                    if hasDeadline {
                        DatePicker("Fecha", selection: $deadline,
                                   in: Date.now..., displayedComponents: .date)
                    }
                }

                // Note
                Section("Nota (opcional)") {
                    TextField("Descripción de tu meta...", text: $note, axis: .vertical)
                        .lineLimit(3)
                }
            }
            .navigationTitle(isEditing ? "Editar meta" : "Nueva meta")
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
        guard let amount = Double(targetAmount), amount > 0 else { return }
        let finalDeadline: Date? = hasDeadline ? deadline : nil

        if isEditing, let g = goalToEdit {
            g.name = name
            g.icon = selectedIcon
            g.colorHex = selectedColor
            g.targetAmount = amount
            g.deadline = finalDeadline
            g.note = note
        } else {
            let goal = SavingGoal(
                name: name,
                icon: selectedIcon,
                colorHex: selectedColor,
                targetAmount: amount,
                deadline: finalDeadline,
                note: note
            )
            modelContext.insert(goal)
        }
        try? modelContext.save()
        dismiss()
    }
}
