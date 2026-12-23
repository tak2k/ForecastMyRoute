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
                VStack(alignment: .leading, spacing: 14) {
                    // Main Stop Card
                    BSCard(headerTitle: stop.category.singularName, headerIcon: stop.category.sfSymbol) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                                        .fill(stop.category.tintColor)
                                        .frame(width: 48, height: 48)
                                    Image(systemName: stop.category.sfSymbol)
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(.white)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(stop.name)
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(BSColor.bodyText)

                                    Text(stop.address)
                                        .font(.caption)
                                        .foregroundStyle(BSColor.mutedText)
                                }
                            }

                            Divider().overlay(BSColor.border)

                            HStack(spacing: 0) {
                                statCell(title: "ETA", value: settings.formatTime(stop.estimatedArrival))
                                Divider().frame(height: 34).overlay(BSColor.border)
                                statCell(title: "Along Route", value: settings.formatDistance(stop.distanceAlongRouteMeters))
                                Divider().frame(height: 34).overlay(BSColor.border)
                                statCell(title: "Detour", value: settings.formatDistance(stop.distanceFromRouteMeters))
                            }
                        }
                        .padding(14)
                    }

                    // Weather Around Arrival
                    if let forecast = stop.nearestForecast {
                        BSCard(headerTitle: "Weather Around Arrival", headerIcon: "cloud.sun.fill") {
                            HStack(spacing: 12) {
                                Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                                    .symbolRenderingMode(.multicolor)
                                    .font(.title)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(settings.formatTemperature(forecast.temperatureCelsius)) · \(forecast.condition.title)")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(BSColor.bodyText)
                                    Text("\(forecast.precipitationProbability)% chance of precipitation")
                                        .font(.caption)
                                        .foregroundStyle(BSColor.mutedText)
                                }
                                Spacer()
                                BSBadge(
                                    text: forecast.effectiveSeverity.shortLabel,
                                    variant: forecast.effectiveSeverity.bsVariant
                                )
                            }
                            .padding(14)
                        }
                    }

                    // Navigation Actions
                    VStack(spacing: 8) {
                        Button {
                            NavigationHandoffService.openDirections(
                                from: viewModel.routePlan?.origin,
                                to: stop.coordinate,
                                destinationName: stop.name,
                                preferredApp: .appleMaps
                            )
                        } label: {
                            Label("Navigate in Apple Maps", systemImage: "map.fill")
                        }
                        .buttonStyle(BSButtonStyle(variant: .primary, size: .lg, fullWidth: true))

                        Button {
                            NavigationHandoffService.openDirections(
                                from: viewModel.routePlan?.origin,
                                to: stop.coordinate,
                                destinationName: stop.name,
                                preferredApp: .googleMaps
                            )
                        } label: {
                            Label("Open in Google Maps", systemImage: "arrow.triangle.turn.up.right.diamond")
                        }
                        .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .md, fullWidth: true))
                    }

                    // Contact Actions
                    if stop.phoneNumber != nil || stop.websiteURL != nil {
                        HStack(spacing: 10) {
                            if let phone = stop.phoneNumber,
                               let telURL = URL(string: "tel://\(phone.filter { $0.isNumber || $0 == "+" })") {
                                Button {
                                    openURL(telURL)
                                } label: {
                                    Label(phone, systemImage: "phone.fill")
                                }
                                .buttonStyle(BSButtonStyle(variant: .secondary, outlined: true, size: .sm, fullWidth: true))
                            }

                            if let website = stop.websiteURL {
                                Button {
                                    openURL(website)
                                } label: {
                                    Label("Website", systemImage: "safari.fill")
                                }
                                .buttonStyle(BSButtonStyle(variant: .secondary, outlined: true, size: .sm, fullWidth: true))
                            }
                        }
                    }

                    AppleWeatherAttributionView()
                }
                .padding(14)
            }
            .background(BSColor.tertiaryBackground)
            .navigationTitle("Stop Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func statCell(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(BSColor.mutedText)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(BSColor.bodyText)
        }
        .frame(maxWidth: .infinity)
    }
}
