import SwiftUI
import SwiftData

struct EditWalletView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var wallet: Wallet

    @State private var name: String
    @State private var selectedIcon: String
    @State private var selectedColor: String

    private let icons = WalletOptions.icons
    private let colors = WalletOptions.colors

    init(wallet: Wallet) {
        self.wallet = wallet
        _name = State(initialValue: wallet.name)
        _selectedIcon = State(initialValue: wallet.icon)
        _selectedColor = State(initialValue: wallet.colorHex)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nombre") {
                    TextField("Nombre de la billetera", text: $name)
                }

                Section("Icono") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(icons, id: \.self) { icon in
                            Button {
                                selectedIcon = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(selectedIcon == icon ? Color(hex: selectedColor) : Color(.tertiarySystemFill))
                                    .foregroundStyle(selectedIcon == icon ? .white : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(colors, id: \.self) { color in
                            Button {
                                selectedColor = color
                            } label: {
                                Circle()
                                    .fill(Color(hex: color))
                                    .frame(width: 36, height: 36)
                                    .overlay {
                                        if selectedColor == color {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(.white)
                                                .fontWeight(.bold)
                                                .font(.caption)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Preview
                Section("Vista previa") {
                    HStack(spacing: 12) {
                        Image(systemName: selectedIcon)
                            .font(.title2)
                            .foregroundStyle(Color(hex: selectedColor))
                            .frame(width: 48, height: 48)
                            .background(Color(hex: selectedColor).opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        Text(name.isEmpty ? "Billetera" : name)
                            .font(.headline)
                    }
                }
            }
            .navigationTitle("Editar Billetera")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        wallet.name = name
                        wallet.icon = selectedIcon
                        wallet.colorHex = selectedColor
                        try? modelContext.save()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}
