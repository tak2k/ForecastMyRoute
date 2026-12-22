import SwiftUI

struct RouteAlertsSheet: View {
    let alerts: [WeatherAlert]

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(alerts) { alert in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(alert.severity.bsVariant.foregroundOnSolid)
                                Text(alert.event)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(alert.severity.bsVariant.foregroundOnSolid)
                                Spacer()
                                BSBadge(
                                    text: alert.severity.rawValue.uppercased(),
                                    variant: .dark,
                                    pill: false
                                )
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(alert.severity.color)

                            VStack(alignment: .leading, spacing: 8) {
                                Text(alert.headline)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BSColor.bodyText)

                                HStack(spacing: 12) {
                                    if let expires = alert.expires {
                                        Label("Until \(settings.formatDayAndTime(expires))", systemImage: "clock")
                                    }
                                    Label(alert.areaDescription, systemImage: "map")
                                        .lineLimit(1)
                                }
                                .font(.caption)
                                .foregroundStyle(BSColor.mutedText)

                                if !alert.descriptionText.isEmpty {
                                    Divider().overlay(BSColor.border)
                                    Text(alert.descriptionText)
                                        .font(.caption)
                                        .foregroundStyle(BSColor.bodyText)
                                }

                                if let instruction = alert.instruction, !instruction.isEmpty {
                                    BSAlertBanner(
                                        variant: .warning,
                                        title: "Safety Instructions",
                                        message: instruction,
                                        icon: "shield.lefthalf.filled"
                                    )
                                }
                            }
                            .padding(14)
                        }
                        .background(BSColor.bodyBackground)
                        .clipShape(RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous)
                                .stroke(alert.severity.color.opacity(0.6), lineWidth: 1)
                        )
                    }
                }
                .padding(14)
            }
            .background(BSColor.tertiaryBackground)
            .navigationTitle("Weather Alerts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
