import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(selectedTab: $selectedTab)
                .tabItem {
                    Label("Dashboard", systemImage: "house.fill")
                }
                .tag(0)

            TransactionListView()
                .tabItem {
                    Label("Transacciones", systemImage: "list.bullet.rectangle.fill")
                }
                .tag(1)

            WalletListView()
                .tabItem {
                    Label("Billeteras", systemImage: "wallet.pass.fill")
                }
                .tag(2)

            StockPortfolioView()
                .tabItem {
                    Label("Inversiones", systemImage: "chart.line.uptrend.xyaxis")
                }
                .tag(3)

            NavigationStack {
                BudgetView()
            }
            .tabItem {
                Label("Presupuestos", systemImage: "chart.bar.fill")
            }
            .tag(4)
        }
        .tint(AppTheme.accentBlue)
    }
}
