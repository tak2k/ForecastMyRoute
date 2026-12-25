import SwiftData
import SwiftUI

struct RoutePlannerView: View {
    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings
    @Environment(LocationService.self) private var locationService
    @Environment(PlusStore.self) private var plus
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @Query(sort: \SavedTrip.lastUsedAt, order: .reverse) private var savedTrips: [SavedTrip]

    @State private var isRouteDetailsOpen: Bool = true
    @State private var showsRouteRadar = false

    private var isRegularWidth: Bool {
        horizontalSizeClass == .regular
    }

    var body: some View {
        @Bindable var bindableVM = viewModel

        VStack(spacing: 0) {
            bootstrapNavbar

            ZStack(alignment: .top) {
                RouteMapView()

                if isRegularWidth {
                    regularOverlayLayout
                } else {
                    compactOverlayLayout
                }

                if viewModel.isLoadingRoute {
                    loadingBanner
                        .padding(.top, 14)
                }
            }
        }
        .background(BSColor.tertiaryBackground)
        .fullScreenCover(isPresented: $showsRouteRadar) {
            if let plan = viewModel.routePlan {
                RouteRadarScreen(plan: plan)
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

    // MARK: - Bootstrap Dark Navbar (.navbar.navbar-dark.bg-dark)

    private var bootstrapNavbar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                        .fill(BSColor.primary)
                        .frame(width: 32, height: 32)
                    Image(systemName: "cloud.sun.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("SkylineForecast")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)

                    if let origin = viewModel.origin, let destination = viewModel.destination {
                        Text("\(origin.displayTitle) → \(destination.displayTitle)")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                    } else {
                        Text("En-route weather & road stops")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.68))
                    }
                }
            }

            Spacer(minLength: 8)

