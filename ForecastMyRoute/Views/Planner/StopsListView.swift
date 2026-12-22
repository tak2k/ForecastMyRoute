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
        VStack(spacing: 0) {
            // Bootstrap Button Group Filter Bar
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    filterButton(
                        title: "All (\(viewModel.visibleStops.count))",
                        tint: BSColor.primary,
                        isSelected: selectedCategoryFilter == nil
                    ) {
                        selectedCategoryFilter = nil
                    }

                    ForEach(StopCategory.allCases) { category in
                        let isEnabled = viewModel.enabledStopCategories.contains(category)
                        let count = viewModel.stopsByCategory[category]?.count ?? 0
                        filterButton(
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
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(BSColor.tertiaryBackground)

            Divider().overlay(BSColor.border)

            if viewModel.isLoadingStops && filteredStops.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(BSColor.primary)
                    Text("Searching gas stations, restaurants & hotels along your route...")
                        .font(.caption)
                        .foregroundStyle(BSColor.mutedText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else if filteredStops.isEmpty {
                VStack(spacing: 12) {
                    BSAlertBanner(
                        variant: .info,
                        title: "No Stops Loaded",
                        message: "Tap below to search gas stations, restaurants, and hotels within \(settings.formatDistance(settings.maxDetourMeters)) of your route.",
                        icon: "info.circle.fill"
                    )

                    Button("Search Along Route") {
                        viewModel.ensureAllStopsLoaded(settings: settings)
                    }
                    .buttonStyle(BSButtonStyle(variant: .primary, size: .sm))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(16)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(filteredStops.enumerated()), id: \.element.id) { index, stop in
                            stopRow(stop)
                            if index < filteredStops.count - 1 {
                                Divider().overlay(BSColor.border)
                            }
                        }
                    }
                }
            }
        }
    }

    private func filterButton(
        title: String,
        icon: String? = nil,
        tint: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption2.weight(.bold))
                }
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(isSelected ? .white : BSColor.bodyText)
            .background(
                isSelected ? tint : BSColor.bodyBackground,
                in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                    .stroke(isSelected ? tint : BSColor.border, lineWidth: 1)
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
                    RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                        .fill(stop.category.tintColor.opacity(0.14))
                        .frame(width: 38, height: 38)
                        .overlay(
                            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                                .stroke(stop.category.tintColor.opacity(0.35), lineWidth: 1)
                        )
                    Image(systemName: stop.category.sfSymbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(stop.category.tintColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(stop.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BSColor.bodyText)
                        .lineLimit(1)

                    Text(stop.address)
                        .font(.caption)
                        .foregroundStyle(BSColor.mutedText)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Text("At \(settings.formatDistance(stop.distanceAlongRouteMeters))")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(BSColor.mutedText)

                        Text("+\(settings.formatDistance(stop.distanceFromRouteMeters)) off")
                            .font(.caption2)
                            .foregroundStyle(BSColor.mutedText)

                        if let forecast = stop.nearestForecast {
                            HStack(spacing: 2) {
                                Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                                    .symbolRenderingMode(.multicolor)
                                Text(settings.formatTemperature(forecast.temperatureCelsius))
                            }
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(BSColor.bodyText)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 5) {
                    Text(settings.formatTime(stop.estimatedArrival))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BSColor.mutedText)

                    Button {
                        NavigationHandoffService.openDirections(
                            from: plan.origin,
                            to: stop.coordinate,
                            destinationName: stop.name,
                            preferredApp: settings.preferredMapsApp
                        )
                    } label: {
                        Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                    }
                    .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .sm))
                    .accessibilityLabel("Navigate to \(stop.name)")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(BSColor.bodyBackground)
        }
        .buttonStyle(.plain)
    }
}
