import WidgetKit
import SwiftUI

// MARK: - URL scheme constants

private enum WidgetURL {
    static let expense = URL(string: "finanzas://add?type=gasto")!
    static let income  = URL(string: "finanzas://add?type=ingreso")!
}

// MARK: - Timeline

struct FinanzasEntry: TimelineEntry {
    let date: Date
}

struct FinanzasWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> FinanzasEntry { FinanzasEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (FinanzasEntry) -> Void) {
        completion(FinanzasEntry(date: .now))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<FinanzasEntry>) -> Void) {
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now
        completion(Timeline(entries: [FinanzasEntry(date: .now)], policy: .after(next)))
    }
}

// MARK: - Widget View

struct FinanzasWidgetEntryView: View {
    var entry: FinanzasEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall: smallLayout
        default:           mediumLayout
        }
    }

    // Small: todo el widget abre "añadir gasto"
    private var smallLayout: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "pesosign.circle.fill")
                    .foregroundStyle(.white.opacity(0.85))
                Text("Finanzas")
                    .font(.caption2).fontWeight(.semibold)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
            }

            Spacer()

            VStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white)
                Text("Registrar")
                    .font(.caption).fontWeight(.semibold)
                    .foregroundStyle(.white)
            }

            Spacer()

            Text("Toca para añadir")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(14)
        .containerBackground(gradient, for: .widget)
        .widgetURL(WidgetURL.expense)
    }

    // Medium: dos botones lado a lado
    private var mediumLayout: some View {
        HStack(spacing: 12) {
            // Gasto
            Link(destination: WidgetURL.expense) {
                buttonCard(
                    icon: "arrow.up.circle.fill",
                    label: "Gasto",
                    color: Color(hex: "#FF6B6B"),
                    bg: Color.red.opacity(0.2)
                )
            }

            // Ingreso
            Link(destination: WidgetURL.income) {
                buttonCard(
                    icon: "arrow.down.circle.fill",
                    label: "Ingreso",
                    color: Color(hex: "#2ECC71"),
                    bg: Color.green.opacity(0.2)
                )
            }
        }
        .padding(14)
        .containerBackground(gradient, for: .widget)
    }

    private func buttonCard(icon: String, label: String, color: Color, bg: Color) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 34))
                .foregroundStyle(color)

            Text(label)
                .font(.headline).fontWeight(.bold)
                .foregroundStyle(.white)

            Text("Tap para registrar")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(bg)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var gradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: "#1A237E"), Color(hex: "#3F51B5")],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Widget

struct FinanzasWidget: Widget {
    let kind = "FinanzasWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FinanzasWidgetProvider()) { entry in
            FinanzasWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Finanzas — Registro rápido")
        .description("Registra gastos e ingresos sin buscar la app")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Preview

#Preview(as: .systemMedium) {
    FinanzasWidget()
} timeline: {
    FinanzasEntry(date: .now)
}
