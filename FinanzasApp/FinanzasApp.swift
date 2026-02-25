import SwiftUI
import SwiftData
import UserNotifications

// Shows notification banners even when the app is in the foreground
final class AppNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }
}

// Identifies which quick-add sheet to open from widget deep link
enum QuickAddType: String, Identifiable {
    case expense, income
    var id: String { rawValue }
}

@main
struct FinanzasApp: App {
    let container: ModelContainer
    let notificationDelegate = AppNotificationDelegate()
    @State private var stockPriceService = StockPriceService()
    @State private var quickAddType: QuickAddType? = nil
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("theme.mode") private var themeMode = "system"

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case "dark":  return .dark
        case "light": return .light
        default:      return nil
        }
    }

    init() {
        UNUserNotificationCenter.current().delegate = notificationDelegate
        let schema = Schema([
            Transaction.self,
            Category.self,
            Wallet.self,
            StockPosition.self,
            RecurringTransaction.self,
            SavingGoal.self,
            SavingDeposit.self
        ])
        let config = ModelConfiguration(schema: schema)
        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            self.container = container

            // Seed default categories if empty
            Task { @MainActor in
                let context = container.mainContext
                let descriptor = FetchDescriptor<Category>()
                let count = (try? context.fetchCount(descriptor)) ?? 0

                if count == 0 {
                    Self.seedDefaultCategories(in: context)
                }
            }
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .preferredColorScheme(preferredScheme)
                .environment(\.stockPriceService, stockPriceService)
                // Handle widget deep links: finanzas://add?type=gasto|ingreso
                .onOpenURL { url in
                    guard url.scheme == "finanzas",
                          url.host == "add",
                          let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
                          let typeValue = items.first(where: { $0.name == "type" })?.value
                    else { return }
                    quickAddType = typeValue == "ingreso" ? .income : .expense
                }
                .sheet(item: $quickAddType) { type in
                    AddTransactionView(defaultType: type == .income ? .ingreso : .gasto)
                }
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            let ctx = container.mainContext
            let descriptor = FetchDescriptor<RecurringTransaction>(
                predicate: #Predicate { $0.isActive }
            )
            if let items = try? ctx.fetch(descriptor) {
                RecurringTransactionService.processAll(items, context: ctx)

                if UserDefaults.standard.bool(forKey: "notif.enabled") {
                    let goals = (try? ctx.fetch(FetchDescriptor<SavingGoal>())) ?? []
                    let cats  = (try? ctx.fetch(FetchDescriptor<Category>())) ?? []
                    let txns  = (try? ctx.fetch(FetchDescriptor<Transaction>())) ?? []
                    NotificationService.scheduleAll(
                        recurringItems: items,
                        categories: cats,
                        transactions: txns,
                        goals: goals
                    )
                }
            }
        }
    }

    @MainActor
    static func seedDefaultCategories(in context: ModelContext) {
        for (name, icon, color) in Category.defaultExpenseCategories {
            let category = Category(name: name, icon: icon, colorHex: color, type: .gasto)
            context.insert(category)
        }

        for (name, icon, color) in Category.defaultIncomeCategories {
            let category = Category(name: name, icon: icon, colorHex: color, type: .ingreso)
            context.insert(category)
        }

        try? context.save()
    }
}
