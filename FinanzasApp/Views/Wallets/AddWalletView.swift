import SwiftUI
import SwiftData

struct AddWalletView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var selectedIcon = "wallet.pass.fill"
    @State private var selectedColor = "#3F51B5"
    @State private var initialBalance = ""

    private let icons = WalletOptions.icons
    private let colors = WalletOptions.colors

    var body: some View {
        NavigationStack {
            Form {
                Section("Nombre") {
                    TextField("Ej: Nequi, Bancolombia, Efectivo", text: $name)
                }

                Section("Icono") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(icons, id: \.self) { icon in
                            Button {
                                selectedIcon = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.title2)
                                    .frame(width: 50, height: 50)
                                    .background(selectedIcon == icon ? Color(hex: selectedColor) : Color(.tertiarySystemFill))
                                    .foregroundStyle(selectedIcon == icon ? .white : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(colors, id: \.self) { color in
                            Button {
                                selectedColor = color
                            } label: {
                                Circle()
                                    .fill(Color(hex: color))
                                    .frame(width: 40, height: 40)
                                    .overlay {
                                        if selectedColor == color {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(.white)
                                                .fontWeight(.bold)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section("Saldo Inicial (opcional)") {
                    HStack {
                        Text("$")
                            .fontWeight(.semibold)
                        TextField("0", text: $initialBalance)
                            .keyboardType(.numberPad)
                    }
                    Text("Se registrara como un ingreso inicial")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Nueva Billetera")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        saveWallet()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.isEmpty)
                }
            }
        }
    }

    private func saveWallet() {
        let wallet = Wallet(name: name, icon: selectedIcon, colorHex: selectedColor)
        modelContext.insert(wallet)

        // Create initial balance transaction if specified
        if let balance = Double(initialBalance), balance > 0 {
            let transaction = Transaction(
                type: .ingreso,
                amount: balance,
                wallet: wallet,
                descriptionText: "Saldo inicial \(name)",
                date: .now,
                note: "Saldo inicial al crear la billetera"
            )
            modelContext.insert(transaction)
        }

        try? modelContext.save()
        dismiss()
    }
}
