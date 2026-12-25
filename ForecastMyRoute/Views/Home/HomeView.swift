import SwiftUI
import WidgetKit

struct HomeView: View {
    private struct ReloadKey: Equatable {
        let place: String?
        let activations: Int
    }

    let onPlanDrive: (RouteLocation?) -> Void

    @Environment(LocationService.self) private var locationService
    @Environment(PlacesStore.self) private var placesStore
    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @State private var viewModel = HomeWeatherViewModel()
    @State private var showPlaces = false
    @State private var activations = 0

    private var coordinate: Coordinate? {
        placesStore.selected?.coordinate ?? locationService.currentCoordinate
    }

    private var placeName: String {
        placesStore.selected?.displayTitle ?? locationService.currentLocationName
    }

    /// The place on screen, for the widgets to show too.
    private var widgetPlace: WidgetPlace? {
        guard let coordinate, let weather = viewModel.weather else { return nil }
        return WidgetPlace(
            name: placeName,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            timeZoneIdentifier: weather.timeZone.identifier,
            usesFahrenheit: settings.temperatureUnit == .fahrenheit
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            navbar

            ScrollView {
                VStack(spacing: 14) {
                    if let message = viewModel.errorMessage, coordinate != nil {
                        errorCard(message)
                    }

                    if coordinate == nil {
                        locationNeededCard
                    } else if let coordinate, let weather = viewModel.weather {
                        HomeWeatherContent(
                            weather: weather,
                            placeName: placeName,
                            coordinate: coordinate,
                            driveDestination: placesStore.selected,
                            onPlanDrive: onPlanDrive
                        )
                    } else if viewModel.errorMessage == nil {
                        ProgressView("Loading the forecast...")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 80)
                    }
                }
                .padding(16)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .refreshable {
                // A separate task, because redrawing the screen can cancel the pull-to-refresh one.
                await Task { await reload() }.value
            }
        }
        .background(BSColor.tertiaryBackground)
        .task(id: ReloadKey(place: coordinate?.weatherKey, activations: activations)) {
            if let coordinate {
                await viewModel.load(coordinate)
            }
        }
        .onChange(of: widgetPlace, initial: true) { _, place in
            if place?.save() == true {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            activations += 1
            if placesStore.selected == nil {
                locationService.requestLocation()
            }
        }
        .sheet(isPresented: $showPlaces) {
            PlacesSheet()
        }
    }

    private func reload() async {
        if let coordinate {
            await viewModel.load(coordinate, force: true)
        } else {
            locationService.requestLocation()
        }
    }

    private var navbar: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                    .fill(BSColor.primary)
                    .frame(width: 32, height: 32)
                Image(systemName: "cloud.sun.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)

            Text("SkylineForecast")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

            Spacer(minLength: 8)

            Button {
                showPlaces = true
            } label: {
                Label("Places", systemImage: "magnifyingglass")
            }
            .buttonStyle(BSButtonStyle(variant: .primary, size: .sm))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(BSColor.navbarBackground)
    }

    private func errorCard(_ message: String) -> some View {
        BSCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(BSColor.bodyText)
                Button {
                    Task { await reload() }
                } label: {
                    Label("Try Again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(BSButtonStyle(variant: .primary, size: .md))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
    }

    @ViewBuilder
    private var locationNeededCard: some View {
        if locationService.isLocating {
            ProgressView("Finding your location...")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 80)
        } else {
            let isDenied = locationService.authorizationStatus == .denied
                || locationService.authorizationStatus == .restricted

            BSCard(headerTitle: "Where are you?", headerIcon: "location.fill") {
                VStack(alignment: .leading, spacing: 12) {
                    Text(isDenied
                        ? "SkylineForecast can't see your location. Turn it on in Settings, or choose a place."
                        : "Your location isn't available yet. Try again, or choose a place.")
                        .font(.subheadline)
                        .foregroundStyle(BSColor.mutedText)

                    Button {
                        showPlaces = true
                    } label: {
                        Label("Choose a Place", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(BSButtonStyle(variant: .primary, size: .md, fullWidth: true))

                    Button {
                        if isDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        } else {
                            locationService.requestLocation()
                        }
                    } label: {
                        Label(isDenied ? "Open Settings" : "Use My Location", systemImage: "location.fill")
                    }
                    .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .md, fullWidth: true))
                }
                .padding(16)
            }
        }
    }
}
