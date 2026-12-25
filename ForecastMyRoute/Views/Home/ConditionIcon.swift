import SwiftUI

struct ConditionIcon: View {
    let condition: WeatherCondition
    let isDay: Bool

    var body: some View {
        let isPartlyCloudy = condition == .partlyCloudy
        let isSunny = isDay && !isPartlyCloudy && condition.baseSeverity == .clear
        let mainColor = isSunny ? BSColor.warning : BSColor.secondary

        // The second color is for the sun behind the cloud.
        Image(systemName: condition.sfSymbol(isDay: isDay))
            .font(.title3)
            .symbolRenderingMode(.palette)
            .foregroundStyle(mainColor, isPartlyCloudy && isDay ? BSColor.warning : mainColor)
            .frame(height: 24)
            .accessibilityLabel(condition.title)
    }
}

/// Takes up its space even when the chance is too small to show, so columns stay lined up.
struct RainChance: View {
    let percent: Int

    var body: some View {
        Text("\(percent)%")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(BSColor.info)
            .opacity(percent >= 10 ? 1 : 0)
            .accessibilityLabel("\(percent)% chance of rain or snow")
            .accessibilityHidden(percent < 10)
    }
}
