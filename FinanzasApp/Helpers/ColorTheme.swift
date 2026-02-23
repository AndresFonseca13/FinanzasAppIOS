import SwiftUI

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 128, 128, 128)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

enum AppTheme {
    static let primaryBlue = Color(hex: "#1A237E")
    static let accentBlue = Color(hex: "#3F51B5")
    static let successGreen = Color(hex: "#2ECC71")
    static let dangerRed = Color(hex: "#E74C3C")
    static let warningOrange = Color(hex: "#F39C12")

    static let cardBackground = Color(.systemBackground)
    static let secondaryBackground = Color(.secondarySystemBackground)
    static let tertiaryBackground = Color(.tertiarySystemBackground)

    static let gradientPrimary = LinearGradient(
        colors: [Color(hex: "#1A237E"), Color(hex: "#3F51B5")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let gradientGreen = LinearGradient(
        colors: [Color(hex: "#27AE60"), Color(hex: "#2ECC71")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let gradientRed = LinearGradient(
        colors: [Color(hex: "#C0392B"), Color(hex: "#E74C3C")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}
