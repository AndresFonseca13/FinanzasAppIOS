import SwiftUI
import SwiftData

struct AddStockView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var symbol = ""
    @State private var companyName = ""
    @State private var shares = ""
    @State private var purchasePrice = ""
    @State private var currentPrice = ""
    @State private var purchaseDate = Date.now
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Accion") {
                    TextField("Simbolo (ej: AAPL)", text: $symbol)
                        .textInputAutocapitalization(.characters)
                    TextField("Nombre de la empresa", text: $companyName)
                }

                Section("Posicion") {
                    HStack {
                        Text("Acciones")
                        Spacer()
                        TextField("0", text: $shares)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    HStack {
                        Text("Precio de compra (USD)")
                        Spacer()
                        TextField("0.00", text: $purchasePrice)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    HStack {
                        Text("Precio actual (USD)")
                        Spacer()
                        TextField("0.00", text: $currentPrice)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }

                Section("Fecha de compra") {
                    DatePicker("Fecha", selection: $purchaseDate, displayedComponents: .date)
                }

                Section("Nota (opcional)") {
                    TextField("Nota adicional...", text: $note, axis: .vertical)
                        .lineLimit(3)
                }

                // Preview
                if isValid {
                    Section("Vista previa") {
                        let sharesVal = Double(shares) ?? 0
                        let purchasePriceVal = Double(purchasePrice) ?? 0
                        let currentPriceVal = Double(currentPrice) ?? 0
                        let invested = sharesVal * purchasePriceVal
                        let current = sharesVal * currentPriceVal
                        let pl = current - invested
                        let plPct = invested > 0 ? (pl / invested) * 100 : 0

                        HStack {
                            Text("Total invertido")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(CurrencyFormatter.formatUSD(invested))
                        }
                        HStack {
                            Text("Valor actual")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(CurrencyFormatter.formatUSD(current))
                        }
                        HStack {
                            Text("Ganancia/Perdida")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%@%@ (%.1f%%)",
                                        pl >= 0 ? "+" : "",
                                        CurrencyFormatter.formatUSD(pl),
                                        plPct))
                                .foregroundStyle(pl >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
                                .fontWeight(.medium)
                        }
                    }
                }
            }
            .navigationTitle("Nueva Posicion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        saveStock()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
        }
    }

    private var isValid: Bool {
        guard let s = Double(shares), s > 0,
              let pp = Double(purchasePrice), pp > 0,
              let cp = Double(currentPrice), cp > 0 else { return false }
        return !symbol.isEmpty && !companyName.isEmpty
    }

    private func saveStock() {
        guard let sharesVal = Double(shares),
              let purchasePriceVal = Double(purchasePrice),
              let currentPriceVal = Double(currentPrice) else { return }

        let position = StockPosition(
            symbol: symbol.uppercased(),
            companyName: companyName,
            shares: sharesVal,
            purchasePrice: purchasePriceVal,
            currentPrice: currentPriceVal,
            purchaseDate: purchaseDate,
            note: note
        )
        modelContext.insert(position)
        try? modelContext.save()
        dismiss()
    }
}
