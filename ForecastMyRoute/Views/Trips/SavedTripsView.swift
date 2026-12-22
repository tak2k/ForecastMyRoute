import SwiftData
import SwiftUI

struct SavedTripsView: View {
    let onSelectTrip: () -> Void

    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \SavedTrip.lastUsedAt, order: .reverse) private var trips: [SavedTrip]

    var body: some View {
        VStack(spacing: 0) {
            // Bootstrap Dark Navbar
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "bookmark.fill")
                        .foregroundStyle(BSColor.primary)
                    Text("Saved Trips")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }

                Spacer()

                BSBadge(text: "\(trips.count)", variant: .primary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(BSColor.navbarBackground)

            ScrollView {
                if trips.isEmpty {
                    BSCard(headerTitle: "No Saved Drives Yet", headerIcon: "bookmark.slash") {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Bookmark any planned drive from the Route tab to re-check live weather along that route with one tap.")
                                .font(.subheadline)
                                .foregroundStyle(BSColor.mutedText)

                            Button {
                                onSelectTrip()
                                viewModel.showSearchSheet = true
                            } label: {
                                Label("Plan a Drive", systemImage: "plus.circle.fill")
                            }
                            .buttonStyle(BSButtonStyle(variant: .primary, size: .md, fullWidth: true))
                        }
                        .padding(16)
                    }
                    .padding(16)
                } else {
                    BSCard(headerTitle: "Your Saved Routes", headerIcon: "road.lanes") {
                        VStack(spacing: 0) {
                            ForEach(Array(trips.enumerated()), id: \.element.id) { index, trip in
                                HStack(spacing: 12) {
                                    Button {
                                        trip.lastUsedAt = Date()
                                        try? modelContext.save()
                                        viewModel.loadSavedTrip(trip, settings: settings)
                                        onSelectTrip()
                                    } label: {
                                        HStack(spacing: 12) {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                                                    .fill((trip.isFavorite ? BSColor.warning : BSColor.primary).opacity(0.16))
                                                    .frame(width: 38, height: 38)
                                                Image(systemName: trip.isFavorite ? "star.fill" : "road.lanes")
                                                    .foregroundStyle(trip.isFavorite ? BSColor.warning : BSColor.primary)
                                            }

                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(trip.title)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(BSColor.bodyText)
                                                    .lineLimit(1)

                                                Text("Updated \(trip.lastUsedAt.formatted(.relative(presentation: .named)))")
                                                    .font(.caption)
                                                    .foregroundStyle(BSColor.mutedText)
                                            }

                                            Spacer()
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        deleteTrip(trip)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(BSButtonStyle(variant: .danger, outlined: true, size: .sm))
                                    .accessibilityLabel("Delete \(trip.title)")
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .background(BSColor.bodyBackground)

                                if index < trips.count - 1 {
                                    Divider().overlay(BSColor.border)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .background(BSColor.tertiaryBackground)
        }
    }

    private func deleteTrip(_ trip: SavedTrip) {
        modelContext.delete(trip)
        try? modelContext.save()
    }
}
