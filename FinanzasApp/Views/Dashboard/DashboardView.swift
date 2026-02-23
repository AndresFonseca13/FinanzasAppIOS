import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.stockPriceService) private var priceService
    @Query private var transactions: [Transaction]
    @Query(filter: #Predicate<Wallet> { $0.isActive }) private var wallets: [Wallet]
    @Query private var stocks: [StockPosition]
    @State private var viewModel = DashboardViewModel()
    @State private var showingAddTransaction = false
    @State private var showingSettings = false
    private let refreshTimer = Timer.publish(every: 600, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    balanceTotalSection
                    monthlySummarySection
                    miniChartSection
                    recentTransactionsSection
                    stockSummarySection
                    chartsAccessSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showingSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddTransaction = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showingAddTransaction) {
                AddTransactionView()
            }
            .sheet(isPresented: $showingSettings) {
                NotificationSettingsView()
            }
            .task {
                await priceService.fetchAll(positions: stocks, context: modelContext)
            }
            .onReceive(refreshTimer) { _ in
                Task {
                    await priceService.fetchAll(positions: stocks, context: modelContext)
                }
            }
        }
    }

    // MARK: - Balance Total
    private var walletBalance: Double {
        wallets.reduce(0) { $0 + $1.balance }
    }

    private var investmentValueUSD: Double {
        stocks.reduce(0) { $0 + $1.currentValue }
    }

    private var investmentValueCOP: Double {
        investmentValueUSD * priceService.exchangeRate
    }

    private var totalPatrimonio: Double {
        walletBalance + investmentValueCOP
    }

    private var balanceTotalSection: some View {
        VStack(spacing: 8) {
            Text("Patrimonio Total")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
            Text(CurrencyFormatter.format(totalPatrimonio))
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)

            VStack(spacing: 4) {
                Text("\(CurrencyFormatter.format(walletBalance)) en billeteras")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                if !stocks.isEmpty {
                    Text("\(CurrencyFormatter.format(investmentValueCOP)) en inversiones (\(CurrencyFormatter.formatUSD(investmentValueUSD)))")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                    Text("1 USD = \(String(format: "%.0f", priceService.exchangeRate)) COP")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(AppTheme.gradientPrimary)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Monthly Summary
    private var monthlySummarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Resumen del Mes")
                .font(.headline)

            HStack(spacing: 12) {
                SummaryCardView(
                    title: "Ingresos",
                    amount: viewModel.monthlyIncome(transactions),
                    icon: "arrow.down.circle.fill",
                    gradient: AppTheme.gradientGreen
                )
                SummaryCardView(
                    title: "Gastos",
                    amount: viewModel.monthlyExpenses(transactions),
                    icon: "arrow.up.circle.fill",
                    gradient: AppTheme.gradientRed
                )
            }

            let balance = viewModel.monthlyBalance(transactions)
            HStack {
                Text("Balance del mes:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(CurrencyFormatter.format(balance))
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(balance >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: - Mini Chart
    private var miniChartSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ingresos vs Gastos")
                .font(.headline)

            let data = viewModel.monthlyData(transactions)

            if data.isEmpty {
                Text("Sin datos para mostrar")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
            } else {
                Chart {
                    ForEach(data, id: \.month) { item in
                        BarMark(
                            x: .value("Mes", item.month),
                            y: .value("Monto", item.income)
                        )
                        .foregroundStyle(AppTheme.successGreen)
                        .position(by: .value("Tipo", "Ingreso"))

                        BarMark(
                            x: .value("Mes", item.month),
                            y: .value("Monto", item.expenses)
                        )
                        .foregroundStyle(AppTheme.dangerRed)
                        .position(by: .value("Tipo", "Gasto"))
                    }
                }
                .chartLegend(.hidden)
                .frame(height: 160)
                .padding(.vertical, 4)
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    // MARK: - Recent Transactions
    private var recentTransactionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Ultimas Transacciones")
                    .font(.headline)
                Spacer()
                NavigationLink("Ver todas") {
                    TransactionListView()
                }
                .font(.caption)
            }

            let recent = viewModel.recentTransactions(transactions)
            if recent.isEmpty {
                EmptyStateView(
                    icon: "tray",
                    title: "Sin transacciones",
                    message: "Agrega tu primera transaccion para comenzar",
                    actionTitle: "Agregar",
                    action: { showingAddTransaction = true }
                )
                .frame(height: 150)
            } else {
                ForEach(recent) { transaction in
                    TransactionRowView(transaction: transaction)
                }
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    // MARK: - Stock Summary
    private var stockSummarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Portafolio de Inversiones")
                    .font(.headline)
                Spacer()
                if priceService.isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Button {
                        Task {
                            await priceService.fetchAll(positions: stocks, context: modelContext)
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if stocks.isEmpty {
                HStack {
                    Spacer()
                    Text("Sin inversiones registradas")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding()
            } else {
                let invested = stocks.reduce(0.0) { $0 + $1.totalInvested }
                let current = stocks.reduce(0.0) { $0 + $1.currentValue }
                let pl = current - invested
                let plPct = invested > 0 ? (pl / invested) * 100 : 0

                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Invertido")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(CurrencyFormatter.formatUSD(invested))
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Valor Actual")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(CurrencyFormatter.formatUSD(current))
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Ganancia")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%@%.1f%%", pl >= 0 ? "+" : "", plPct))
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(pl >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
                    }
                }

                Text("Actualizado: \(priceService.lastUpdatedText)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    // MARK: - Charts Access
    private var chartsAccessSection: some View {
        NavigationLink {
            ChartsTabView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.title2)
                    .foregroundStyle(AppTheme.accentBlue)
                    .frame(width: 44, height: 44)
                    .background(AppTheme.accentBlue.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Ver Graficos")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text("Analisis detallado de tus finanzas")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .background(AppTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Transaction Row (used in dashboard)
struct TransactionRowView: View {
    let transaction: Transaction

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: transaction.category?.icon ?? "questionmark.circle")
                .font(.title3)
                .foregroundStyle(transaction.category?.color ?? .secondary)
                .frame(width: 36, height: 36)
                .background((transaction.category?.color ?? .secondary).opacity(0.1))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.descriptionText)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    if let cat = transaction.category {
                        Text(cat.name)
                    }
                    if let wallet = transaction.wallet {
                        Text("· \(wallet.name)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                AmountText(amount: transaction.amount, type: transaction.type, font: .subheadline)
                Text(DateHelper.dayMonthFormatter.string(from: transaction.date))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
