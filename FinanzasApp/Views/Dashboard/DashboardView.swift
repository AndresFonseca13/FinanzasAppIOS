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
    @State private var selectedDay: String? = nil
    @Environment(\.colorScheme) private var colorScheme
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
            .navigationBarTitleDisplayMode(.inline)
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
        VStack(alignment: .leading, spacing: 16) {
            // Título
            Text("Patrimonio Total")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.55))

            // Monto principal
            Text(CurrencyFormatter.format(totalPatrimonio))
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            // Desglose
            HStack(spacing: 20) {
                // Billeteras
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(hex: "#4C6EF5").opacity(0.18))
                            .frame(width: 36, height: 36)
                        Image(systemName: "banknote")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Color(hex: "#7C9FFF"))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Billeteras")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.55))
                        Text(CurrencyFormatter.format(walletBalance))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }

                // Inversiones
                if !stocks.isEmpty {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color(hex: "#9B59B6").opacity(0.18))
                                .frame(width: 36, height: 36)
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Color(hex: "#C39BD3"))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Inversiones")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.55))
                            Text(CurrencyFormatter.format(investmentValueCOP))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }
                }
            }

        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background {
            if colorScheme == .dark {
                Color(hex: "#131720")
            } else {
                AppTheme.gradientPrimary
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    // MARK: - Monthly Summary
    private var monthlySummarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                SummaryCardView(
                    title: "Ingresos",
                    amount: viewModel.monthlyIncome(transactions),
                    icon: "arrow.up.right",
                    color: Color(hex: "#00885d")
                )
                SummaryCardView(
                    title: "Gastos",
                    amount: viewModel.monthlyExpenses(transactions),
                    icon: "arrow.down.right",
                    color: Color(hex: "#d20038")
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

    // MARK: - Weekly Chart
    private var miniChartSection: some View {
        let weekData = viewModel.weeklyData(transactions)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 6) {
                Image(systemName: "clock")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Text("Últimos 7 días")
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            weeklyChartView(weekData)
        }
        .padding(20)
        .background {
            if colorScheme == .dark {
                Color(hex: "#131720")
            } else {
                AppTheme.gradientPrimary
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func weeklyChartView(
        _ data: [(day: String, income: Double, expenses: Double)]
    ) -> some View {
        let incomeColor = Color(hex: "#2ECC71")
        let expenseColor = Color(hex: "#E74C3C")
        let maxVal = data.reduce(0.0) { max($0, max($1.income, $1.expenses)) }
        let yMax: Double = max(maxVal * 1.15, 100)
        return Chart {
            // Línea de ingresos
            ForEach(data, id: \.day) { item in
                LineMark(x: .value("Día", item.day), y: .value("Ingresos", item.income),
                         series: .value("Serie", "Ingresos"))
                    .foregroundStyle(incomeColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                    .interpolationMethod(.catmullRom)
            }
            // Puntos de ingresos
            ForEach(data, id: \.day) { item in
                PointMark(x: .value("Día", item.day), y: .value("Ingresos", item.income))
                    .foregroundStyle(incomeColor)
                    .symbolSize(item.income > 0 ? 30 : 0)
            }
            // Línea de gastos
            ForEach(data, id: \.day) { item in
                LineMark(x: .value("Día", item.day), y: .value("Gastos", item.expenses),
                         series: .value("Serie", "Gastos"))
                    .foregroundStyle(expenseColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                    .interpolationMethod(.catmullRom)
            }
            // Puntos de gastos
            ForEach(data, id: \.day) { item in
                PointMark(x: .value("Día", item.day), y: .value("Gastos", item.expenses))
                    .foregroundStyle(expenseColor)
                    .symbolSize(item.expenses > 0 ? 30 : 0)
            }
            if let day = selectedDay, let item = data.first(where: { $0.day == day }) {
                RuleMark(x: .value("Día", day))
                    .foregroundStyle(.white.opacity(0.3))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, spacing: 4,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        weeklyTooltip(day: day, income: item.income, expenses: item.expenses)
                    }
                PointMark(x: .value("Día", day), y: .value("Ingresos", item.income))
                    .foregroundStyle(incomeColor)
                    .symbolSize(80)
                    .annotation(position: .overlay) {
                        Circle().stroke(.white, lineWidth: 2).frame(width: 10, height: 10)
                    }
                PointMark(x: .value("Día", day), y: .value("Gastos", item.expenses))
                    .foregroundStyle(expenseColor)
                    .symbolSize(80)
                    .annotation(position: .overlay) {
                        Circle().stroke(.white, lineWidth: 2).frame(width: 10, height: 10)
                    }
            }
        }
        .chartLegend(.hidden)
        .chartXSelection(value: $selectedDay)
        .chartYScale(domain: 0.0...yMax)
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel().foregroundStyle(.white.opacity(0.6)).font(.caption2)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4]))
                    .foregroundStyle(.white.opacity(0.15))
                AxisValueLabel().foregroundStyle(.white.opacity(0.6)).font(.caption2)
            }
        }
        .frame(height: 200)
    }

    private func weeklyTooltip(day: String, income: Double, expenses: Double) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(day)
                .font(.caption).fontWeight(.semibold)
                .foregroundStyle(colorScheme == .dark ? Color.white : Color.primary)
            Text("ingresos : \(CurrencyFormatter.format(income))")
                .font(.caption).foregroundStyle(Color(hex: "#2ECC71"))
            Text("gastos : \(CurrencyFormatter.format(expenses))")
                .font(.caption).foregroundStyle(Color(hex: "#E74C3C"))
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(colorScheme == .dark ? Color(hex: "#1E2235") : Color(.systemBackground))
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.4 : 0.12), radius: 8)
        )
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
