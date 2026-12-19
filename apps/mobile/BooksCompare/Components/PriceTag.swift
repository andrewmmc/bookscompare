import SwiftUI

struct PriceTag: View {
    var currency: String
    var price: Double
    var discountRate: Double?

    var body: some View {
        VStack(alignment: .trailing, spacing: Spacing.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(currency)
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                Text(Formatters.number(price))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.accent)
                    .monospacedDigit()
            }
            if let discountRate, discountRate != 0 {
                Text(L("common.priceTag.discountTag", Formatters.plainNumber(discountRate)))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.accentDeep)
                    .padding(.horizontal, Spacing.xs)
                    .padding(.vertical, 2)
                    .background(Theme.highlight, in: Capsule())
            }
        }
        .accessibilityElement(children: .combine)
    }
}
