import SwiftUI

struct StopDetailSheet: View {
    let stop: RouteStop

    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(stop.category.tintColor.opacity(0.18))
                                .frame(width: 54, height: 54)
                            Image(systemName: stop.category.sfSymbol)
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(stop.category.tintColor)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(stop.category.singularName.uppercased())
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(stop.category.tintColor)

                            Text(stop.name)
                                .font(.title3.weight(.bold))

                            Text(stop.address)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Route stats
                    HStack(spacing: 12) {
                        statPill(
                            title: "ETA",
                            value: settings.formatTime(stop.estimatedArrival),
                            icon: "clock.fill"
                        )
                        statPill(
                            title: "Along Route",
                            value: settings.formatDistance(stop.distanceAlongRouteMeters),
                            icon: "road.lanes"
                        )
                        statPill(
                            title: "Detour",
                            value: settings.formatDistance(stop.distanceFromRouteMeters),
                            icon: "arrow.turn.up.right"
                        )
                    }

                    // Forecast when arriving at this stop
                    if let forecast = stop.nearestForecast {
                        HStack(spacing: 12) {
                            Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                                .symbolRenderingMode(.multicolor)
                                .font(.title)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Weather Around Arrival")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text("\(settings.formatTemperature(forecast.temperatureCelsius)) • \(forecast.condition.title) • \(forecast.precipitationProbability)% precip")
                                    .font(.subheadline.weight(.medium))
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    // Action buttons
                    VStack(spacing: 10) {
                        Button {
                            NavigationHandoffService.openDirections(
                                from: viewModel.routePlan?.origin,
                                to: stop.coordinate,
                                destinationName: stop.name,
                                preferredApp: .appleMaps
                            )
                        } label: {
                            Label("Navigate in Apple Maps", systemImage: "map.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            NavigationHandoffService.openDirections(
                                from: viewModel.routePlan?.origin,
                                to: stop.coordinate,
                                destinationName: stop.name,
                                preferredApp: .googleMaps
                            )
                        } label: {
                            Label("Open in Google Maps", systemImage: "arrow.triangle.turn.up.right.diamond")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.bordered)
                    }

                    // Contact actions
                    if stop.phoneNumber != nil || stop.websiteURL != nil {
                        HStack(spacing: 12) {
                            if let phone = stop.phoneNumber,
                               let telURL = URL(string: "tel://\(phone.filter { $0.isNumber || $0 == "+" })") {
                                Button {
                                    openURL(telURL)
                                } label: {
                                    Label(phone, systemImage: "phone.fill")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                }
                                .buttonStyle(.bordered)
                            }

                            if let website = stop.websiteURL {
                                Button {
                                    openURL(website)
                                } label: {
                                    Label("Website", systemImage: "safari.fill")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle("Stop Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func statPill(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.bold))
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
