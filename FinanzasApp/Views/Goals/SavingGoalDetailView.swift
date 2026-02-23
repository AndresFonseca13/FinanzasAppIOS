import SwiftUI
import SwiftData

struct SavingGoalDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let goal: SavingGoal

    @State private var showingDeposit = false
    @State private var showingEdit = false
    @State private var showingDeleteAlert = false

    private var progressColor: Color {
        goal.isGoalReached ? AppTheme.successGreen : AppTheme.accentBlue
    }

    private var sortedDeposits: [SavingDeposit] {
        (goal.deposits ?? []).sorted { $0.date > $1.date }
    }

    var body: some View {
        List {
            // Progress header
            Section {
                progressHeader
            }

            // Abonar button
            if !goal.isGoalReached {
                Section {
                    Button {
                        showingDeposit = true
                    } label: {
                        HStack {
                            Spacer()
                            Label("Abonar a esta meta", systemImage: "plus.circle.fill")
                                .fontWeight(.semibold)
                                .foregroundStyle(goal.color)
                            Spacer()
                        }
                    }
                }
            }

            // Deposit history
            if sortedDeposits.isEmpty {
                Section("Abonos") {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(systemName: "tray")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                            Text("Sin abonos aún")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 12)
                        Spacer()
                    }
                }
            } else {
                Section("Abonos (\(sortedDeposits.count))") {
                    ForEach(sortedDeposits) { deposit in
                        depositRow(deposit)
                    }
                    .onDelete { indexSet in
                        for i in indexSet {
                            modelContext.delete(sortedDeposits[i])
                        }
                        try? modelContext.save()
                    }
                }
            }

            // Delete goal
            Section {
                Button(role: .destructive) {
                    showingDeleteAlert = true
                } label: {
                    HStack {
                        Spacer()
                        Label("Eliminar meta", systemImage: "trash")
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle(goal.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingEdit = true
                } label: {
                    Image(systemName: "pencil.circle.fill")
                }
            }
        }
        .sheet(isPresented: $showingDeposit) {
            AddDepositView(goal: goal)
        }
        .sheet(isPresented: $showingEdit) {
            AddSavingGoalView(goalToEdit: goal)
        }
        .alert("Eliminar meta", isPresented: $showingDeleteAlert) {
            Button("Cancelar", role: .cancel) {}
            Button("Eliminar", role: .destructive) {
                modelContext.delete(goal)
                try? modelContext.save()
                dismiss()
            }
        } message: {
            Text("Se eliminarán la meta y todos sus abonos. Esta acción no se puede deshacer.")
        }
    }

    // MARK: - Progress header

    private var progressHeader: some View {
        VStack(spacing: 16) {
            // Icon + completion badge
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: goal.icon)
                    .font(.system(size: 36))
                    .frame(width: 72, height: 72)
                    .background(goal.color.opacity(0.15))
                    .foregroundStyle(goal.color)
                    .clipShape(Circle())

                if goal.isGoalReached {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(AppTheme.successGreen)
                        .background(Color(.systemBackground).clipShape(Circle()))
                }
            }

            if goal.isGoalReached {
                Text("¡Meta cumplida!")
                    .font(.headline)
                    .foregroundStyle(AppTheme.successGreen)
            }

            // Amounts
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(CurrencyFormatter.format(goal.currentAmount))
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(progressColor)
                Text("/ \(CurrencyFormatter.format(goal.targetAmount))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            // Progress bar
            VStack(spacing: 6) {
                ProgressView(value: goal.progress)
                    .tint(progressColor)
                    .scaleEffect(x: 1, y: 1.8)

                HStack {
                    Text("\(Int(goal.progress * 100))% completado")
                        .font(.caption)
                        .foregroundStyle(progressColor)
                        .fontWeight(.semibold)
                    Spacer()
                    deadlineLabel
                }
            }

            // Remaining amount
            if !goal.isGoalReached {
                Text("Faltan \(CurrencyFormatter.format(goal.remainingAmount))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .listRowBackground(Color.clear)
    }

    @ViewBuilder
    private var deadlineLabel: some View {
        if let days = goal.daysRemaining {
            if days < 0 {
                Text("Vencida")
                    .font(.caption)
                    .foregroundStyle(AppTheme.dangerRed)
            } else if days == 0 {
                Text("Vence hoy")
                    .font(.caption)
                    .foregroundStyle(AppTheme.warningOrange)
            } else {
                Text("\(days) días restantes")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Deposit row

    private func depositRow(_ deposit: SavingDeposit) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(DateHelper.shortDateFormatter.string(from: deposit.date))
                    .font(.subheadline)
                    .fontWeight(.medium)
                if !deposit.note.isEmpty {
                    Text(deposit.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text("+\(CurrencyFormatter.format(deposit.amount))")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(AppTheme.successGreen)
        }
    }
}
