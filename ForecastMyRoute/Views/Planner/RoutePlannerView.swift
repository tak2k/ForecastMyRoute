import SwiftData
import SwiftUI

struct RoutePlannerView: View {
    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings
    @Environment(LocationService.self) private var locationService
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @Query(sort: \SavedTrip.lastUsedAt, order: .reverse) private var savedTrips: [SavedTrip]

    @State private var isCompactDrawerExpanded: Bool = false

    private var isRegularWidth: Bool {
        horizontalSizeClass == .regular
    }

    var body: some View {
        @Bindable var bindableVM = viewModel

        ZStack(alignment: .top) {
            RouteMapView()
                .ignoresSafeArea(edges: .top)

            if isRegularWidth {
                regularOverlayLayout
            } else {
                compactOverlayLayout
            }

            if viewModel.isLoadingRoute {
                loadingBanner
                    .padding(.top, isRegularWidth ? 20 : 132)
            }
        }
        .sheet(isPresented: $bindableVM.showSearchSheet) {
            RouteSearchSheet()
        }
        .sheet(item: $bindableVM.selectedForecast) { forecast in
            CheckpointDetailSheet(forecast: forecast)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $bindableVM.selectedStop) { stop in
            StopDetailSheet(stop: stop)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $bindableVM.showAlertsSheet) {
            if let plan = viewModel.routePlan {
                RouteAlertsSheet(alerts: plan.alerts)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
        .alert(
            "Unable to Plan Route",
            isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - iPad / Regular Width Overlay Layout

    private var regularOverlayLayout: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 12) {
                searchHeaderCard

                if let plan = viewModel.routePlan {
                    stopFilterPills
                    routeDetailsCard(plan: plan)
                        .frame(maxHeight: .infinity)
                } else {
                    emptyWelcomeCard
                }
            }
            .frame(width: 390)
            .padding(.top, 12)
            .padding(.leading, 16)
            .padding(.bottom, 16)

            Spacer()

            mapFloatingControls
                .padding(.top, 12)
                .padding(.trailing, 16)
        }
    }

    // MARK: - iPhone / Compact Width Overlay Layout

    private var compactOverlayLayout: some View {
        VStack(spacing: 10) {
            VStack(spacing: 8) {
                searchHeaderCard

                if viewModel.routePlan != nil {
                    HStack(spacing: 8) {
                        stopFilterPills
                        Spacer(minLength: 0)
                        mapStyleMenuButton
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            Spacer()

            if let plan = viewModel.routePlan {
                compactBottomDrawer(plan: plan)
            } else {
                emptyWelcomeCard
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
            }
        }
    }

    // MARK: - Floating Route Header

    private var searchHeaderCard: some View {
        Button {
            viewModel.showSearchSheet = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.15))
                        .frame(width: 40, height: 40)
                    Image(systemName: "road.lanes.curved.right")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    if let origin = viewModel.origin, let destination = viewModel.destination {
                        Text("\(origin.displayTitle) → \(destination.displayTitle)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        Text("Depart \(settings.formatDayAndTime(viewModel.departureDate))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("ForecastMyRoute")
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Text("Tap to enter start, destination & departure time")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .padding(8)
                    .background(Color.accentColor.opacity(0.12), in: Circle())
            }
            .padding(12)
            .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Stop Filter Pills (Gas, Restaurants, Hotels)

    private var stopFilterPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(StopCategory.allCases) { category in
                    let isActive = viewModel.enabledStopCategories.contains(category)
                    let count = viewModel.stopsByCategory[category]?.count ?? 0

                    Button {
                        viewModel.toggleStopCategory(category, settings: settings)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: category.sfSymbol)
                                .font(.caption.weight(.semibold))
                            Text(category.shortName)
                                .font(.caption.weight(.semibold))
                            if isActive && count > 0 {
                                Text("\(count)")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(.white.opacity(0.25), in: Capsule())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .foregroundStyle(isActive ? .white : .primary)
                        .background(
                            isActive ? AnyShapeStyle(category.tintColor) : AnyShapeStyle(.ultraThickMaterial),
                            in: Capsule()
                        )
                        .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
                    }
                    .buttonStyle(.plain)
                }

                if viewModel.isLoadingStops {
                    ProgressView()
                        .controlSize(.small)
                        .padding(8)
                        .background(.ultraThickMaterial, in: Circle())
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Map Controls

    private var mapFloatingControls: some View {
        VStack(spacing: 10) {
            mapStyleMenuButton

            if viewModel.routePlan != nil {
                Button {
                    viewModel.recenterOnRoute()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 40, height: 40)
                        .background(.ultraThickMaterial, in: Circle())
                        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fit entire route on map")
            }

            if let current = locationService.currentCoordinate {
                Button {
                    viewModel.focusOn(coordinate: current, spanDelta: 0.25)
                } label: {
                    Image(systemName: "location.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 40, height: 40)
                        .background(.ultraThickMaterial, in: Circle())
                        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Center on current location")
            }
        }
    }

    private var mapStyleMenuButton: some View {
        Menu {
            ForEach(MapVisualStyle.allCases) { style in
                Button {
                    viewModel.mapVisualStyle = style
                } label: {
                    Label(
                        style.title,
                        systemImage: viewModel.mapVisualStyle == style ? "checkmark" : "map"
                    )
                }
            }
        } label: {
            Image(systemName: "map.fill")
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 38, height: 38)
                .background(.ultraThickMaterial, in: Circle())
                .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
        }
        .accessibilityLabel("Change map style")
    }

    // MARK: - Empty Welcome Card

    private var emptyWelcomeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Map Your Drive & Weather")
                    .font(.title3.bold())
                Text("See ETA-matched forecasts, severe weather alerts, and gas, food, and hotel stops along your route.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button {
                viewModel.showSearchSheet = true
            } label: {
                Label("Plan a Drive", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Text("TRY A SAMPLE ROAD TRIP")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)

                ForEach(SampleRoutePreset.presets) { preset in
                    Button {
                        viewModel.loadPreset(preset, settings: settings)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(preset.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(10)
                        .background(Color(.secondarySystemBackground).opacity(0.75), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
    }

    // MARK: - Compact Bottom Drawer (iPhone)

    private func compactBottomDrawer(plan: RoutePlan) -> some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    isCompactDrawerExpanded.toggle()
                }
            } label: {
                VStack(spacing: 6) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.45))
                        .frame(width: 40, height: 5)
                        .padding(.top, 8)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)

            routeDetailsCard(plan: plan, compactMode: true)
                .frame(maxHeight: isCompactDrawerExpanded ? 460 : 210)
        }
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 16, y: -2)
        .padding(.horizontal, 8)
        .padding(.bottom, 6)
    }

    // MARK: - Route Details Card (Shared by iPad Sidebar & iPhone Drawer)

    private func routeDetailsCard(plan: RoutePlan, compactMode: Bool = false) -> some View {
        @Bindable var bindableVM = viewModel
        let isSaved = isTripAlreadySaved(plan: plan)

        return VStack(spacing: 10) {
            // Summary metrics header
            VStack(spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    Label(plan.overallSeverity.label, systemImage: plan.overallSeverity.badgeIcon)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(plan.overallSeverity.color, in: Capsule())

                    Text("\(settings.formatDuration(plan.expectedTravelTimeSeconds)) • \(settings.formatDistance(plan.totalDistanceMeters))")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)

                    Spacer()

                    Button {
                        saveCurrentTrip(plan: plan)
                    } label: {
                        Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSaved ? Color.accentColor : .secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Save trip")

                    Button {
                        NavigationHandoffService.openDirections(
                            from: plan.origin,
                            to: plan.destination.coordinate,
                            destinationName: plan.destination.displayTitle,
                            preferredApp: settings.preferredMapsApp
                        )
                    } label: {
                        Label("Go", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.accentColor, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 14) {
                    if let minC = plan.minTempCelsius, let maxC = plan.maxTempCelsius {
                        Label(settings.formatTemperatureRange(min: minC, max: maxC), systemImage: "thermometer.medium")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    Label("Peak precip \(plan.maxPrecipitationProbability)%", systemImage: "drop.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(plan.maxPrecipitationProbability >= 50 ? .cyan : .secondary)

                    Spacer()

                    Text("ETA \(settings.formatTime(plan.arrivalDate))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                if !plan.alerts.isEmpty {
                    Button {
                        viewModel.showAlertsSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.white)
                            Text("\(plan.alerts.count) Active Weather Alert\(plan.alerts.count == 1 ? "" : "s") En Route")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.red.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, compactMode ? 6 : 14)

            // Segmented tab bar
            Picker("Route Section", selection: $bindableVM.selectedSheetTab) {
                ForEach(PlannerSheetTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .onChange(of: viewModel.selectedSheetTab) { _, newTab in
                if newTab == .stops {
                    viewModel.ensureAllStopsLoaded(settings: settings)
                }
            }

            Divider()

            // Content body
            Group {
                switch viewModel.selectedSheetTab {
                case .timeline:
                    WeatherTimelineView(plan: plan)
                case .stops:
                    StopsListView(plan: plan)
                case .optimizer:
                    DepartureOptimizerView(plan: plan)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(
            compactMode
                ? AnyShapeStyle(Color.clear)
                : AnyShapeStyle(.ultraThickMaterial),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .shadow(color: compactMode ? .clear : .black.opacity(0.16), radius: 14, y: 6)
    }

    private var loadingBanner: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
            Text(viewModel.loadingStatusText.isEmpty ? "Updating route..." : viewModel.loadingStatusText)
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThickMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }

    private func isTripAlreadySaved(plan: RoutePlan) -> Bool {
        savedTrips.contains { trip in
            trip.originName == plan.origin.name && trip.destinationName == plan.destination.name
        }
    }

    private func saveCurrentTrip(plan: RoutePlan) {
        if let existing = savedTrips.first(where: {
            $0.originName == plan.origin.name && $0.destinationName == plan.destination.name
        }) {
            existing.lastUsedAt = Date()
            existing.isFavorite.toggle()
        } else {
            let trip = SavedTrip(
                title: "\(plan.origin.displayTitle) → \(plan.destination.displayTitle)",
                origin: plan.origin,
                destination: plan.destination,
                isFavorite: true
            )
            modelContext.insert(trip)
        }
        try? modelContext.save()
    }
}
