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

    var body: some View {
        NavigationStack {
            List {
                Section("Route") {
                    HStack(spacing: 10) {
                        Image(systemName: "circle.inset.filled")
                            .foregroundStyle(.blue)
                        TextField("Starting location", text: $originText)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .onTapGesture { activeField = .origin }
                            .onChange(of: originText) { _, newValue in
                                if activeField == .origin {
                                    selectedOrigin = nil
                                    searchCompleter.queryFragment = newValue
                                }
                            }

                        if !originText.isEmpty {
                            Button {
                                originText = ""
                                selectedOrigin = nil
                                activeField = .origin
                                searchCompleter.clear()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 10) {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundStyle(.red)
                        TextField("Destination city or address", text: $destinationText)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .onTapGesture { activeField = .destination }
                            .onChange(of: destinationText) { _, newValue in
                                if activeField == .destination {
                                    selectedDestination = nil
                                    searchCompleter.queryFragment = newValue
                                }
                            }

                        if !destinationText.isEmpty {
                            Button {
                                destinationText = ""
                                selectedDestination = nil
                                activeField = .destination
                                searchCompleter.clear()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            useCurrentLocation()
                        } label: {
                            Label("Use Current Location", systemImage: "location.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Spacer()

                        Button {
                            swapFields()
                        } label: {
                            Label("Swap", systemImage: "arrow.up.arrow.down")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                if !searchCompleter.suggestions.isEmpty {
                    Section(activeField == .origin ? "Start Suggestions" : "Destination Suggestions") {
                        ForEach(searchCompleter.suggestions, id: \.self) { suggestion in
                            Button {
                                selectSuggestion(suggestion)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(suggestion.title)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    if !suggestion.subtitle.isEmpty {
                                        Text(suggestion.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                Section("Departure Time") {
                    DatePicker(
                        "Leave At",
                        selection: $selectedDeparture,
                        in: Date().addingTimeInterval(-300)...Date().addingTimeInterval(6 * 24 * 3600),
                        displayedComponents: [.date, .hourAndMinute]
                    )

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            quickDepartureChip("Now", date: Date())
                            quickDepartureChip("+2 hr", date: Date().addingTimeInterval(2 * 3600))
                            quickDepartureChip("+4 hr", date: Date().addingTimeInterval(4 * 3600))
                            quickDepartureChip("Tomorrow 8 AM", date: tomorrowAtEightAM())
                        }
                        .padding(.vertical, 2)
                    }
                }

                if let localError {
                    Section {
                        Text(localError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Plan Your Drive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        submitRoute()
                    } label: {
                        if isResolving {
                            ProgressView()
                        } else {
                            Text("Forecast")
                                .fontWeight(.bold)
                        }
                    }
                    .disabled(isResolving || originText.trimmingCharacters(in: .whitespaces).isEmpty || destinationText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                selectedOrigin = viewModel.origin ?? locationService.currentRouteLocation
                originText = selectedOrigin?.displayTitle ?? ""
                selectedDestination = viewModel.destination
                destinationText = selectedDestination?.displayTitle ?? ""
                selectedDeparture = max(viewModel.departureDate, Date())
                activeField = originText.isEmpty ? .origin : .destination
            }
        }
    }

    private func quickDepartureChip(_ title: String, date: Date) -> some View {
        Button {
            selectedDeparture = date
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.14), in: Capsule())
                .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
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
