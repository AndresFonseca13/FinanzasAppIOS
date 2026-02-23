import Foundation
import SwiftData

struct PreviewSampleData {
    static let shared = PreviewSampleData()

    @MainActor
    static var container: ModelContainer {
        let schema = Schema([Transaction.self, Category.self, Wallet.self, StockPosition.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])

        let data = PreviewSampleData.shared
        data.createSampleData(in: container.mainContext)

        return container
    }

    func createSampleData(in context: ModelContext) {
        // MARK: - Categories (Expenses)
        let alimentacion = Category(name: "Alimentacion", icon: "cart.fill", colorHex: "#FF6B6B", type: .gasto)
        let transporte = Category(name: "Transporte", icon: "bus.fill", colorHex: "#4ECDC4", type: .gasto)
        let entretenimiento = Category(name: "Entretenimiento", icon: "gamecontroller.fill", colorHex: "#A06CD5", type: .gasto)
        let salud = Category(name: "Salud", icon: "cross.case.fill", colorHex: "#2ECC71", type: .gasto)
        let educacion = Category(name: "Educacion", icon: "book.fill", colorHex: "#3498DB", type: .gasto)
        let servicios = Category(name: "Servicios", icon: "lightbulb.fill", colorHex: "#F39C12", type: .gasto)
        let ropa = Category(name: "Ropa", icon: "tshirt.fill", colorHex: "#E91E63", type: .gasto)
        let otrosGasto = Category(name: "Otros", icon: "ellipsis.circle.fill", colorHex: "#95A5A6", type: .gasto)

        // MARK: - Categories (Income)
        let salario = Category(name: "Salario", icon: "banknote.fill", colorHex: "#27AE60", type: .ingreso)
        let freelance = Category(name: "Freelance", icon: "laptopcomputer", colorHex: "#2980B9", type: .ingreso)
        let inversiones = Category(name: "Inversiones", icon: "chart.line.uptrend.xyaxis", colorHex: "#8E44AD", type: .ingreso)
        let otrosIngreso = Category(name: "Otros Ingresos", icon: "plus.circle.fill", colorHex: "#16A085", type: .ingreso)

        let allCategories = [alimentacion, transporte, entretenimiento, salud, educacion,
                             servicios, ropa, otrosGasto, salario, freelance, inversiones, otrosIngreso]
        allCategories.forEach { context.insert($0) }

        // MARK: - Wallets
        let nequi = Wallet(name: "Nequi", icon: "iphone", colorHex: "#E91E63")
        let bancolombia = Wallet(name: "Bancolombia", icon: "building.columns.fill", colorHex: "#F39C12")
        let efectivo = Wallet(name: "Efectivo", icon: "banknote.fill", colorHex: "#4CAF50")

        [nequi, bancolombia, efectivo].forEach { context.insert($0) }

        // MARK: - Transactions
        let calendar = Calendar.current
        let now = Date.now

        func daysAgo(_ days: Int) -> Date {
            calendar.date(byAdding: .day, value: -days, to: now)!
        }

        let sampleTransactions: [(TransactionType, Double, Category, Wallet, String, Date, String)] = [
            // Ingresos
            (.ingreso, 4_500_000, salario, bancolombia, "Salario mensual", daysAgo(25), "Pago nomina febrero"),
            (.ingreso, 1_200_000, freelance, nequi, "Proyecto web freelance", daysAgo(18), "Desarrollo pagina para cliente"),
            (.ingreso, 350_000, inversiones, bancolombia, "Dividendos ETF", daysAgo(10), ""),
            (.ingreso, 200_000, otrosIngreso, efectivo, "Venta articulos usados", daysAgo(5), ""),

            // Gastos
            (.gasto, 85_000, alimentacion, nequi, "Mercado semanal", daysAgo(1), "Exito Poblado"),
            (.gasto, 45_000, alimentacion, efectivo, "Almuerzo restaurante", daysAgo(2), "Restaurante italiano"),
            (.gasto, 32_000, alimentacion, nequi, "Domicilio Rappi", daysAgo(4), ""),
            (.gasto, 120_000, transporte, bancolombia, "Tanqueo gasolina", daysAgo(3), "Terpel"),
            (.gasto, 15_000, transporte, efectivo, "Uber al trabajo", daysAgo(6), ""),
            (.gasto, 65_000, entretenimiento, nequi, "Netflix + Spotify", daysAgo(7), "Suscripciones mensuales"),
            (.gasto, 180_000, entretenimiento, bancolombia, "Cine y cena", daysAgo(8), "Con amigos"),
            (.gasto, 250_000, salud, bancolombia, "Consulta medica", daysAgo(12), "Control general"),
            (.gasto, 95_000, educacion, nequi, "Curso Udemy", daysAgo(14), "SwiftUI avanzado"),
            (.gasto, 280_000, servicios, bancolombia, "Servicios publicos", daysAgo(15), "Agua, luz, gas, internet"),
            (.gasto, 150_000, ropa, efectivo, "Camiseta y pantalon", daysAgo(9), "Centro comercial"),
            (.gasto, 42_000, alimentacion, nequi, "Cafe y snacks", daysAgo(0), "Juan Valdez"),
            (.gasto, 28_000, transporte, nequi, "Peaje y parqueadero", daysAgo(11), ""),
            (.gasto, 55_000, otrosGasto, efectivo, "Regalos", daysAgo(13), "Cumpleanos amigo"),
            (.gasto, 75_000, alimentacion, bancolombia, "Mercado frutas", daysAgo(16), ""),
            (.gasto, 38_000, entretenimiento, nequi, "Videojuego", daysAgo(20), "Steam"),
        ]

        for (type, amount, category, wallet, desc, date, note) in sampleTransactions {
            let t = Transaction(
                type: type,
                amount: amount,
                category: category,
                wallet: wallet,
                descriptionText: desc,
                date: date,
                note: note
            )
            context.insert(t)
        }

        // Transactions from previous months for chart data
        let previousMonthTransactions: [(TransactionType, Double, Category, Wallet, String, Int)] = [
            (.ingreso, 4_500_000, salario, bancolombia, "Salario enero", 55),
            (.ingreso, 800_000, freelance, nequi, "Freelance enero", 45),
            (.gasto, 350_000, alimentacion, nequi, "Mercado enero", 50),
            (.gasto, 280_000, servicios, bancolombia, "Servicios enero", 48),
            (.gasto, 150_000, transporte, bancolombia, "Gasolina enero", 52),
            (.gasto, 95_000, entretenimiento, nequi, "Salida enero", 42),

            (.ingreso, 4_500_000, salario, bancolombia, "Salario diciembre", 85),
            (.ingreso, 1_500_000, freelance, nequi, "Freelance diciembre", 75),
            (.gasto, 420_000, alimentacion, nequi, "Mercado diciembre", 80),
            (.gasto, 300_000, servicios, bancolombia, "Servicios diciembre", 78),
            (.gasto, 500_000, entretenimiento, efectivo, "Navidad", 72),
            (.gasto, 200_000, ropa, efectivo, "Ropa diciembre", 70),

            (.ingreso, 4_500_000, salario, bancolombia, "Salario noviembre", 115),
            (.gasto, 380_000, alimentacion, nequi, "Mercado noviembre", 110),
            (.gasto, 250_000, servicios, bancolombia, "Servicios noviembre", 108),
            (.gasto, 180_000, transporte, bancolombia, "Transporte noviembre", 105),

            (.ingreso, 4_500_000, salario, bancolombia, "Salario octubre", 145),
            (.gasto, 400_000, alimentacion, nequi, "Mercado octubre", 140),
            (.gasto, 270_000, servicios, bancolombia, "Servicios octubre", 138),
            (.gasto, 120_000, educacion, nequi, "Curso octubre", 135),

            (.ingreso, 4_500_000, salario, bancolombia, "Salario septiembre", 175),
            (.gasto, 360_000, alimentacion, nequi, "Mercado septiembre", 170),
            (.gasto, 260_000, servicios, bancolombia, "Servicios septiembre", 168),
        ]

        for (type, amount, category, wallet, desc, daysAgoVal) in previousMonthTransactions {
            let t = Transaction(
                type: type,
                amount: amount,
                category: category,
                wallet: wallet,
                descriptionText: desc,
                date: daysAgo(daysAgoVal),
                note: ""
            )
            context.insert(t)
        }

        // MARK: - Stock Positions
        let stocks: [(String, String, Double, Double, Double, Int, String)] = [
            ("AAPL", "Apple Inc.", 10, 178.50, 195.20, 90, "Compra inicial"),
            ("MSFT", "Microsoft Corp.", 5, 380.00, 420.50, 60, ""),
            ("GOOGL", "Alphabet Inc.", 3, 140.25, 155.80, 45, "Antes de earnings"),
            ("AMZN", "Amazon.com Inc.", 8, 185.00, 178.30, 30, "Posicion a largo plazo"),
        ]

        for (symbol, name, shares, purchase, current, daysAgoVal, note) in stocks {
            let stock = StockPosition(
                symbol: symbol,
                companyName: name,
                shares: shares,
                purchasePrice: purchase,
                currentPrice: current,
                purchaseDate: daysAgo(daysAgoVal),
                note: note
            )
            context.insert(stock)
        }

        try? context.save()
    }
}
