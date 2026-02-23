import SwiftUI
import SwiftData

struct TransactionDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let transaction: Transaction
    @State private var showingDeleteAlert = false
    @State private var showingEditTransaction = false

    var body: some View {
        List {
            // Header
            Section {
                VStack(spacing: 12) {
                    Image(systemName: transaction.category?.icon ?? "questionmark.circle")
                        .font(.system(size: 40))
                        .foregroundStyle(transaction.category?.color ?? .secondary)
                        .frame(width: 72, height: 72)
                        .background((transaction.category?.color ?? .secondary).opacity(0.1))
                        .clipShape(Circle())

                    Text(transaction.descriptionText)
                        .font(.title3)
                        .fontWeight(.semibold)

                    AmountText(
                        amount: transaction.amount,
                        type: transaction.type,
                        font: .system(size: 32, weight: .bold)
                    )
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .listRowBackground(Color.clear)
            }

            // Details
            Section("Detalles") {
                detailRow(icon: "arrow.up.arrow.down", title: "Tipo", value: transaction.type.rawValue)

                if let category = transaction.category {
                    HStack {
                        Image(systemName: "tag.fill")
                            .foregroundStyle(.secondary)
                            .frame(width: 24)
                        Text("Categoria")
                            .foregroundStyle(.secondary)
                        Spacer()
                        CategoryBadge(category: category)
                    }
                }

                if let wallet = transaction.wallet {
                    detailRow(icon: "wallet.pass.fill", title: "Billetera", value: wallet.name)
                }

                detailRow(icon: "calendar", title: "Fecha", value: DateHelper.shortDateFormatter.string(from: transaction.date))

                if !transaction.note.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: "note.text")
                                .foregroundStyle(.secondary)
                                .frame(width: 24)
                            Text("Nota")
                                .foregroundStyle(.secondary)
                        }
                        Text(transaction.note)
                            .font(.subheadline)
                            .padding(.leading, 32)
                    }
                }
            }

            // Delete
            Section {
                Button(role: .destructive) {
                    showingDeleteAlert = true
                } label: {
                    HStack {
                        Spacer()
                        Label("Eliminar Transaccion", systemImage: "trash")
                        Spacer()
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Editar") {
                    showingEditTransaction = true
                }
            }
        }
        .sheet(isPresented: $showingEditTransaction) {
            AddTransactionView(transactionToEdit: transaction)
        }
        .alert("Eliminar Transaccion", isPresented: $showingDeleteAlert) {
            Button("Cancelar", role: .cancel) {}
            Button("Eliminar", role: .destructive) {
                modelContext.delete(transaction)
                try? modelContext.save()
                dismiss()
            }
        } message: {
            Text("Esta accion no se puede deshacer.")
        }
    }

    private func detailRow(icon: String, title: String, value: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
                .frame(width: 24)
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
    }
}