            Button {
                viewModel.showSearchSheet = true
            } label: {
                Label(
                    viewModel.routePlan == nil ? "Plan Route" : "Edit Route",
                    systemImage: "magnifyingglass"
                )
            }
            .buttonStyle(BSButtonStyle(variant: .primary, size: .sm))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(BSColor.navbarBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(height: 1)
        }
    }

    // MARK: - iPad / Regular Width Overlay Layout

    private var regularOverlayLayout: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 10) {
                if let plan = viewModel.routePlan {
                    stopFilterToolbar
                    collapsibleRouteDetails(plan: plan, openHeight: .infinity)
                } else {
                    emptyWelcomeCard
                }
            }
            .frame(width: 396)
            .padding(.top, 12)
            .padding(.leading, 14)
            .padding(.bottom, 14)

            Spacer()

            mapFloatingControls
                .padding(.top, 12)
                .padding(.trailing, 14)
        }
    }

    // MARK: - iPhone / Compact Width Overlay Layout

    private var compactOverlayLayout: some View {
        VStack(spacing: 10) {
            if viewModel.routePlan != nil {
                HStack(spacing: 8) {
                    stopFilterToolbar
                    Spacer(minLength: 0)
                    routeRadarButton
                    mapStyleMenuButton
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
            }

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

    // MARK: - Stop Filter Button Group (.btn-group)

    private var stopFilterToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(StopCategory.allCases) { category in
                    let isActive = viewModel.enabledStopCategories.contains(category)
                    let count = viewModel.stopsByCategory[category]?.count ?? 0

                    Button {
                        viewModel.toggleStopCategory(category, settings: settings)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: category.sfSymbol)
                                .font(.caption2.weight(.bold))
                            Text(category.shortName)
                                .font(.caption.weight(.semibold))
                            if isActive && count > 0 {
                                Text("\(count)")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(.white.opacity(0.26), in: RoundedRectangle(cornerRadius: BSRadius.sm, style: .continuous))
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .foregroundStyle(isActive ? .white : BSColor.bodyText)
                        .background(
                            isActive ? category.tintColor : BSColor.bodyBackground,
                            in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                                .stroke(isActive ? category.tintColor : BSColor.border, lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
                    }
                    .buttonStyle(.plain)
                }

                if viewModel.isLoadingStops {
                    ProgressView()
                        .controlSize(.small)
                        .padding(7)
                        .background(BSColor.bodyBackground, in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                                .stroke(BSColor.border, lineWidth: 1)
                        )
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Map Controls (Bootstrap Vertical Button Group)

    private var mapFloatingControls: some View {
        VStack(spacing: 0) {
            mapStyleMenuButton

            if viewModel.routePlan != nil {
                Divider().overlay(BSColor.border)
                routeRadarButton
                Divider().overlay(BSColor.border)

                Button {
                    viewModel.recenterOnRoute()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BSColor.bodyText)
                        .frame(width: 38, height: 38)
                        .background(BSColor.bodyBackground)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fit entire route on map")
            }

            if let current = locationService.currentCoordinate {
                Divider().overlay(BSColor.border)

                Button {
                    viewModel.focusOn(coordinate: current, spanDelta: 0.25)
                } label: {
                    Image(systemName: "location.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BSColor.primary)
                        .frame(width: 38, height: 38)
                        .background(BSColor.bodyBackground)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Center on current location")
            }
        }
        .frame(width: 38)
        .clipShape(RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                .stroke(BSColor.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
    }

    private var routeRadarButton: some View {
        Button {
            if plus.isPlus {
                showsRouteRadar = true
            } else {
                plus.requestedFeature = .routeRadar
            }
        } label: {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(BSColor.primary)
                .frame(width: 38, height: 38)
                .background(BSColor.bodyBackground, in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                        .stroke(BSColor.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Radar on your route")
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
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(BSColor.bodyText)
                .frame(width: 38, height: 38)
                .background(BSColor.bodyBackground, in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                        .stroke(BSColor.border, lineWidth: 1)
                )
        }
        .accessibilityLabel("Change map style")
    }

    // MARK: - Empty Welcome Card (.card + .list-group)

    private var emptyWelcomeCard: some View {
        BSCard(headerTitle: "Map Your Drive & Weather", headerIcon: "map.fill") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Check ETA-matched weather forecasts, severe alerts, and nearby gas stations, restaurants, and hotels along your drive.")
                    .font(.caption)
                    .foregroundStyle(BSColor.mutedText)

                Button {
                    viewModel.showSearchSheet = true
                } label: {
                    Label("Start Planning a Drive", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill")
                }
                .buttonStyle(BSButtonStyle(variant: .primary, size: .md, fullWidth: true))

                VStack(alignment: .leading, spacing: 6) {
                    Text("SAMPLE ROAD TRIPS")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BSColor.mutedText)

                    VStack(spacing: 0) {
                        ForEach(Array(SampleRoutePreset.presets.enumerated()), id: \.element.id) { index, preset in
                            Button {
                                viewModel.loadPreset(preset, settings: settings)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(preset.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(BSColor.bodyText)
                                        Text(preset.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(BSColor.mutedText)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(BSColor.primary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(BSColor.bodyBackground)
                            }
                            .buttonStyle(.plain)

                            if index < SampleRoutePreset.presets.count - 1 {
                                Divider().overlay(BSColor.border)
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                            .stroke(BSColor.border, lineWidth: 1)
                    )
                }
            }
            .padding(14)
        }
    }

    // MARK: - Compact Bottom Drawer (iPhone Bootstrap Card)

    private func compactBottomDrawer(plan: RoutePlan) -> some View {
        collapsibleRouteDetails(plan: plan, openHeight: 420)
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
    }

    /// The route details with a bar on top that shrinks them to one line, leaving the map in view.
    private func collapsibleRouteDetails(plan: RoutePlan, openHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    isRouteDetailsOpen.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    if isRouteDetailsOpen {
                        Text("Route Details")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BSColor.mutedText)
                    } else {
                        BSBadge(
                            text: plan.overallSeverity.label,
                            icon: plan.overallSeverity.badgeIcon,
                            variant: plan.overallSeverity.bsVariant
                        )
                        Text("\(settings.formatDuration(plan.expectedTravelTimeSeconds)) · ETA \(settings.formatDayAndTime(plan.arrivalDate))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(BSColor.bodyText)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(isRouteDetailsOpen ? "Hide" : "Show")
                        .font(.caption.weight(.semibold))
                    Image(systemName: isRouteDetailsOpen ? "chevron.down" : "chevron.up")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(BSColor.primary)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(BSColor.tertiaryBackground)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isRouteDetailsOpen ? "Hides the route details" : "Shows the route details")

            Divider().overlay(BSColor.border)

            if isRouteDetailsOpen {
                routeDetailsCard(plan: plan)
                    .frame(maxHeight: openHeight)
            } else {
                // The map still shows Apple's weather, so its credit has to stay.
                AppleWeatherAttributionView()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(BSColor.tertiaryBackground)
            }
        }
        .background(BSColor.bodyBackground)
        .clipShape(RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous)
                .stroke(BSColor.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.14), radius: 10, y: -2)
    }

    // MARK: - Route Details Card (.card + .nav-tabs)

    private func routeDetailsCard(plan: RoutePlan) -> some View {
        let isSaved = savedTrip(matching: plan)?.stops.isSameTrip(as: plan.stops) ?? false

        return VStack(spacing: 0) {
            // Card summary header
            VStack(spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    BSBadge(
                        text: plan.overallSeverity.label,
                        icon: plan.overallSeverity.badgeIcon,
                        variant: plan.overallSeverity.bsVariant
                    )

                    Spacer()

                    ShareLink(item: TripSummary.text(for: plan, settings: settings)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(BSButtonStyle(variant: .secondary, outlined: true, size: .sm))
                    .accessibilityLabel("Share trip")

                    Button {
                        toggleSavedTrip(plan: plan)
                    } label: {
                        Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                    }
                    .buttonStyle(BSButtonStyle(variant: isSaved ? .primary : .secondary, outlined: !isSaved, size: .sm))
                    .accessibilityLabel(isSaved ? "Remove saved trip" : "Save trip")

                    Button {
                        NavigationHandoffService.openDrive(plan, preferredApp: settings.preferredMapsApp)
                    } label: {
                        Label("Go", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                    }
                    .buttonStyle(BSButtonStyle(variant: .success, size: .sm))
                }

                HStack {
                    Text("\(settings.formatDuration(plan.expectedTravelTimeSeconds)) · \(settings.formatDistance(plan.totalDistanceMeters))")
                    Spacer()
                    Text("ETA \(settings.formatDayAndTime(plan.arrivalDate))")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BSColor.bodyText)
                .lineLimit(1)

                HStack(spacing: 12) {
                    if let minC = plan.minTempCelsius, let maxC = plan.maxTempCelsius {
                        Label(settings.formatTemperatureRange(min: minC, max: maxC), systemImage: "thermometer.medium")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(BSColor.mutedText)
                    }

                    Label("Precip \(plan.maxPrecipitationProbability)%", systemImage: "drop.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(plan.maxPrecipitationProbability >= 50 ? BSColor.primary : BSColor.mutedText)

                    Spacer()

                    if !plan.stops.isEmpty {
                        Label("\(plan.stops.count) stop\(plan.stops.count == 1 ? "" : "s")", systemImage: "mappin.and.ellipse")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(BSColor.mutedText)
                    }
                }

                if !plan.alerts.isEmpty {
                    Button {
                        viewModel.showAlertsSheet = true
                    } label: {
                        BSAlertBanner(
                            variant: .danger,
                            title: "\(plan.alerts.count) Active Weather Alert\(plan.alerts.count == 1 ? "" : "s") En Route",
                            icon: "exclamationmark.triangle.fill",
                            trailingChevron: true
                        )
                    }
                    .buttonStyle(.plain)
                }

                if plan.alertCheckFailed {
                    BSAlertBanner(
                        variant: .warning,
                        title: "Couldn't check all weather alerts",
                        icon: "wifi.exclamationmark"
                    )
                }
            }
            .padding(12)
            .background(BSColor.tertiaryBackground)

            Divider().overlay(BSColor.border)

            // Bootstrap Nav Tabs (.nav.nav-tabs)
            bootstrapNavTabs

            Divider().overlay(BSColor.border)

            Group {
                switch viewModel.selectedSheetTab {
                case .timeline:
                    WeatherTimelineView(plan: plan)
                case .stops:
                    StopsListView(plan: plan)
                case .optimizer:
                    if plus.isPlus {
                        DepartureOptimizerView(plan: plan)
                    } else {
                        PlusLockedCard(feature: .bestTime)
                    }
                case .fuel:
                    if plus.isPlus {
                        FuelView(plan: plan)
                    } else {
                        PlusLockedCard(feature: .fuel)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BSColor.bodyBackground)

            Divider().overlay(BSColor.border)

            AppleWeatherAttributionView()
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(BSColor.tertiaryBackground)
        }
        .background(BSColor.bodyBackground)
    }

    private var bootstrapNavTabs: some View {
        HStack(spacing: 0) {
            ForEach(PlannerSheetTab.allCases) { tab in
                let isSelected = viewModel.selectedSheetTab == tab

                Button {
                    viewModel.selectedSheetTab = tab
                    if tab == .stops {
                        viewModel.ensureAllStopsLoaded(settings: settings)
                    }
                } label: {
                    VStack(spacing: 0) {
                        HStack(spacing: 5) {
                            Image(systemName: tab.icon)
                                .font(.caption2.weight(.semibold))
                            Text(tab.title)
                                .font(.caption.weight(isSelected ? .bold : .medium))
                        }
                        .foregroundStyle(isSelected ? BSColor.primary : BSColor.mutedText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(isSelected ? BSColor.bodyBackground : BSColor.tertiaryBackground)

                        Rectangle()
                            .fill(isSelected ? BSColor.primary : Color.clear)
                            .frame(height: 2.5)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .background(BSColor.tertiaryBackground)
    }

    private var loadingBanner: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .tint(BSColor.primary)
            Text(viewModel.loadingStatusText.isEmpty ? "Updating route..." : viewModel.loadingStatusText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(BSColor.bodyText)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(BSColor.bodyBackground, in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                .stroke(BSColor.primary.opacity(0.45), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }

    private func savedTrip(matching plan: RoutePlan) -> SavedTrip? {
        savedTrips.first { trip in
            trip.originName == plan.origin.name
                && trip.originSubtitle == plan.origin.subtitle
                && trip.destinationName == plan.destination.name
                && trip.destinationSubtitle == plan.destination.subtitle
        }
    }

    private func toggleSavedTrip(plan: RoutePlan) {
        if let existing = savedTrip(matching: plan) {
            if existing.stops.isSameTrip(as: plan.stops) {
                modelContext.delete(existing)
            } else {
                existing.stops = plan.stops
            }
        } else if !plus.isPlus && savedTrips.count >= PlusStore.freeSavedTrips {
            plus.requestedFeature = .trips
            return
        } else {
            let trip = SavedTrip(
                title: "\(plan.origin.displayTitle) → \(plan.destination.displayTitle)",
                origin: plan.origin,
                destination: plan.destination,
                stops: plan.stops,
                isFavorite: true
            )
            modelContext.insert(trip)
        }
        try? modelContext.save()
    }
}
