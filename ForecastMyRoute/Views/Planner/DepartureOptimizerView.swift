import SwiftUI

struct DepartureOptimizerView: View {
    let plan: RoutePlan

    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings

    private var bestWindowID: UUID? {
        plan.departureComparisons.max(by: { $0.safetyScore < $1.safetyScore })?.id
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                Text("Compare leaving now vs. later to dodge storms, heavy rain, or strong winds along this exact route.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)

                ForEach(plan.departureComparisons) { option in
                    let isBest = option.id == bestWindowID
                    let isCurrent = option.offsetHours == 0

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(option.offsetHours == 0 ? "Selected Time" : "+\(option.offsetHours)h Later")
                                        .font(.subheadline.weight(.bold))

                                    if isBest {
                                        Text("BEST")
                                            .font(.caption2.weight(.heavy))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.green, in: Capsule())
                                    }
                                }

                                Text("Leave \(settings.formatDayAndTime(option.departureDate)) → Arrive \(settings.formatTime(option.arrivalDate))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(option.safetyScore)")
                                    .font(.title3.weight(.bold).monospacedDigit())
                                    .foregroundStyle(option.worstSeverity.color)
                                Text("Score")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.secondary.opacity(0.18))
                                Capsule()
                                    .fill(option.worstSeverity.color)
                                    .frame(width: geo.size.width * CGFloat(option.safetyScore) / 100.0)
                            }
                        }
                        .frame(height: 6)

                        HStack(spacing: 12) {
                            Text(option.summary)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineLimit(2)

                            Spacer()

                            if !isCurrent {
                                Button("Use Time") {
                                    viewModel.applyDepartureDate(option.departureDate, settings: settings)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.mini)
                            }
                        }

                        HStack(spacing: 12) {
                            Label(
                                settings.formatTemperatureRange(min: option.minTempCelsius, max: option.maxTempCelsius),
                                systemImage: "thermometer.medium"
                            )
                            Label("Peak precip \(option.maxPrecipitationProbability)%", systemImage: "drop.fill")
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .background(
                        Color(.secondarySystemBackground).opacity(isBest ? 0.95 : 0.7),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(isBest ? Color.green.opacity(0.55) : Color.clear, lineWidth: 1.5)
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }
}
