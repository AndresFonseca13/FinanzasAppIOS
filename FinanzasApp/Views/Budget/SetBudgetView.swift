import SwiftUI
import SwiftData

struct SetBudgetView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var category: Category
    let currentSpent: Double

    @State private var amount: String
    @State private var isWeekly: Bool
    @State private var showingRemoveConfirmation = false

    init(category: Category, currentSpent: Double) {
        self.category = category
        self.currentSpent = currentSpent
        if let budget = category.budget, budget > 0 {
            _amount = State(initialValue: String(Int(budget)))
        } else {
            _amount = State(initialValue: "")
        }
        _isWeekly = State(initialValue: category.budgetIsWeekly)
    }

    private var isValid: Bool {
        guard let value = Double(amount), value > 0 else { return false }
        return true
    }

    var body: some View {
        NavigationStack {
            Form {
                // Category header
                Section {
                    HStack(spacing: 16) {
                        Image(systemName: category.icon)
                            .font(.title2)
                            .frame(width: 52, height: 52)
                            .background(category.color.opacity(0.15))
                            .foregroundStyle(category.color)
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(category.name)
                                .font(.headline)
                            Text("Gastado: \(CurrencyFormatter.format(currentSpent))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Color.clear)
                }

                // Period selector
                Section("Período") {
                    Picker("Período", selection: $isWeekly) {
                        Text("Mensual").tag(false)
                        Text("Semanal").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                }

                // Budget amount
                Section(isWeekly ? "Presupuesto semanal" : "Presupuesto mensual") {
                    HStack {
                        Text("$")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(category.color)
                        TextField("0", text: $amount)
                            .keyboardType(.numberPad)
                            .font(.title2)
                            .fontWeight(.bold)
                    }
                }

                // Remove budget
                if category.budget != nil {
                    Section {
                        Button(role: .destructive) {
                            showingRemoveConfirmation = true
                        } label: {
                            HStack {
                                Spacer()
                                Label("Eliminar presupuesto", systemImage: "trash")
                                Spacer()
                            }
                        }
                    }
                }
            }
            .navigationTitle(category.budget != nil ? "Editar presupuesto" : "Nuevo presupuesto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { saveBudget() }
                        .fontWeight(.semibold)
                        .disabled(!isValid)
                }
            }
            .alert("Eliminar presupuesto", isPresented: $showingRemoveConfirmation) {
                Button("Cancelar", role: .cancel) {}
                Button("Eliminar", role: .destructive) { removeBudget() }
            } message: {
                Text("Se eliminará el límite de presupuesto para \(category.name).")
            }
        }
    }

    private func saveBudget() {
        guard let value = Double(amount), value > 0 else { return }
        category.budget = value
        category.budgetIsWeekly = isWeekly
        try? modelContext.save()
        dismiss()
    }

    private func removeBudget() {
        category.budget = nil
        category.budgetIsWeekly = false
        try? modelContext.save()
        dismiss()
    }
}
