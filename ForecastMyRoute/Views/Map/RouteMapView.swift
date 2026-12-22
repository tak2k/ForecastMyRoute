import MapKit
import SwiftUI

struct RouteMapView: View {
    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var bindableVM = viewModel

        Map(position: $bindableVM.cameraPosition) {
            UserAnnotation()

            if let plan = viewModel.routePlan {
                // Dark road casing underneath colored segments for crisp contrast
                MapPolyline(coordinates: plan.polylineCoordinates.map(\.clCoordinate))
                    .stroke(Color.black.opacity(0.28), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))

                ForEach(plan.segments) { segment in
                    MapPolyline(coordinates: segment.coordinates.map(\.clCoordinate))
                        .stroke(
                            segment.severity.color,
                            style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                        )
                }

                // En-route Gas, Restaurant, and Hotel stops
                ForEach(viewModel.visibleStops) { stop in
                    Annotation(stop.name, coordinate: stop.coordinate.clCoordinate, anchor: .bottom) {
                        Button {
                            viewModel.selectedStop = stop
                            viewModel.focusOn(coordinate: stop.coordinate, spanDelta: 0.12)
                        } label: {
                            StopPinView(
                                stop: stop,
                                isSelected: viewModel.selectedStop?.id == stop.id
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .annotationTitles(.hidden)
                }

                // ETA-matched weather checkpoints along the drive
                ForEach(plan.forecasts) { forecast in
                    Annotation(forecast.waypoint.localityName, coordinate: forecast.waypoint.coordinate.clCoordinate, anchor: .bottom) {
                        Button {
                            viewModel.selectedForecast = forecast
                            viewModel.focusOn(coordinate: forecast.waypoint.coordinate, spanDelta: 0.28)
                        } label: {
                            WeatherPinView(
                                forecast: forecast,
                                temperatureText: settings.formatTemperature(forecast.temperatureCelsius),
                                etaText: settings.formatTime(forecast.waypoint.eta),
                                isSelected: viewModel.selectedForecast?.id == forecast.id
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .annotationTitles(.hidden)
                }
            }
        }
        .mapStyle(viewModel.mapVisualStyle.mapStyle)
        .mapControls {
            MapCompass()
            MapScaleView()
        }
    }
}

private struct WeatherPinView: View {
    let forecast: WaypointForecast
    let temperatureText: String
    let etaText: String
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 5) {
                Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 14, weight: .semibold))

                VStack(alignment: .leading, spacing: 0) {
                    Text(temperatureText)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(etaText)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                if forecast.precipitationProbability >= 30 {
                    Text("\(forecast.precipitationProbability)%")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.cyan)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        isSelected ? Color.accentColor : forecast.effectiveSeverity.color,
                        lineWidth: isSelected ? 2.5 : 1.75
                    )
            )
            .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
            .scaleEffect(isSelected ? 1.08 : 1.0)

            Circle()
                .fill(forecast.effectiveSeverity.color)
                .frame(width: 8, height: 8)
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
        }
    }
}

private struct StopPinView: View {
    let stop: RouteStop
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(stop.category.tintColor)
                    .frame(width: isSelected ? 34 : 28, height: isSelected ? 34 : 28)
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 2)

                Image(systemName: stop.category.sfSymbol)
                    .font(.system(size: isSelected ? 14 : 12, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
    }
}
