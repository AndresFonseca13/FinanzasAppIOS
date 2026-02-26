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
    @State private var showingAIAssistant = false
    @State private var selectedDay: String? = nil
    @Binding var selectedTab: Int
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
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showingAIAssistant = true } label: {
                        Image(systemName: "sparkles")
                            .font(.title3)
                            .foregroundStyle(AppTheme.accentBlue)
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
            .sheet(isPresented: $showingAIAssistant) {
                AIAssistantView(isPresented: $showingAIAssistant)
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

    // MARK: - Dashboard Card Theme Helpers

    private var dcBg:     Color { colorScheme == .dark ? Color(hex: "#0D1117") : AppTheme.cardBackground }
    private var dcTitle:  Color { colorScheme == .dark ? .white                : .primary }
    private var dcSub:    Color { colorScheme == .dark ? .white.opacity(0.45)  : .secondary }
    private var dcDim:    Color { colorScheme == .dark ? .white.opacity(0.30)  : .secondary }
    private var dcBadge:  Color { colorScheme == .dark ? .white.opacity(0.38)  : AppTheme.accentBlue.opacity(0.70) }
    private var dcSep:    Color { colorScheme == .dark ? .white.opacity(0.06)  : Color(.separator).opacity(0.5) }
    private var dcChipBg: Color { colorScheme == .dark ? .white.opacity(0.05)  : Color(.secondarySystemBackground) }
    private var dcShadow: Color { colorScheme == .dark ? .black.opacity(0.32)  : .black.opacity(0.07) }
    private var dcPillFg: Color { colorScheme == .dark ? .white.opacity(0.50)  : AppTheme.accentBlue }
    private var dcPillBg: Color { colorScheme == .dark ? .white.opacity(0.08)  : AppTheme.accentBlue.opacity(0.08) }

    // MARK: - Recent Transactions

    private var recentTransactionsSection: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MOVIMIENTOS")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(dcBadge)
                        .kerning(1.5)
                    Text("Recientes")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(dcTitle)
                }
                Spacer()
                Button { selectedTab = 1 } label: {
                    HStack(spacing: 4) {
                        Text("Ver todo")
                            .font(.caption)
                            .fontWeight(.semibold)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(dcPillFg)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(dcPillBg)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 14)

            let recent = viewModel.recentTransactions(transactions)
            if recent.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(dcDim)
                    Text("Sin transacciones recientes")
                        .font(.subheadline)
                        .foregroundStyle(dcSub)
                    Button { showingAddTransaction = true } label: {
                        Text("Agregar movimiento")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(AppTheme.accentBlue)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                ForEach(recent) { transaction in
                    VStack(spacing: 0) {
                        NavigationLink(destination: TransactionDetailView(transaction: transaction)) {
                            dashboardTransactionRow(transaction)
                        }
                        .buttonStyle(.plain)
                        Rectangle()
                            .fill(dcSep)
                            .frame(height: 0.5)
                            .padding(.leading, 66)
                    }
                }
                .padding(.bottom, 6)
            }
        }
        .background(dcBg)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: dcShadow, radius: 16, y: 6)
    }

    private func dashboardTransactionRow(_ transaction: Transaction) -> some View {
        let isGain   = transaction.type == .ingreso
        let catColor = transaction.category?.color ?? AppTheme.accentBlue
        let catIcon  = transaction.category?.icon  ?? "creditcard.fill"
        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11)
                    .fill(catColor.opacity(0.16))
                    .frame(width: 42, height: 42)
                Image(systemName: catIcon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(catColor)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(transaction.descriptionText)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(dcTitle)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    if let cat = transaction.category {
                        Circle()
                            .fill(catColor)
                            .frame(width: 5, height: 5)
                        Text(cat.name)
                            .font(.caption)
                            .foregroundStyle(dcSub)
                    }
                    if let wallet = transaction.wallet {
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(dcDim)
                        Text(wallet.name)
                            .font(.caption)
                            .foregroundStyle(dcDim)
                    }
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(isGain ? "+" : "−")\(CurrencyFormatter.format(transaction.amount))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(isGain ? AppTheme.successGreen : AppTheme.dangerRed)
                Text(DateHelper.dayMonthFormatter.string(from: transaction.date))
                    .font(.caption2)
                    .foregroundStyle(dcDim)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
    }

    // MARK: - Stock Summary

    private var stockSummarySection: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("PORTAFOLIO")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(dcBadge)
                        .kerning(1.5)
                    Text("Inversiones")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(dcTitle)
                }
                Spacer()
                if priceService.isLoading {
                    ProgressView()
                        .tint(dcSub)
                        .controlSize(.small)
                } else {
                    Button {
                        Task { await priceService.fetchAll(positions: stocks, context: modelContext) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(dcSub)
                            .padding(8)
                            .background(dcPillBg)
                            .clipShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 14)

            if stocks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 30))
                        .foregroundStyle(dcDim)
                    Text("Sin inversiones registradas")
                        .font(.subheadline)
                        .foregroundStyle(dcSub)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                let invested = stocks.reduce(0.0) { $0 + $1.totalInvested }
                let current  = stocks.reduce(0.0) { $0 + $1.currentValue }
                let pl       = current - invested
                let plPct    = invested > 0 ? (pl / invested) * 100 : 0
                let isProfit = pl >= 0

                // Big P&L hero number
                VStack(spacing: 4) {
                    Text(String(format: "%@%.2f%%", isProfit ? "+" : "", plPct))
                        .font(.system(size: 46, weight: .black, design: .rounded))
                        .foregroundStyle(isProfit ? AppTheme.successGreen : AppTheme.dangerRed)
                    Text(String(format: "%@%@", isProfit ? "+" : "−",
                                CurrencyFormatter.formatUSD(abs(pl))))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(
                            (isProfit ? AppTheme.successGreen : AppTheme.dangerRed).opacity(0.62)
                        )
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
                .padding(.bottom, 16)

                // Metric chips row
                HStack(spacing: 0) {
                    stockMetricChip(label: "Invertido",
                                    value: CurrencyFormatter.formatUSD(invested))
                    Rectangle()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color(.separator))
                        .frame(width: 0.5, height: 34)
                    stockMetricChip(label: "Actual",
                                    value: CurrencyFormatter.formatUSD(current))
                    Rectangle()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color(.separator))
                        .frame(width: 0.5, height: 34)
                    stockMetricChip(label: "Posiciones", value: "\(stocks.count)")
                }
                .background(dcChipBg)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 16)

                // Top positions (up to 3)
                let topPositions = Array(stocks
                    .sorted { abs($0.currentValue - $0.totalInvested) >
                              abs($1.currentValue - $1.totalInvested) }
                    .prefix(3))

                VStack(spacing: 0) {
                    ForEach(topPositions.indices, id: \.self) { idx in
                        stockMiniRow(topPositions[idx])
                        if idx < topPositions.count - 1 {
                            Rectangle()
                                .fill(dcSep)
                                .frame(height: 0.5)
                                .padding(.leading, 52)
                        }
                    }
                }
                .padding(.top, 12)

                // Last updated footer
                Text("Actualizado: \(priceService.lastUpdatedText)")
                    .font(.caption2)
                    .foregroundStyle(dcDim)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
            }
        }
        .background(dcBg)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: dcShadow, radius: 16, y: 6)
    }

    private func stockMetricChip(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(dcTitle)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(dcDim)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private func stockMiniRow(_ pos: StockPosition) -> some View {
        let pl     = pos.currentValue - pos.totalInvested
        let plPct  = pos.totalInvested > 0 ? (pl / pos.totalInvested) * 100 : 0
        let isGain = pl >= 0
        return HStack(spacing: 10) {
            AsyncImage(url: URL(string: "https://financialmodelingprep.com/image-stock/\(pos.symbol).png")) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7)
                            .fill(AppTheme.accentBlue.opacity(0.18))
                        Text(String(pos.symbol.prefix(3)))
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(AppTheme.accentBlue)
                    }
                }
            }
            .frame(width: 28, height: 28)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            Text(pos.companyName)
                .font(.caption)
                .foregroundStyle(dcSub)
                .lineLimit(1)
            Spacer()
            Text(String(format: "%@%.1f%%", isGain ? "+" : "", plPct))
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(isGain ? AppTheme.successGreen : AppTheme.dangerRed)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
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
