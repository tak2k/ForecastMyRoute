import MapKit
import SwiftUI

struct PlacesSheet: View {
    @Environment(PlacesStore.self) private var placesStore
    @Environment(LocationService.self) private var locationService
    @Environment(PlusStore.self) private var plus
    @Environment(\.dismiss) private var dismiss

    @State private var completer = PlaceSearchCompleter(resultTypes: .address)
    @State private var searchText = ""
    @State private var isResolving = false
    @State private var errorMessage: String?
    @State private var paywallFeature: PlusFeature?

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(BSColor.danger)
                }

                if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                    savedPlaces
                } else {
                    ForEach(completer.suggestions, id: \.self) { suggestion in
                        Button {
                            choose(suggestion)
                        } label: {
                            row(title: suggestion.title, subtitle: suggestion.subtitle, icon: "mappin")
                        }
                    }
                }
            }
            .disabled(isResolving)
            .overlay {
                if isResolving { ProgressView() }
            }
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "City, ZIP code or address"
            )
            .autocorrectionDisabled()
            .onChange(of: searchText) { _, text in
                errorMessage = nil
                completer.queryFragment = text
            }
            .sheet(item: $paywallFeature) { PaywallView(feature: $0) }
            .navigationTitle("Places")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private var savedPlaces: some View {
        Button {
            placesStore.selectCurrentLocation()
            locationService.requestLocation()
            dismiss()
        } label: {
            row(
                title: "Current Location",
                subtitle: "",
                icon: "location.fill",
                isSelected: placesStore.selected == nil
            )
        }

        Section("Saved Places") {
            if placesStore.places.isEmpty {
                Text("Search for a city to add it here.")
                    .foregroundStyle(BSColor.mutedText)
            }
            ForEach(placesStore.places, id: \.self) { place in
                HStack {
                    Button {
                        placesStore.select(place)
                        dismiss()
                    } label: {
                        row(
                            title: place.displayTitle,
                            subtitle: place.subtitle,
                            icon: "mappin",
                            isSelected: placesStore.selected == place
                        )
                    }
                    Button {
                        placesStore.remove(place)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(BSColor.danger)
                            .padding(8)
                    }
                    .accessibilityLabel("Remove \(place.displayTitle)")
                }
                // Without this, tapping anywhere in the row presses both buttons.
                .buttonStyle(.borderless)
            }
        }
    }

    private func row(title: String, subtitle: String, icon: String, isSelected: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(BSColor.primary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(BSColor.bodyText)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(BSColor.mutedText)
                }
            }
            Spacer(minLength: 0)
            if isSelected {
                Image(systemName: "checkmark")
                    .foregroundStyle(BSColor.primary)
                    .accessibilityLabel("Showing now")
            }
        }
        .contentShape(Rectangle())
    }

    private func choose(_ suggestion: MKLocalSearchCompletion) {
        isResolving = true
        errorMessage = nil
        Task {
            do {
                let place = try await completer.resolve(suggestion)
                if !plus.isPlus && !placesStore.contains(place) && placesStore.places.count >= PlusStore.freeSavedPlaces {
                    paywallFeature = .places
                } else {
                    placesStore.select(place)
                    dismiss()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isResolving = false
        }
    }
}
