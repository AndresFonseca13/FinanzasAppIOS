import SwiftUI
import SwiftData

struct StockDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var position: StockPosition
    @State private var showingDeleteAlert = false
    @State private var isEditing = false

    // Edit state
    @State private var editSymbol = ""
    @State private var editCompanyName = ""
    @State private var editShares = ""
    @State private var editPurchasePrice = ""
    @State private var editPurchaseDate = Date.now
    @State private var editNote = ""

    var body: some View {
        List {
            // Header
            Section {
                VStack(spacing: 12) {
                    Text(position.symbol)
                        .font(.title)
                        .fontWeight(.bold)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(AppTheme.accentBlue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    Text(position.companyName)
                        .font(.title3)
                        .fontWeight(.medium)

                    // P&L Display
                    HStack(spacing: 8) {
                        Image(systemName: position.profitLoss >= 0 ? "arrow.up.right" : "arrow.down.right")
                        Text(CurrencyFormatter.formatUSD(position.profitLoss))
                        Text(String(format: "(%.1f%%)", position.profitLossPercentage))
                    }
                    .font(.headline)
                    .foregroundStyle(position.profitLoss >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .listRowBackground(Color.clear)
            }

            if isEditing {
                editSection
            } else {
                detailSections
            }

            // Delete
            Section {
                Button(role: .destructive) {
                    showingDeleteAlert = true
                } label: {
                    HStack {
                        Spacer()
                        Label("Eliminar Posicion", systemImage: "trash")
                        Spacer()
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    if isEditing {
                        saveEdits()
                    } else {
                        startEditing()
                    }
                } label: {
                    Text(isEditing ? "Guardar" : "Editar")
                        .fontWeight(.semibold)
                }
            }
        }
        .alert("Eliminar Posicion", isPresented: $showingDeleteAlert) {
            Button("Cancelar", role: .cancel) {}
            Button("Eliminar", role: .destructive) {
                modelContext.delete(position)
                try? modelContext.save()
                dismiss()
            }
        } message: {
            Text("Se eliminara esta posicion permanentemente.")
        }
    }

    // MARK: - Detail Sections (read-only)
    private var detailSections: some View {
        Group {
            Section("Posicion") {
                detailRow("Acciones", value: String(format: "%.2f", position.shares))
                detailRow("Precio de compra", value: CurrencyFormatter.formatUSD(position.purchasePrice))
                detailRow("Precio actual", value: CurrencyFormatter.formatUSD(position.currentPrice))
                detailRow("Fecha de compra", value: DateHelper.shortDateFormatter.string(from: position.purchaseDate))
            }

            Section("Resumen Financiero") {
                detailRow("Total invertido", value: CurrencyFormatter.formatUSD(position.totalInvested))
                detailRow("Valor actual", value: CurrencyFormatter.formatUSD(position.currentValue))

                HStack {
                    Text("Ganancia/Perdida")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%@%@",
                                position.profitLoss >= 0 ? "+" : "",
                                CurrencyFormatter.formatUSD(position.profitLoss)))
                        .fontWeight(.semibold)
                        .foregroundStyle(position.profitLoss >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
                }

                HStack {
                    Text("Rendimiento")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%@%.1f%%",
                                position.profitLossPercentage >= 0 ? "+" : "",
                                position.profitLossPercentage))
                        .fontWeight(.semibold)
                        .foregroundStyle(position.profitLoss >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
                }
            }

            if !position.note.isEmpty {
                Section("Nota") {
                    Text(position.note)
                        .font(.subheadline)
                }
            }
        }
    }

    // MARK: - Edit Section
    private var editSection: some View {
        Group {
            Section("Accion") {
                HStack {
                    Text("Simbolo")
                    Spacer()
                    TextField("AAPL", text: $editSymbol)
                        .textInputAutocapitalization(.characters)
                        .multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Empresa")
                    Spacer()
                    TextField("Apple Inc.", text: $editCompanyName)
                        .multilineTextAlignment(.trailing)
                }
            }

            Section("Posicion") {
                HStack {
                    Text("Acciones")
                    Spacer()
                    TextField("0", text: $editShares)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Precio de compra (USD)")
                    Spacer()
                    TextField("0.00", text: $editPurchasePrice)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                DatePicker("Fecha de compra", selection: $editPurchaseDate, displayedComponents: .date)
            }

            Section("Nota") {
                TextField("Nota adicional...", text: $editNote, axis: .vertical)
                    .lineLimit(3)
            }

            Section {
                Button("Cancelar edicion") {
                    isEditing = false
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Actions
    private func startEditing() {
        editSymbol = position.symbol
        editCompanyName = position.companyName
        editShares = String(format: "%.2f", position.shares)
        editPurchasePrice = String(format: "%.2f", position.purchasePrice)
        editPurchaseDate = position.purchaseDate
        editNote = position.note
        isEditing = true
    }

    private func saveEdits() {
        position.symbol = editSymbol.uppercased()
        position.companyName = editCompanyName
        if let shares = Double(editShares), shares > 0 {
            position.shares = shares
        }
        if let price = Double(editPurchasePrice), price > 0 {
            position.purchasePrice = price
        }
        position.purchaseDate = editPurchaseDate
        position.note = editNote
        try? modelContext.save()
        isEditing = false
    }

    private func detailRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
    }
}
