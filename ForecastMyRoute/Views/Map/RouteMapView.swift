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
                // Subtle dark road outline underneath Bootstrap severity route segments
                MapPolyline(coordinates: plan.polylineCoordinates.map(\.clCoordinate))
                    .stroke(BSColor.dark.opacity(0.32), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))

                ForEach(plan.segments) { segment in
                    MapPolyline(coordinates: segment.coordinates.map(\.clCoordinate))
                        .stroke(
                            segment.severity.color,
                            style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                        )
                }

                // Gas stations, restaurants, and hotels along the route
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

                // ETA-matched weather checkpoints along the route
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
        .onMapCameraChange(frequency: .onEnd) { context in
            viewModel.mapMoved(
                to: MapArea(
                    center: Coordinate(context.region.center),
                    latitudeDelta: context.region.span.latitudeDelta,
                    longitudeDelta: context.region.span.longitudeDelta
                ),
                settings: settings
            )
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
            HStack(spacing: 6) {
                Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 14, weight: .semibold))

                VStack(alignment: .leading, spacing: 0) {
                    Text(temperatureText)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(BSColor.bodyText)

                    Text(etaText)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(BSColor.mutedText)
                }

                if forecast.precipitationProbability >= 30 {
                    Text("\(forecast.precipitationProbability)%")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(BSColor.info, in: RoundedRectangle(cornerRadius: BSRadius.sm, style: .continuous))
                }
            }
            // The map offers less width than the label needs, which cut the rain chance to "5...".
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(BSColor.bodyBackground, in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                    .stroke(
                        isSelected ? BSColor.primary : forecast.effectiveSeverity.color,
                        lineWidth: isSelected ? 2.5 : 1.5
                    )
            )
            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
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
        ZStack {
            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                .fill(stop.category.tintColor)
                .frame(width: isSelected ? 34 : 28, height: isSelected ? 34 : 28)
                .overlay(
                    RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                        .stroke(.white, lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.22), radius: 4, y: 2)

            Image(systemName: stop.category.sfSymbol)
                .font(.system(size: isSelected ? 14 : 12, weight: .bold))
                .foregroundStyle(.white)
        }
    }
}
