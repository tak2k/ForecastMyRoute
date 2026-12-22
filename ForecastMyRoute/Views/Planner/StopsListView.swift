import SwiftUI

struct StopsListView: View {
    let plan: RoutePlan

    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings

    @State private var selectedCategoryFilter: StopCategory? = nil

    private var filteredStops: [RouteStop] {
        if let filter = selectedCategoryFilter {
            return viewModel.visibleStops.filter { $0.category == filter }
        }
        return viewModel.visibleStops
    }

    var body: some View {
        VStack(spacing: 8) {
            // Category filter chips inside list
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterChip(title: "All (\(viewModel.visibleStops.count))", isSelected: selectedCategoryFilter == nil) {
                        selectedCategoryFilter = nil
                    }

                    ForEach(StopCategory.allCases) { category in
                        let isEnabled = viewModel.enabledStopCategories.contains(category)
                        let count = viewModel.stopsByCategory[category]?.count ?? 0
                        filterChip(
                            title: "\(category.shortName) (\(count))",
                            icon: category.sfSymbol,
                            tint: category.tintColor,
                            isSelected: selectedCategoryFilter == category
                        ) {
                            if !isEnabled {
                                viewModel.toggleStopCategory(category, settings: settings)
                            }
                            selectedCategoryFilter = (selectedCategoryFilter == category) ? nil : category
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)
            }

            if viewModel.isLoadingStops && filteredStops.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("Searching gas stations, restaurants & hotels along your route...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else if filteredStops.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "mappin.slash")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("No stops found within \(settings.formatDistance(settings.maxDetourMeters)) of the route.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Search Along Route") {
                        viewModel.ensureAllStopsLoaded(settings: settings)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredStops) { stop in
                            stopRow(stop)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                }
            }
        }
    }

    private func filterChip(
        title: String,
        icon: String? = nil,
        tint: Color = .accentColor,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption2.weight(.semibold))
                }
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .foregroundStyle(isSelected ? .white : .primary)
            .background(
                isSelected ? AnyShapeStyle(tint) : AnyShapeStyle(Color(.secondarySystemBackground)),
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
    }

    private func stopRow(_ stop: RouteStop) -> some View {
        Button {
            viewModel.selectedStop = stop
            viewModel.focusOn(coordinate: stop.coordinate, spanDelta: 0.12)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(stop.category.tintColor.opacity(0.16))
                        .frame(width: 40, height: 40)
                    Image(systemName: stop.category.sfSymbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(stop.category.tintColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(stop.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(stop.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Text("At \(settings.formatDistance(stop.distanceAlongRouteMeters))")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)

                        Text("+\(settings.formatDistance(stop.distanceFromRouteMeters)) off route")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)

                        if let forecast = stop.nearestForecast {
                            HStack(spacing: 2) {
                                Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                                    .symbolRenderingMode(.multicolor)
                                Text(settings.formatTemperature(forecast.temperatureCelsius))
                            }
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.primary)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(settings.formatTime(stop.estimatedArrival))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Button {
                        NavigationHandoffService.openDirections(
                            from: plan.origin,
                            to: stop.coordinate,
                            destinationName: stop.name,
                            preferredApp: settings.preferredMapsApp
                        )
                    } label: {
                        Image(systemName: "arrow.triangle.turn.up.right.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Navigate to \(stop.name)")
                }
            }
            .padding(10)
            .background(Color(.secondarySystemBackground).opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
