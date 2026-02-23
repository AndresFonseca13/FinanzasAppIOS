import SwiftUI
import SwiftData

struct SavingGoalsListView: View {
    @Query private var allGoals: [SavingGoal]
    @State private var showingAdd = false

    private var activeGoals: [SavingGoal] {
        allGoals
            .filter { !$0.isGoalReached }
            .sorted {
                // Primero las que tienen deadline más próximo
                switch ($0.deadline, $1.deadline) {
                case let (a?, b?): return a < b
                case (.some, .none): return true
                case (.none, .some): return false
                default: return $0.name < $1.name
                }
            }
    }

    private var completedGoals: [SavingGoal] {
        allGoals.filter { $0.isGoalReached }
    }

    private var totalSaved: Double {
        allGoals.reduce(0) { $0 + $1.currentAmount }
    }

    private var totalTarget: Double {
        allGoals.reduce(0) { $0 + $1.targetAmount }
    }

    var body: some View {
        Group {
            if allGoals.isEmpty {
                EmptyStateView(
                    icon: "flag.fill",
                    title: "Sin metas de ahorro",
                    message: "Crea tu primera meta para empezar a ahorrar con un objetivo claro.",
                    actionTitle: "Crear meta",
                    action: { showingAdd = true }
                )
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        // Summary header
                        if !allGoals.isEmpty {
                            summaryCard
                        }

                        // Active goals
                        if !activeGoals.isEmpty {
                            sectionTitle("En progreso")
                            ForEach(activeGoals) { goal in
                                NavigationLink(destination: SavingGoalDetailView(goal: goal)) {
                                    goalCard(goal)
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal)
                            }
                        }

                        // Completed goals
                        if !completedGoals.isEmpty {
                            sectionTitle("Cumplidas")
                            ForEach(completedGoals) { goal in
                                NavigationLink(destination: SavingGoalDetailView(goal: goal)) {
                                    goalCard(goal)
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal)
                            }
                        }
                    }
                    .padding(.vertical)
                }
                .background(Color(.systemGroupedBackground))
            }
        }
        .navigationTitle("Metas de Ahorro")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingAdd = true } label: {
                    Image(systemName: "plus.circle.fill")
                }
            }
        }
        .sheet(isPresented: $showingAdd) {
            AddSavingGoalView()
        }
    }

    // MARK: - Summary card

    private var summaryCard: some View {
        VStack(spacing: 14) {
            HStack {
                Text("\(allGoals.count) meta\(allGoals.count == 1 ? "" : "s")")
                    .font(.headline)
                Spacer()
                Text("\(completedGoals.count) cumplida\(completedGoals.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(AppTheme.successGreen)
            }

            HStack(spacing: 0) {
                summaryColumn(title: "Ahorrado", value: CurrencyFormatter.format(totalSaved), color: AppTheme.successGreen)
                Divider().frame(height: 40)
                summaryColumn(title: "Objetivo total", value: CurrencyFormatter.format(totalTarget))
                Divider().frame(height: 40)
                let pct = totalTarget > 0 ? Int((totalSaved / totalTarget) * 100) : 0
                summaryColumn(title: "Progreso global", value: "\(pct)%", color: AppTheme.accentBlue)
            }

            if totalTarget > 0 {
                ProgressView(value: min(totalSaved / totalTarget, 1.0))
                    .tint(AppTheme.accentBlue)
                    .scaleEffect(x: 1, y: 1.5)
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        .padding(.horizontal)
    }

    private func summaryColumn(title: String, value: String, color: Color = .primary) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(color)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Goal card

    private func goalCard(_ goal: SavingGoal) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: goal.icon)
                        .font(.system(size: 20))
                        .frame(width: 48, height: 48)
                        .background(goal.color.opacity(0.15))
                        .foregroundStyle(goal.color)
                        .clipShape(Circle())

                    if goal.isGoalReached {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption)
                            .foregroundStyle(AppTheme.successGreen)
                            .background(Color(.systemBackground).clipShape(Circle()))
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(goal.name)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)

                    Text("\(CurrencyFormatter.format(goal.currentAmount)) / \(CurrencyFormatter.format(goal.targetAmount))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(Int(goal.progress * 100))%")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(goal.isGoalReached ? AppTheme.successGreen : goal.color)

                    if let days = goal.daysRemaining {
                        Text(days < 0 ? "Vencida"
                             : days == 0 ? "Hoy"
                             : "\(days)d")
                            .font(.caption2)
                            .foregroundStyle(days <= 0 ? AppTheme.dangerRed : .secondary)
                    }
                }
            }

            ProgressView(value: goal.progress)
                .tint(goal.isGoalReached ? AppTheme.successGreen : goal.color)
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private func sectionTitle(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.headline)
                .padding(.horizontal)
            Spacer()
        }
    }
}
