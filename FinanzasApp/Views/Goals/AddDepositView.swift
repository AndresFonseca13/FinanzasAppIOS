import SwiftUI
import SwiftData

struct AddDepositView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let goal: SavingGoal

    @State private var amount = ""
    @State private var date = Date.now
    @State private var note = ""

    private var isValid: Bool {
        guard let value = Double(amount), value > 0 else { return false }
        return true
    }

    var body: some View {
        NavigationStack {
            Form {
                // Reference header
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: goal.icon)
                            .font(.title2)
                            .frame(width: 50, height: 50)
                            .background(goal.color.opacity(0.15))
                            .foregroundStyle(goal.color)
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(goal.name)
                                .font(.headline)
                            Text("\(CurrencyFormatter.format(goal.currentAmount)) ahorrados de \(CurrencyFormatter.format(goal.targetAmount))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Color.clear)
                }

                // Amount
                Section("Monto del abono") {
                    HStack {
                        Text("$")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(goal.color)
                        TextField("0", text: $amount)
                            .keyboardType(.numberPad)
                            .font(.title2)
                            .fontWeight(.bold)
                    }
                }

                // Date
                Section("Fecha") {
                    DatePicker("Fecha", selection: $date, displayedComponents: .date)
                }

                // Note
                Section("Nota (opcional)") {
                    TextField("Ej: Quincena, ahorro extra...", text: $note, axis: .vertical)
                        .lineLimit(3)
                }
            }
            .navigationTitle("Nuevo abono")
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
        guard let value = Double(amount), value > 0 else { return }
        let deposit = SavingDeposit(amount: value, date: date, note: note, goal: goal)
        modelContext.insert(deposit)
        try? modelContext.save()
        dismiss()
    }
}
