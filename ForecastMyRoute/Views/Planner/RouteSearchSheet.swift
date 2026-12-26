import MapKit
import SwiftUI

struct RouteSearchSheet: View {
    private enum ActiveField {
        case origin
        case destination
    }

    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings
    @Environment(LocationService.self) private var locationService
    @Environment(PlusStore.self) private var plus
    @Environment(\.dismiss) private var dismiss

    @State private var searchCompleter = PlaceSearchCompleter()
    @State private var originText: String = ""
    @State private var destinationText: String = ""
    @State private var selectedOrigin: RouteLocation?
    @State private var selectedDestination: RouteLocation?
    @State private var selectedDeparture: Date = Date()
    @State private var activeField: ActiveField = .destination
    @State private var isResolving: Bool = false
    @State private var localError: String?
    @State private var paywallFeature: PlusFeature?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Route Input Card
                    BSCard(headerTitle: "Route Endpoints", headerIcon: "point.topleft.down.to.point.bottomright.curvepath.fill") {
                        VStack(spacing: 10) {
                            BSInputGroup(
                                icon: "circle.inset.filled",
                                iconColor: BSColor.primary,
                                clearAction: originText.isEmpty ? nil : {
                                    originText = ""
                                    selectedOrigin = nil
                                    activeField = .origin
                                    searchCompleter.clear()
                                }
                            ) {
                                TextField("Starting location", text: $originText)
                                    .textInputAutocapitalization(.words)
                                    .autocorrectionDisabled()
                                    .onTapGesture { activeField = .origin }
                                    .onChange(of: originText) { _, newValue in
                                        // Ignore changes made by picking a place; only typing clears it.
                                        guard newValue != selectedOrigin?.displayTitle else { return }
                                        activeField = .origin
                                        selectedOrigin = nil
                                        searchCompleter.queryFragment = newValue
                                    }
                            }

                            BSInputGroup(
                                icon: "mappin.and.ellipse",
                                iconColor: BSColor.danger,
                                clearAction: destinationText.isEmpty ? nil : {
                                    destinationText = ""
                                    selectedDestination = nil
                                    activeField = .destination
                                    searchCompleter.clear()
                                }
                            ) {
                                TextField("Destination city or address", text: $destinationText)
                                    .textInputAutocapitalization(.words)
                                    .autocorrectionDisabled()
                                    .onTapGesture { activeField = .destination }
                                    .onChange(of: destinationText) { _, newValue in
                                        guard newValue != selectedDestination?.displayTitle else { return }
                                        activeField = .destination
                                        selectedDestination = nil
                                        searchCompleter.queryFragment = newValue
                                    }
                            }

                            HStack(spacing: 8) {
                                Button {
                                    useCurrentLocation()
                                } label: {
                                    Label("Current Location", systemImage: "location.fill")
                                }
                                .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .sm))

                                Spacer()

                                Button {
                                    swapFields()
                                } label: {
                                    Label("Swap", systemImage: "arrow.up.arrow.down")
                                }
                                .buttonStyle(BSButtonStyle(variant: .secondary, outlined: true, size: .sm))
                            }
                        }
                        .padding(14)
                    }

                    // Autocomplete Suggestions (.list-group)
                    if !searchCompleter.suggestions.isEmpty {
                        BSCard(
                            headerTitle: activeField == .origin ? "Start Suggestions" : "Destination Suggestions",
                            headerIcon: "magnifyingglass"
                        ) {
                            VStack(spacing: 0) {
                                ForEach(Array(searchCompleter.suggestions.enumerated()), id: \.element) { index, suggestion in
                                    Button {
                                        selectSuggestion(suggestion)
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(suggestion.title)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(BSColor.bodyText)
                                                if !suggestion.subtitle.isEmpty {
                                                    Text(suggestion.subtitle)
                                                        .font(.caption)
                                                        .foregroundStyle(BSColor.mutedText)
                                                }
                                            }
                                            Spacer()
                                            Image(systemName: "arrow.up.left")
                                                .font(.caption)
                                                .foregroundStyle(BSColor.primary)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                    }
                                    .buttonStyle(.plain)

                                    if index < searchCompleter.suggestions.count - 1 {
                                        Divider().overlay(BSColor.border)
                                    }
                                }
                            }
                        }
                    }

                    // Departure Time Card
                    BSCard(headerTitle: "Departure Time", headerIcon: "clock.fill") {
                        VStack(alignment: .leading, spacing: 12) {
                            DatePicker(
                                "Leave At",
                                selection: $selectedDeparture,
                                in: Date().addingTimeInterval(-300)...Date().addingTimeInterval(6 * 24 * 3600),
                                displayedComponents: [.date, .hourAndMinute]
                            )
                            .font(.subheadline.weight(.medium))

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    quickDepartureChip("Now", date: Date())
                                    quickDepartureChip("+2 hr", date: Date().addingTimeInterval(2 * 3600))
                                    quickDepartureChip("+4 hr", date: Date().addingTimeInterval(4 * 3600))
                                    quickDepartureChip("Tomorrow 8 AM", date: tomorrowAtEightAM())
                                }
                            }
                        }
                        .padding(14)
                    }

                    if let localError {
                        BSAlertBanner(
                            variant: .danger,
                            title: "Route Lookup Error",
                            message: localError,
                            icon: "exclamationmark.octagon.fill"
                        )
                    }

                    Button {
                        submitRoute()
                    } label: {
                        HStack(spacing: 8) {
                            if isResolving {
                                ProgressView()
                                    .tint(.white)
                                    .controlSize(.small)
                            } else {
                                Image(systemName: "cloud.sun.fill")
                            }
                            Text(isResolving ? "Finding Route..." : "Forecast My Route")
                        }
                    }
                    .buttonStyle(BSButtonStyle(variant: .primary, size: .lg, fullWidth: true))
                    .disabled(isResolving || originText.trimmingCharacters(in: .whitespaces).isEmpty || destinationText.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity((isResolving || originText.trimmingCharacters(in: .whitespaces).isEmpty || destinationText.trimmingCharacters(in: .whitespaces).isEmpty) ? 0.6 : 1.0)

                    if !plus.isPlus {
                        Text("\(plus.routesLeft()) of \(PlusStore.freeRoutesPerMonth) free route forecasts left this month")
                            .font(.caption)
                            .foregroundStyle(BSColor.mutedText)
                    }

                    if viewModel.routePlan == nil && destinationText.isEmpty {
                        sampleTrips
                    }
                }
                .padding(14)
            }
            .background(BSColor.tertiaryBackground)
            .sheet(item: $paywallFeature) { PaywallView(feature: $0) }
            .navigationTitle("Plan Your Drive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                selectedOrigin = viewModel.origin ?? locationService.currentRouteLocation
                originText = selectedOrigin?.displayTitle ?? ""
                selectedDestination = viewModel.suggestedDestination ?? viewModel.destination
                viewModel.suggestedDestination = nil
                destinationText = selectedDestination?.displayTitle ?? ""
                selectedDeparture = max(viewModel.departureDate, Date())
                activeField = originText.isEmpty ? .origin : .destination
            }
        }
    }

    private var sampleTrips: some View {
        BSCard(headerTitle: "Or Try a Sample Trip", headerIcon: "car.fill") {
            VStack(spacing: 0) {
                ForEach(Array(SampleRoutePreset.presets.enumerated()), id: \.element.id) { index, preset in
                    Button {
                        viewModel.loadPreset(preset, settings: settings)
                        dismiss()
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
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < SampleRoutePreset.presets.count - 1 {
                        Divider().overlay(BSColor.border)
                    }
                }
            }
        }
    }

    private func quickDepartureChip(_ title: String, date: Date) -> some View {
        Button(title) {
            selectedDeparture = date
        }
        .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .sm))
    }

    private func useCurrentLocation() {
        locationService.requestLocation()
        if let current = locationService.currentRouteLocation {
            selectedOrigin = current
            originText = current.displayTitle
            activeField = .destination
            searchCompleter.clear()
        } else {
            localError = "Location is not available yet. Grant location permission in Settings or type your starting city."
        }
    }

    private func swapFields() {
        let tempLoc = selectedOrigin
        selectedOrigin = selectedDestination
        selectedDestination = tempLoc

        let tempText = originText
        originText = destinationText
        destinationText = tempText
        searchCompleter.clear()
    }

    private func selectSuggestion(_ suggestion: MKLocalSearchCompletion) {
        isResolving = true
        localError = nil
        let targetField = activeField

        Task {
            do {
                let resolved = try await searchCompleter.resolve(suggestion)
                if targetField == .origin {
                    selectedOrigin = resolved
                    originText = resolved.displayTitle
                    activeField = .destination
                } else {
                    selectedDestination = resolved
                    destinationText = resolved.displayTitle
                }
                searchCompleter.clear()
            } catch {
                localError = error.localizedDescription
            }
            isResolving = false
        }
    }

    private func submitRoute() {
        isResolving = true
        localError = nil

        Task {
            do {
                let finalOrigin: RouteLocation
                if let selectedOrigin {
                    finalOrigin = selectedOrigin
                } else {
                    finalOrigin = try await searchCompleter.search(query: originText)
                }

                let finalDestination: RouteLocation
                if let selectedDestination {
                    finalDestination = selectedDestination
                } else {
                    finalDestination = try await searchCompleter.search(query: destinationText)
                }

                if let feature = plus.blockedFeature(from: finalOrigin, to: finalDestination, departure: selectedDeparture) {
                    // Keep what was resolved, so subscribing leads straight back to this trip.
                    selectedOrigin = finalOrigin
                    selectedDestination = finalDestination
                    paywallFeature = feature
                    isResolving = false
                    return
                }

                viewModel.origin = finalOrigin
                viewModel.destination = finalDestination
                viewModel.departureDate = selectedDeparture
                viewModel.planRoute(settings: settings)
                dismiss()
            } catch {
                localError = error.localizedDescription
            }
            isResolving = false
        }
    }

    private func tomorrowAtEightAM() -> Date {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        return calendar.date(bySettingHour: 8, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }
}
