import DesignSystem
import SwiftUI

/// A thin progress bar towards a target. Turns amber once the target is passed.
struct MacroBar: View {
    let value: Double
    let target: Double
    var tint: Color = GymColor.accent

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(GymColor.mutedFill)
                Capsule()
                    .fill(value > target && target > 0 ? GymColor.warn : tint)
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    private var fraction: Double {
        guard target > 0 else { return 0 }
        return min(1, max(0, value / target))
    }
}

/// A label with a decimal number field and its unit, for forms.
struct NumberFieldRow: View {
    let title: String
    @Binding var value: Double
    let unit: String

    var body: some View {
        HStack {
            Text(title).font(.gym(15, .semibold)).foregroundStyle(GymColor.text)
            Spacer()
            TextField("0", value: $value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.gym(15, .bold))
                .frame(width: 90)
            Text(unit)
                .font(.gym(13, .medium))
                .foregroundStyle(GymColor.textTertiary)
                .frame(width: 40, alignment: .leading)
        }
        .padding(.vertical, 6)
    }
}

/// A label with a whole-number field and its unit, for forms.
struct IntFieldRow: View {
    let title: String
    @Binding var value: Int
    let unit: String

    var body: some View {
        HStack {
            Text(title).font(.gym(15, .semibold)).foregroundStyle(GymColor.text)
            Spacer()
            TextField("0", value: $value, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .font(.gym(15, .bold))
                .frame(width: 90)
            Text(unit)
                .font(.gym(13, .medium))
                .foregroundStyle(GymColor.textTertiary)
                .frame(width: 40, alignment: .leading)
        }
        .padding(.vertical, 6)
    }
}

extension Double {
    /// A whole number, grouped for display: `2,450`.
    var wholeNumber: String {
        rounded().formatted(.number.precision(.fractionLength(0)))
    }

    /// Up to one decimal, no trailing zero: `1.5`, `2`.
    var oneDecimal: String {
        formatted(.number.precision(.fractionLength(0...1)))
    }
}
