import SwiftUI

/// A number the user can type or change one step at a time.
struct NumberField: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    @State private var text = ""
    @FocusState private var isTyping: Bool

    private var isValid: Bool { Self.parse(text, in: range) != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(title)
                Spacer(minLength: 8)
                TextField(title, text: $text, prompt: Text(Self.format(value)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.body.weight(.semibold))
                    .focused($isTyping)
                    .padding(.horizontal, 10)
                    .frame(width: 76, height: 40)
                    .background(BSColor.tertiaryBackground, in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                            .stroke(isTyping ? BSColor.primary : BSColor.border, lineWidth: 1)
                    )
                if isTyping {
                    // The number keyboard has no return key.
                    Button("Done") { isTyping = false }
                        .buttonStyle(BSButtonStyle(variant: .primary, size: .md))
                        .frame(width: 94)
                } else {
                    Stepper(title, value: $value, in: range, step: 1)
                        .labelsHidden()
                        .frame(width: 94)
                }
            }
            if isTyping && !text.isEmpty && !isValid {
                Text("Enter a number from \(Self.format(range.lowerBound)) to \(Self.format(range.upperBound)).")
                    .font(.caption)
                    .foregroundStyle(BSColor.danger)
            }
        }
        .onAppear { text = Self.format(value) }
        .onChange(of: text) { _, newText in
            if isTyping, let number = Self.parse(newText, in: range) {
                value = number
            }
        }
        .onChange(of: value) { _, newValue in
            if !isTyping { text = Self.format(newValue) }
        }
        .onChange(of: isTyping) { _, typing in
            // Start from empty so nobody has to delete the old number, and put it back if nothing valid was typed.
            text = typing ? "" : Self.format(value)
        }
    }

    static func parse(_ text: String, in range: ClosedRange<Double>) -> Double? {
        // Some regions type a comma as the decimal point.
        guard let number = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")),
              range.contains(number) else { return nil }
        return (number * 10).rounded() / 10
    }

    static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).grouping(.never))
    }
}
