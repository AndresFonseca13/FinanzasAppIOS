import UserNotifications
import SwiftData

struct NotificationService {

    // MARK: - Permission

    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    // MARK: - Public entry point

    static func scheduleAll(
        recurringItems: [RecurringTransaction],
        categories: [Category],
        transactions: [Transaction],
        goals: [SavingGoal]
    ) {
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            guard settings.authorizationStatus == .authorized else { return }

            let defaults = UserDefaults.standard
            if defaults.bool(forKey: "notif.recurring") {
                scheduleRecurringReminders(recurringItems)
            }
            if defaults.bool(forKey: "notif.budget") {
                checkBudgetAlerts(categories: categories, transactions: transactions)
            }
            if defaults.bool(forKey: "notif.goals") {
                scheduleGoalReminders(goals)
            }
            if defaults.bool(forKey: "notif.weekly") {
                scheduleWeeklySummary()
            }
        }
    }

    // MARK: - Real-time budget check (call after saving a transaction)

    @MainActor
    static func checkBudgetsIfNeeded(context: ModelContext) {
        guard UserDefaults.standard.bool(forKey: "notif.enabled"),
              UserDefaults.standard.bool(forKey: "notif.budget") else { return }

        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let transactions = (try? context.fetch(FetchDescriptor<Transaction>())) ?? []

        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            guard settings.authorizationStatus == .authorized else { return }
            checkBudgetAlerts(categories: categories, transactions: transactions)
        }
    }

    // MARK: - Cancel all

    static func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    // MARK: - Recurring reminders

    private static func scheduleRecurringReminders(_ items: [RecurringTransaction]) {
        let center = UNUserNotificationCenter.current()
        let today = Calendar.current.startOfDay(for: .now)

        for item in items where item.isActive {
            let notifID = "recurring-\(item.id.uuidString)"
            center.removePendingNotificationRequests(withIdentifiers: [notifID])

            let due = item.nextDueDate
            guard due > today else { continue }

            guard let fireDate = Calendar.current.date(byAdding: .day, value: -1, to: due) else { continue }
            guard fireDate > .now else { continue }

            var comps = Calendar.current.dateComponents([.year, .month, .day], from: fireDate)
            comps.hour = 9
            comps.minute = 0

            let content = UNMutableNotificationContent()
            content.title = "Recurrente mañana"
            content.body = "\(item.descriptionText) — \(CurrencyFormatter.format(item.amount))"
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: notifID, content: content, trigger: trigger)
            center.add(request)
        }
    }

    // MARK: - Budget alerts

    private static func checkBudgetAlerts(categories: [Category], transactions: [Transaction]) {
        let center = UNUserNotificationCenter.current()
        let defaults = UserDefaults.standard
        let helper = DateHelper.shared
        let start = helper.startOfMonth()
        let end = helper.monthsAgo(-1, from: start)

        let monthKey = monthString(from: .now)

        let monthExpenses = transactions.filter {
            $0.type == .gasto && $0.date >= start && $0.date < end
        }

        let expenseCategories = categories.filter { $0.type == .gasto || $0.type == .ambos }

        for category in expenseCategories {
            guard let budget = category.budget, budget > 0 else { continue }

            let spent = monthExpenses
                .filter { $0.category?.id == category.id }
                .reduce(0) { $0 + $1.amount }

            let ratio = spent / budget
            let idStr = category.id.uuidString

            // Exceeded (>= 100%)
            let overKey = "notif.budget.over.\(idStr)-\(monthKey)"
            if ratio >= 1.0 && !defaults.bool(forKey: overKey) {
                defaults.set(true, forKey: overKey)
                let notifID = "budget-over-\(idStr)-\(monthKey)"
                center.removePendingNotificationRequests(withIdentifiers: [notifID])

                let content = UNMutableNotificationContent()
                content.title = "Presupuesto excedido"
                content.body = "\(category.name): gastaste \(CurrencyFormatter.format(spent)) de \(CurrencyFormatter.format(budget))"
                content.sound = .default

                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
                let request = UNNotificationRequest(identifier: notifID, content: content, trigger: trigger)
                center.add(request)
            }

            // Warning (>= 80%)
            let warnKey = "notif.budget.warn.\(idStr)-\(monthKey)"
            if ratio >= 0.8 && ratio < 1.0 && !defaults.bool(forKey: warnKey) {
                defaults.set(true, forKey: warnKey)
                let notifID = "budget-warn-\(idStr)-\(monthKey)"
                center.removePendingNotificationRequests(withIdentifiers: [notifID])

                let content = UNMutableNotificationContent()
                content.title = "Cerca del límite"
                content.body = "\(category.name): \(Int(ratio * 100))% del presupuesto usado (\(CurrencyFormatter.format(spent)) / \(CurrencyFormatter.format(budget)))"
                content.sound = .default

                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
                let request = UNNotificationRequest(identifier: notifID, content: content, trigger: trigger)
                center.add(request)
            }
        }
    }

    // MARK: - Goal reminders

    private static func scheduleGoalReminders(_ goals: [SavingGoal]) {
        let center = UNUserNotificationCenter.current()
        let defaults = UserDefaults.standard

        for goal in goals {
            let idStr = goal.id.uuidString

            // Completion notification (fire once)
            if goal.isGoalReached {
                let doneKey = "notif.goal.done.\(idStr)"
                if !defaults.bool(forKey: doneKey) {
                    defaults.set(true, forKey: doneKey)
                    let notifID = "goal-done-\(idStr)"

                    let content = UNMutableNotificationContent()
                    content.title = "¡Meta cumplida! 🎉"
                    content.body = "Lograste '\(goal.name)' — \(CurrencyFormatter.format(goal.currentAmount)) ahorrados"
                    content.sound = .default

                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
                    let request = UNNotificationRequest(identifier: notifID, content: content, trigger: trigger)
                    center.add(request)
                }
                continue
            }

            // Deadline reminders (7d and 1d)
            guard let deadline = goal.deadline else { continue }
            guard let days = goal.daysRemaining, days > 0 else { continue }

            // 7-day reminder
            let id7 = "goal-7d-\(idStr)"
            center.removePendingNotificationRequests(withIdentifiers: [id7])
            if days >= 7, let fireDate = Calendar.current.date(byAdding: .day, value: -7, to: deadline),
               fireDate > .now {
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: fireDate)
                comps.hour = 9; comps.minute = 0

                let content = UNMutableNotificationContent()
                content.title = "Meta próxima a vencer"
                content.body = "'\(goal.name)' vence en 7 días. Faltan \(CurrencyFormatter.format(goal.remainingAmount))"
                content.sound = .default

                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: id7, content: content, trigger: trigger))
            }

            // 1-day reminder
            let id1 = "goal-1d-\(idStr)"
            center.removePendingNotificationRequests(withIdentifiers: [id1])
            if days >= 1, let fireDate = Calendar.current.date(byAdding: .day, value: -1, to: deadline),
               fireDate > .now {
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: fireDate)
                comps.hour = 9; comps.minute = 0

                let content = UNMutableNotificationContent()
                content.title = "Última oportunidad"
                content.body = "'\(goal.name)' vence mañana. Aún faltan \(CurrencyFormatter.format(goal.remainingAmount))"
                content.sound = .default

                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: id1, content: content, trigger: trigger))
            }
        }
    }

    // MARK: - Weekly summary

    private static func scheduleWeeklySummary() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["weekly-summary"])

        var comps = DateComponents()
        comps.weekday = 2  // Monday
        comps.hour = 9
        comps.minute = 0

        let content = UNMutableNotificationContent()
        content.title = "Resumen de la semana"
        content.body = "Revisa cómo vas con tus finanzas esta semana 📊"
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: "weekly-summary", content: content, trigger: trigger)
        center.add(request)
    }

    // MARK: - Helpers

    private static func monthString(from date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month], from: date)
        return "\(comps.year ?? 0)-\(String(format: "%02d", comps.month ?? 0))"
    }
}
