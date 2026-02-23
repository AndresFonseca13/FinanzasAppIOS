import SwiftUI

struct SummaryCardView: View {
    let title: String
    let amount: Double
    let icon: String
    let gradient: LinearGradient
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.9))
                Spacer()
            }

            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
            }

            Text(title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))

            Text(CurrencyFormatter.format(amount))
                .font(.title3)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(gradient)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
