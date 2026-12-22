import SwiftUI

struct RouteAlertsSheet: View {
    let alerts: [WeatherAlert]

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(alerts) { alert in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(alert.event)
                                .font(.headline)
                            Spacer()
                            Text(alert.severity.rawValue.capitalized)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(alert.severity.color, in: Capsule())
                        }

                        Text(alert.headline)
                            .font(.subheadline.weight(.medium))

                        if let expires = alert.expires {
                            Label("Until \(settings.formatDayAndTime(expires))", systemImage: "clock")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Label(alert.areaDescription, systemImage: "map")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if !alert.descriptionText.isEmpty {
                            Text(alert.descriptionText)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .padding(.top, 2)
                        }

                        if let instruction = alert.instruction, !instruction.isEmpty {
                            Text(instruction)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.orange)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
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
