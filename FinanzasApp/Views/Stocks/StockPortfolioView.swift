import SwiftUI
import SwiftData

struct StockPortfolioView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.stockPriceService) private var priceService
    @Query(sort: \StockPosition.symbol) private var positions: [StockPosition]
    @State private var viewModel = StockViewModel()
    @State private var showingAddStock = false
    @Environment(\.colorScheme) private var colorScheme

    private var rowText: Color { colorScheme == .dark ? .white : .primary }
    private var rowSubtext: Color { colorScheme == .dark ? .white.opacity(0.65) : .secondary }
    private var rowDimtext: Color { colorScheme == .dark ? .white.opacity(0.45) : .secondary }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    portfolioSummary

                    if positions.isEmpty {
                        EmptyStateView(
                            icon: "chart.line.uptrend.xyaxis",
                            title: "Sin inversiones",
                            message: "Agrega tu primera posicion de acciones para comenzar a hacer seguimiento",
                            actionTitle: "Agregar accion",
                            action: { showingAddStock = true }
                        )
                        .frame(height: 250)
                    } else {
                        positionsList
                    }
                }
                .padding(.vertical)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Inversiones")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddStock = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showingAddStock) {
                AddStockView()
            }
            .task {
                await priceService.fetchAll(positions: positions, context: modelContext)
            }
        }
    }

    // MARK: - Portfolio Summary

    private var portfolioSummary: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Valor del portafolio")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.55))

            Text(CurrencyFormatter.formatUSD(viewModel.totalCurrentValue(positions)))
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            let pl = viewModel.totalProfitLoss(positions)
            let plPct = viewModel.totalProfitLossPercentage(positions)
            HStack(spacing: 6) {
                Image(systemName: pl >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption)
                Text(CurrencyFormatter.formatUSD(abs(pl)))
                Text(String(format: "(%.1f%%)", plPct))
                    .fontWeight(.bold)
            }
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundStyle(pl >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)

            Rectangle()
                .fill(.white.opacity(0.08))
                .frame(height: 1)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Invertido")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.55))
                    Text(CurrencyFormatter.formatUSD(viewModel.totalInvested(positions)))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Posiciones")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.55))
                    Text("\(positions.count)")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                }
            }

            HStack(spacing: 6) {
                if priceService.isLoading {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(.white.opacity(0.55))
                    Text("Actualizando precios...")
                } else {
                    Image(systemName: "clock")
                    Text(priceService.lastUpdatedText)
                    Spacer()
                    Button {
                        Task { await priceService.fetchAll(positions: positions, context: modelContext) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background {
            if colorScheme == .dark {
                Color(hex: "#131720")
            } else {
                AppTheme.gradientPrimary
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .padding(.horizontal)
    }

    // MARK: - Positions List

    private var positionsList: some View {
        LazyVStack(spacing: 12) {
            ForEach(positions) { position in
                NavigationLink(destination: StockDetailView(position: position)) {
                    stockRow(position)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal)
    }

    private func stockRow(_ position: StockPosition) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                logoView(for: position)

                VStack(alignment: .leading, spacing: 2) {
                    Text(position.symbol)
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(rowText)
                    Text(position.companyName)
                        .font(.caption)
                        .foregroundStyle(rowSubtext)
                        .lineLimit(1)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(CurrencyFormatter.formatUSD(position.currentValue))
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(rowText)
                    HStack(spacing: 3) {
                        Image(systemName: position.profitLoss >= 0 ? "arrow.up.right" : "arrow.down.right")
                            .font(.caption2)
                        Text(String(format: "%.1f%%", position.profitLossPercentage))
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(position.profitLoss >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
                }
            }

            HStack {
                Text(String(format: "%.4g acciones", position.shares))
                    .font(.caption2)
                    .foregroundStyle(rowDimtext)
                Spacer()
                Text("Inv. \(CurrencyFormatter.formatUSD(position.totalInvested))")
                    .font(.caption2)
                    .foregroundStyle(rowDimtext)
            }
        }
        .padding(16)
        .background(colorScheme == .dark ? Color(hex: "#131720") : AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.06), radius: 6, y: 2)
    }

    // MARK: - Logo helpers

    @ViewBuilder
    private func logoView(for position: StockPosition) -> some View {
        // 1. Try FMP (symbol-based, no API key needed)
        if let fmpURL = URL(string: "https://financialmodelingprep.com/image-stock/\(position.symbol).png") {
            AsyncImage(url: fmpURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFit()
                        .frame(width: 38, height: 38)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                case .failure:
                    // 2. Fallback to Clearbit if domain available
                    clearbitLogoOrBadge(for: position)
                default:
                    symbolBadge(for: position)
                }
            }
            .frame(width: 38, height: 38)
        } else {
            symbolBadge(for: position)
        }
    }

    @ViewBuilder
    private func clearbitLogoOrBadge(for position: StockPosition) -> some View {
        if !position.logoDomain.isEmpty,
           let url = URL(string: "https://logo.clearbit.com/\(position.logoDomain)") {
            AsyncImage(url: url) { phase in
                if case .success(let image) = phase {
                    image
                        .resizable()
                        .scaledToFit()
                        .frame(width: 38, height: 38)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    // 3. Final fallback: symbol badge
                    symbolBadge(for: position)
                }
            }
            .frame(width: 38, height: 38)
        } else {
            symbolBadge(for: position)
        }
    }

    private func symbolBadge(for position: StockPosition) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(AppTheme.accentBlue.opacity(0.2))
                .frame(width: 38, height: 38)
            Text(String(position.symbol.prefix(4)))
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(AppTheme.accentBlue)
        }
    }
}
