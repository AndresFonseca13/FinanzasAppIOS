import SwiftUI
import SwiftData

struct StockPortfolioView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.stockPriceService) private var priceService
    @Query(sort: \StockPosition.symbol) private var positions: [StockPosition]
    @State private var viewModel = StockViewModel()
    @State private var showingAddStock = false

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
                .padding()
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
        VStack(spacing: 16) {
            HStack(spacing: 20) {
                VStack(spacing: 4) {
                    Text("Total Invertido")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                    Text(CurrencyFormatter.formatUSD(viewModel.totalInvested(positions)))
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.7)
                }

                VStack(spacing: 4) {
                    Text("Valor Actual")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                    Text(CurrencyFormatter.formatUSD(viewModel.totalCurrentValue(positions)))
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.7)
                }
            }

            let pl = viewModel.totalProfitLoss(positions)
            let plPct = viewModel.totalProfitLossPercentage(positions)
            HStack(spacing: 8) {
                Image(systemName: pl >= 0 ? "arrow.up.right" : "arrow.down.right")
                Text(CurrencyFormatter.formatUSD(abs(pl)))
                Text(String(format: "(%.1f%%)", plPct))
            }
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(pl >= 0 ? Color.green.opacity(0.3) : Color.red.opacity(0.3))
            .clipShape(Capsule())

            HStack(spacing: 6) {
                if priceService.isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                    Text("Actualizando precios...")
                } else {
                    Image(systemName: "clock")
                    Text("Actualizado: \(priceService.lastUpdatedText)")
                    Button {
                        Task {
                            await priceService.fetchAll(positions: positions, context: modelContext)
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(AppTheme.gradientPrimary)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Positions List
    private var positionsList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Posiciones")
                .font(.headline)

            ForEach(positions) { position in
                NavigationLink(destination: StockDetailView(position: position)) {
                    stockRow(position)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func stockRow(_ position: StockPosition) -> some View {
        HStack(spacing: 12) {
            // Symbol badge
            Text(position.symbol)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(AppTheme.accentBlue)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(position.companyName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Text("\(String(format: "%.2f", position.shares)) acciones")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(CurrencyFormatter.formatUSD(position.currentValue))
                    .font(.subheadline)
                    .fontWeight(.semibold)

                HStack(spacing: 4) {
                    Image(systemName: position.profitLoss >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.caption2)
                    Text(String(format: "%.1f%%", position.profitLossPercentage))
                        .font(.caption)
                        .fontWeight(.medium)
                }
                .foregroundStyle(position.profitLoss >= 0 ? AppTheme.successGreen : AppTheme.dangerRed)
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.05), radius: 3, y: 1)
    }
}
