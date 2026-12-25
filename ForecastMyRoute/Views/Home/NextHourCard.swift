import SwiftUI

/// Rain or snow over the next hour. Shows nothing where Apple has no minute forecast.
struct NextHourCard: View {
    let minutes: [MinutePrecipitation]

    var body: some View {
        // The countdown has to move on even when the forecast isn't reloaded.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            if let outlook = RainOutlook(minutes: minutes, now: context.date) {
                BSCard(headerTitle: "Next Hour", headerIcon: "umbrella.fill") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(outlook.message)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(BSColor.bodyText)
                        if !outlook.isDry {
                            chart(outlook.minutes)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                }
            }
        }
    }

    private func chart(_ minutes: [MinutePrecipitation]) -> some View {
        VStack(spacing: 4) {
            HStack(alignment: .bottom, spacing: 1.5) {
                ForEach(minutes, id: \.date) { minute in
                    Capsule()
                        .fill(minute.isWet ? BSColor.info : BSColor.border)
                        .frame(height: minute.isWet ? barHeight(minute.intensityMMPerHour) : 3)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 52, alignment: .bottom)
            HStack {
                Text("Now")
                Spacer()
                Text("30 min")
                Spacer()
                Text("60 min")
            }
            .font(.caption2)
            .foregroundStyle(BSColor.mutedText)
        }
        .accessibilityHidden(true)
    }

    /// Full height is heavy rain, about 10 mm an hour. The square root keeps light rain visible.
    private func barHeight(_ intensity: Double) -> CGFloat {
        6 + 46 * CGFloat(min(1, intensity / 10).squareRoot())
    }
}
