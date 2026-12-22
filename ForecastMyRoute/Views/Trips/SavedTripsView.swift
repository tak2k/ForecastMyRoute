import SwiftData
import SwiftUI

struct SavedTripsView: View {
    let onSelectTrip: () -> Void

    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \SavedTrip.lastUsedAt, order: .reverse) private var trips: [SavedTrip]

    var body: some View {
        NavigationStack {
            Group {
                if trips.isEmpty {
                    ContentUnavailableView {
                        Label("No Saved Drives Yet", systemImage: "bookmark.slash")
                    } description: {
                        Text("Bookmark any planned drive from the Route tab to check live weather along that route in one tap.")
                    } actions: {
                        Button("Plan a Drive") {
                            onSelectTrip()
                            viewModel.showSearchSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(trips) { trip in
                            Button {
                                trip.lastUsedAt = Date()
                                try? modelContext.save()
                                viewModel.loadSavedTrip(trip, settings: settings)
                                onSelectTrip()
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill(Color.accentColor.opacity(0.14))
                                            .frame(width: 40, height: 40)
                                        Image(systemName: trip.isFavorite ? "star.fill" : "road.lanes")
                                            .foregroundStyle(trip.isFavorite ? .orange : Color.accentColor)
                                    }

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(trip.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)

                                        Text("Updated \(trip.lastUsedAt.formatted(.relative(presentation: .named)))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete(perform: deleteTrips)
                    }
                }
            }
            .navigationTitle("Saved Trips")
        }
    }

    private func deleteTrips(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(trips[index])
        }
        try? modelContext.save()
    }
}
