import SwiftUI

struct FuelView: View {
    let plan: RoutePlan

    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings
    @Environment(GasPriceStore.self) private var gasPriceStore

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                if let prices = gasPriceStore.prices {
                    if let estimate = estimate(with: prices) {
                        details(estimate, prices: prices)
                    } else {
                        BSAlertBanner(
                            variant: .info,
                            title: "No price data for this drive",
                            message: "Average gas prices are only available in the US."
                        )
                    }
                } else if gasPriceStore.loadFailed {
                    BSAlertBanner(variant: .warning, title: "Gas prices couldn't be loaded")
                    Button("Try Again") {
                        Task { await gasPriceStore.load() }
                    }
                    .buttonStyle(BSButtonStyle(variant: .primary, size: .md))
                } else {
                    ProgressView("Loading gas prices...")
                        .padding(.vertical, 20)
                }
            }
            .padding(12)
        }
        .task(id: plan.id) {
            viewModel.loadGasStationsIfNeeded(settings: settings)
            await gasPriceStore.load()
        }
    }

    private func estimate(with prices: GasPrices) -> FuelEstimate? {
        FuelPlanner.estimate(
            waypoints: plan.forecasts.map(\.waypoint),
            totalMeters: plan.totalDistanceMeters,
            milesPerGallon: settings.milesPerGallon,
            tankGallons: settings.tankGallons,
            grade: settings.fuelGrade,
            prices: prices,
            gasStations: viewModel.stopsByCategory[.gasStation] ?? [],
            plannedStops: plan.stops
        )
    }

    /// The first fill-up still without a station. The ones after it depend on where that one is.
    private func pointToSearch(_ estimate: FuelEstimate) -> Double? {
        guard !viewModel.isLoadingGasStations else { return nil }
        return estimate.fillUps
            .first { $0.stationName == nil && !viewModel.hasSearchedForFuel(at: $0.distanceMeters) }?
            .distanceMeters
    }

    @ViewBuilder
    private func details(_ estimate: FuelEstimate, prices: GasPrices) -> some View {
        BSCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("About \(estimate.cost.formatted(.currency(code: "USD").precision(.fractionLength(0))))")
                    .font(.title2.weight(.bold))
                Text("About \(Int(estimate.gallons.rounded())) gallons of \(settings.fuelGrade.rawValue) at \(NumberField.format(settings.milesPerGallon)) MPG")
                    .font(.subheadline)
                if estimate.unpricedMeters > 1 {
                    Text("Leaves out \(settings.formatDistance(estimate.unpricedMeters)) with no price data.")
                        .font(.caption)
                }
                Text("Change your vehicle in Settings.")
                    .font(.caption)
                    .foregroundStyle(BSColor.mutedText)
            }
            .foregroundStyle(BSColor.bodyText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }

        if let tip = FuelPlanner.priceTip(for: estimate.areas) {
            BSAlertBanner(variant: .success, title: "Price difference", message: tip, icon: "arrow.down.circle.fill")
        }

        if !estimate.fillUps.isEmpty {
            BSCard(headerTitle: "Where to Fill Up", headerIcon: "fuelpump.fill") {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(estimate.fillUps, id: \.distanceMeters) { fillUpRow($0) }
                    Text("If you start with a full \(NumberField.format(settings.tankGallons)) gallon tank and refill with about a fifth left.")
                        .font(.caption)
                        .foregroundStyle(BSColor.mutedText)
                }
                .padding(14)
            }
            .task(id: pointToSearch(estimate)) {
                if let point = pointToSearch(estimate) {
                    await viewModel.findGasStation(before: point, settings: settings)
                }
            }
        }

        BSCard(headerTitle: "Average Prices", headerIcon: "dollarsign.circle.fill") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(estimate.areas.enumerated()), id: \.offset) { _, area in
                    row(
                        title: area.name,
                        subtitle: "From \(area.startsNear)",
                        value: area.dollarsPerGallon.formatted(.currency(code: "USD"))
                    )
                }
                Text("Area averages, not the price at a particular station. Source: US Energy Information Administration (\(prices.weekDate?.formatted(date: .abbreviated, time: .omitted) ?? prices.week)).")
                    .font(.caption)
                    .foregroundStyle(BSColor.mutedText)
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func fillUpRow(_ fillUp: FuelEstimate.FillUp) -> some View {
        let distance = settings.formatDistance(fillUp.distanceMeters)

        if let stop = fillUp.addedStop.map({ plan.routeStop(for: $0) }) ?? fillUp.station {
            let isAdded = fillUp.addedStop != nil
            HStack(spacing: 10) {
                Button {
                    viewModel.selectedStop = stop
                    viewModel.focusOn(coordinate: stop.coordinate, spanDelta: 0.12)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isAdded ? "checkmark.circle.fill" : "fuelpump.circle.fill")
                            .font(.title3)
                            .foregroundStyle(BSColor.success)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(stop.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(BSColor.bodyText)
                                .multilineTextAlignment(.leading)
                            Text(isAdded
                                ? "On your route at \(distance)"
                                : "At \(distance), \(settings.formatDistance(stop.distanceFromRouteMeters)) off your route")
                                .font(.caption)
                                .foregroundStyle(BSColor.mutedText)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows this gas station")

                if !isAdded && viewModel.canAddStop {
                    Button {
                        viewModel.addStop(stop, settings: settings)
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(BSButtonStyle(variant: .success, size: .md))
                    .disabled(viewModel.isLoadingRoute)
                    .accessibilityLabel("Add \(stop.name) to your route")
                }
            }
        } else {
            row(
                title: "Near \(fillUp.near)",
                subtitle: viewModel.hasSearchedForFuel(at: fillUp.distanceMeters)
                    ? "No gas station found close to your route here. Consider filling up earlier."
                    : "Looking for a gas station...",
                value: distance
            )
        }
    }

    private func row(title: String, subtitle: String?, value: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BSColor.bodyText)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(BSColor.mutedText)
                }
            }
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BSColor.bodyText)
        }
        .accessibilityElement(children: .combine)
    }
}
