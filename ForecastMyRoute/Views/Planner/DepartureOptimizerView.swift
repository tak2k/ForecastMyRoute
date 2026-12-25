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
                BSAlertBanner(
                    variant: .info,
                    title: "Departure Weather Comparison",
                    message: "Compare leaving now vs. later to avoid heavy rain, snow, or strong gusts along this route.",
                    icon: "clock.badge.checkmark"
                )

                ForEach(plan.departureComparisons) { option in
                    let isBest = option.id == bestWindowID
                    let isCurrent = option.offsetHours == 0

                    VStack(alignment: .leading, spacing: 0) {
                        // Card header strip
                        HStack(spacing: 8) {
                            Text(option.offsetHours == 0 ? "Selected Time" : "+\(option.offsetHours)h Later")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(BSColor.bodyText)

                            if isBest {
                                BSBadge(text: "BEST", variant: .success, pill: false)
                            }
                            if isCurrent {
                                BSBadge(text: "ACTIVE", variant: .secondary, pill: false)
                            }

                            Spacer()

                            BSBadge(
                                text: "\(option.safetyScore) / 100",
                                variant: option.worstSeverity.bsVariant,
                                pill: true
                            )
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(isBest ? BSColor.success.opacity(0.1) : BSColor.tertiaryBackground)

                        Divider().overlay(BSColor.border)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Leave \(settings.formatDayAndTime(option.departureDate)) → Arrive \(settings.formatDayAndTime(option.arrivalDate))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BSColor.mutedText)

                            BSProgressBar(
                                value: Double(option.safetyScore),
                                color: option.worstSeverity.color,
                                height: 8
                            )

                            HStack(spacing: 10) {
                                Text(option.summary)
                                    .font(.caption)
                                    .foregroundStyle(BSColor.bodyText)
                                    .lineLimit(2)

                                Spacer()

                                if !isCurrent {
                                    Button("Use Time") {
                                        viewModel.applyDepartureDate(option.departureDate, settings: settings)
                                    }
                                    .buttonStyle(BSButtonStyle(variant: isBest ? .success : .primary, outlined: !isBest, size: .sm))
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
                            .foregroundStyle(BSColor.mutedText)
                        }
                        .padding(12)
                    }
                    .background(BSColor.bodyBackground)
                    .clipShape(RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous)
                            .stroke(isBest ? BSColor.success : BSColor.border, lineWidth: isBest ? 1.5 : 1)
                    )
                }
            }
            .padding(12)
        }
    }
}
