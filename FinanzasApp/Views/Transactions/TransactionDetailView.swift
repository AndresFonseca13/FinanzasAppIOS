import SwiftUI
import SwiftData

struct TransactionDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let transaction: Transaction

    @State private var showingDeleteAlert     = false
    @State private var showingEditTransaction = false

    private var isGain: Bool     { transaction.type == .ingreso }
    private var typeColor: Color { isGain ? AppTheme.successGreen : AppTheme.dangerRed }
    private var catColor:  Color { transaction.category?.color ?? AppTheme.accentBlue }
    private var catIcon:   String { transaction.category?.icon ?? "creditcard.fill" }
    private var amtSign:   String { isGain ? "+" : "−" }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                heroCard
                detailsCard
                if !transaction.note.isEmpty { noteCard }
                deleteButton
                Spacer(minLength: 32)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Editar") { showingEditTransaction = true }
                    .fontWeight(.semibold)
            }
        }
        .sheet(isPresented: $showingEditTransaction) {
            AddTransactionView(transactionToEdit: transaction)
        }
        .alert("Eliminar movimiento", isPresented: $showingDeleteAlert) {
            Button("Cancelar", role: .cancel) {}
            Button("Eliminar", role: .destructive) {
                modelContext.delete(transaction)
                try? modelContext.save()
                dismiss()
            }
        } message: {
            Text("Esta acción no se puede deshacer.")
        }
    }

    // MARK: - Hero card

    private var heroCard: some View {
        VStack(spacing: 0) {
            // Gradient band — icon + description + category chip
            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.16))
                        .frame(width: 82, height: 82)
                    Image(systemName: catIcon)
                        .font(.system(size: 30, weight: .medium))
                        .foregroundStyle(.white)
                }

                VStack(spacing: 8) {
                    Text(transaction.descriptionText)
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)

                    if let cat = transaction.category {
                        HStack(spacing: 5) {
                            Image(systemName: cat.icon)
                                .font(.caption.bold())
                            Text(cat.name)
                                .font(.caption)
                                .fontWeight(.semibold)
                        }
                        .foregroundStyle(.white.opacity(0.88))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.16))
                        .clipShape(Capsule())
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 34)
            .padding(.bottom, 30)
            .background(isGain ? AppTheme.gradientGreen : AppTheme.gradientRed)

            // White band — amount
            VStack(spacing: 4) {
                Text("\(amtSign)\(CurrencyFormatter.format(transaction.amount))")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(typeColor)
                Text(isGain ? "Ingreso" : "Gasto")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .background(AppTheme.cardBackground)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: colorScheme == .dark ? .clear : typeColor.opacity(0.20), radius: 14, y: 5)
    }

    // MARK: - Details card

    private var detailsCard: some View {
        VStack(spacing: 0) {
            detailRow(
                icon: "calendar",
                iconColor: AppTheme.accentBlue,
                label: "Fecha",
                value: DateHelper.shortDateFormatter.string(from: transaction.date)
            )

            if let wallet = transaction.wallet {
                rowSeparator
                detailRow(
                    icon: wallet.icon,
                    iconColor: wallet.color,
                    label: "Billetera",
                    value: wallet.name
                )
            }

            rowSeparator
            detailRow(
                icon: isGain ? "arrow.up.circle.fill" : "arrow.down.circle.fill",
                iconColor: typeColor,
                label: "Tipo",
                value: transaction.type.rawValue
            )
        }
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    private func detailRow(icon: String, iconColor: Color, label: String, value: String) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(iconColor.opacity(0.12))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(iconColor)
            }
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private var rowSeparator: some View {
        Rectangle()
            .fill(Color(.separator).opacity(0.6))
            .frame(height: 0.5)
            .padding(.leading, 68)
    }

    // MARK: - Note card

    private var noteCard: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(Color.secondary.opacity(0.10))
                    .frame(width: 36, height: 36)
                Image(systemName: "note.text")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Nota")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Text(transaction.note)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
    }

    // MARK: - Delete button

    private var deleteButton: some View {
        Button(role: .destructive) {
            showingDeleteAlert = true
        } label: {
            Label("Eliminar movimiento", systemImage: "trash")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(AppTheme.dangerRed)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(AppTheme.dangerRed.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}
