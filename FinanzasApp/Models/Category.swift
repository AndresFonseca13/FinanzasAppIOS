import Foundation
import SwiftData
import SwiftUI

enum TransactionType: String, Codable, CaseIterable, Identifiable {
    case ingreso = "Ingreso"
    case gasto = "Gasto"

    var id: String { rawValue }
}

enum CategoryType: String, Codable, CaseIterable {
    case ingreso
    case gasto
    case ambos
}

@Model
final class Category {
    var id: UUID
    var name: String
    var icon: String
    var colorHex: String
    var type: CategoryType
    var budget: Double? = nil
    var budgetIsWeekly: Bool = false

    @Relationship(deleteRule: .nullify, inverse: \Transaction.category)
    var transactions: [Transaction]?

    init(name: String, icon: String, colorHex: String, type: CategoryType) {
        self.id = UUID()
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.type = type
    }

    var color: Color {
        Color(hex: colorHex)
    }

    static let defaultExpenseCategories: [(String, String, String)] = [
        ("Alimentacion", "cart.fill", "#FF6B6B"),
        ("Transporte", "bus.fill", "#4ECDC4"),
        ("Entretenimiento", "gamecontroller.fill", "#A06CD5"),
        ("Salud", "cross.case.fill", "#2ECC71"),
        ("Educacion", "book.fill", "#3498DB"),
        ("Servicios", "lightbulb.fill", "#F39C12"),
        ("Ropa", "tshirt.fill", "#E91E63"),
        ("Otros", "ellipsis.circle.fill", "#95A5A6"),
    ]

    static let defaultIncomeCategories: [(String, String, String)] = [
        ("Salario", "banknote.fill", "#27AE60"),
        ("Freelance", "laptopcomputer", "#2980B9"),
        ("Inversiones", "chart.line.uptrend.xyaxis", "#8E44AD"),
        ("Otros Ingresos", "plus.circle.fill", "#16A085"),
    ]
}
