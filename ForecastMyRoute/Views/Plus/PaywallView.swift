import StoreKit
import SwiftUI

struct PaywallView: View {
    let feature: PlusFeature

    @Environment(PlusStore.self) private var plus
    @Environment(\.dismiss) private var dismiss

    private static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    private let benefits = [
        ("road.lanes", "Unlimited route forecasts"),
        ("clock.badge.checkmark", "Best Time to Leave"),
        ("dollarsign.circle.fill", "Trip fuel cost and fill-up suggestions"),
        ("dot.radiowaves.left.and.right", "Radar over your route"),
        ("calendar", "Trips planned days ahead"),
        ("bookmark.fill", "Unlimited saved places and trips")
    ]

    var body: some View {
        SubscriptionStoreView(productIDs: PlusStore.productIDs) {
            VStack(spacing: 16) {
                Image(systemName: "cloud.sun.fill")
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 52))
                    .accessibilityHidden(true)
                Text(feature.title)
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text(feature.message)
                    .font(.subheadline)
                    .foregroundStyle(BSColor.mutedText)
                    .multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(benefits, id: \.1) { icon, text in
                        Label(text, systemImage: icon)
                            .font(.subheadline.weight(.medium))
                    }
                }
            }
            .foregroundStyle(BSColor.bodyText)
            .padding(20)
        }
        .storeButton(.visible, for: .restorePurchases)
        .subscriptionStorePolicyDestination(url: Self.termsURL, for: .termsOfService)
        .onInAppPurchaseCompletion { _, result in
            if case .success(.success(let transaction)) = result {
                await plus.process(transaction)
            }
        }
        .onChange(of: plus.isPlus) { _, isPlus in
            if isPlus { dismiss() }
        }
    }
}

/// Stands in for a Plus feature in the free version.
struct PlusLockedCard: View {
    let feature: PlusFeature

    @Environment(PlusStore.self) private var plus

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text(feature.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(BSColor.bodyText)
                Text(feature.message)
                    .font(.caption)
                    .foregroundStyle(BSColor.mutedText)
                    .multilineTextAlignment(.center)
                Button {
                    plus.requestedFeature = feature
                } label: {
                    Label("See Plus", systemImage: "star.fill")
                }
                .buttonStyle(BSButtonStyle(variant: .primary, size: .md))
            }
            .frame(maxWidth: .infinity)
            .padding(16)
        }
    }
}
