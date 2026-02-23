import Foundation
import SwiftData

struct RecurringTransactionService {

    /// Genera todas las transacciones pendientes para los items activos.
    /// Llamar al abrir la app (scenePhase == .active).
    static func processAll(_ items: [RecurringTransaction], context: ModelContext) {
        let today = Calendar.current.startOfDay(for: .now)
        var generated = false

        for item in items where item.isActive {
            var dueDate = item.firstPendingDate

            while dueDate <= today {
                // Cerrar el recurrente si superó la fecha fin
                if let end = item.endDate, dueDate > end {
                    item.isActive = false
                    break
                }

                let tx = Transaction(
                    type: item.type,
                    amount: item.amount,
                    category: item.category,
                    wallet: item.wallet,
                    descriptionText: item.descriptionText,
                    date: dueDate,
                    note: item.note
                )
                context.insert(tx)
                item.lastGeneratedDate = dueDate
                dueDate = item.nextDate(after: dueDate)
                generated = true
            }
        }

        if generated {
            try? context.save()
        }
    }
}
