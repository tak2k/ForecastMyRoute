import SwiftUI

/// The radar preview on the Weather tab.
struct RadarCard: View {
    let center: Coordinate
    let placeName: String

    @Environment(\.scenePhase) private var scenePhase
    @State private var store = RadarStore()
    @State private var showFullScreen = false

    var body: some View {
        BSCard(headerTitle: "Radar", headerIcon: "dot.radiowaves.left.and.right") {
            VStack(alignment: .leading, spacing: 8) {
                if let latest = store.latest {
                    Button {
                        showFullScreen = true
                    } label: {
                        RadarMapView(
                            center: center,
                            frames: [latest],
                            shownFrame: latest,
                            isInteractive: false,
                            onTileFailure: store.tileFailed
                        )
                        .frame(height: 210)
                        .clipShape(RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BSColor.bodyText)
                                .padding(8)
                                .background(BSColor.bodyBackground, in: Circle())
                                .padding(8)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Radar map near \(placeName)")
                    .accessibilityHint("Opens the full radar map")

                    RadarStatus(store: store, shownFrame: latest)
                } else if store.isUnavailable {
                    BSAlertBanner(
                        variant: .warning,
                        title: "Radar isn't available right now",
                        message: "Check the forecast and alerts instead."
                    )
                    Button("Try Again") {
                        Task { await store.load(force: true) }
                    }
                    .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .sm))
                } else {
                    ProgressView("Loading radar...")
                        .frame(maxWidth: .infinity)
                        .frame(height: 210)
                }
            }
            .padding(12)
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            // Radar goes out of date quickly, so keep checking while the screen is open.
            while !Task.isCancelled {
                await store.load()
                try? await Task.sleep(for: .seconds(301))
            }
        }
        .fullScreenCover(isPresented: $showFullScreen) {
            RadarScreen(center: center, placeName: placeName, store: store)
        }
    }
}

struct RadarScreen: View {
    let center: Coordinate
    let placeName: String
    let store: RadarStore
    var route: RoutePlan?

    @Environment(\.dismiss) private var dismiss
    @State private var position = 5
    @State private var isPlaying = false
    @State private var showsHistory = false

    /// Only the latest image at first, so it isn't competing with the earlier ones to load.
    private var loadedFrames: [RadarFrame] {
        showsHistory ? store.frames : store.latest.map { [$0] } ?? []
    }

    private var shownFrame: RadarFrame? {
        store.frames.indices.contains(position) ? store.frames[position] : store.latest
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                RadarMapView(
                    center: center,
                    frames: loadedFrames,
                    shownFrame: shownFrame,
                    isInteractive: true,
                    route: route,
                    onTileFailure: store.tileFailed
                )

                VStack(alignment: .leading, spacing: 12) {
                    if let shownFrame {
                        HStack(spacing: 14) {
                            Button {
                                isPlaying.toggle()
                            } label: {
                                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                    .frame(width: 20, height: 20)
                            }
                            .buttonStyle(BSButtonStyle(variant: .primary, size: .md))
                            .accessibilityLabel(isPlaying ? "Pause" : "Play the past 50 minutes")

                            Slider(
                                value: Binding(
                                    get: { Double(position) },
                                    set: {
                                        isPlaying = false
                                        showsHistory = true
                                        position = Int($0.rounded())
                                    }
                                ),
                                in: 0...Double(max(1, store.frames.count - 1)),
                                step: 1
                            )
                            .accessibilityLabel("Radar time")
                            .accessibilityValue(shownFrame.date.formatted(date: .omitted, time: .shortened))
                        }
                        RadarStatus(store: store, shownFrame: shownFrame)
                    } else if store.isUnavailable {
                        BSAlertBanner(variant: .warning, title: "Radar isn't available right now")
                    } else {
                        ProgressView("Loading radar...")
                            .frame(maxWidth: .infinity)
                    }
                    RadarLegend()
                    Text("Radar shows where rain and snow have been, not where they're going. Source: National Weather Service, via Iowa State University. US only.")
                        .font(.caption2)
                        .foregroundStyle(BSColor.mutedText)
                }
                .padding(14)
                .background(BSColor.bodyBackground)
            }
            .navigationTitle(placeName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1))
            showsHistory = true
        }
        .task(id: isPlaying) {
            guard isPlaying else { return }
            showsHistory = true
            while !Task.isCancelled {
                let last = max(0, store.frames.count - 1)
                position = position >= last ? 0 : position + 1
                try? await Task.sleep(for: .milliseconds(position == last ? 1600 : 600))
            }
        }
    }
}

private struct RadarStatus: View {
    let store: RadarStore
    let shownFrame: RadarFrame

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Radar at \(shownFrame.date.formatted(date: .omitted, time: .shortened))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(BSColor.bodyText)
            if store.isOutdated() {
                BSAlertBanner(variant: .warning, title: "This radar image is more than 30 minutes old")
            }
            if store.hasMissingTiles {
                BSAlertBanner(
                    variant: .warning,
                    title: "Part of the radar didn't load",
                    message: "Empty areas may not be dry."
                )
            }
        }
    }
}

private struct RadarLegend: View {
    var body: some View {
        HStack(spacing: 8) {
            Text("Light")
            Capsule()
                .fill(LinearGradient(
                    colors: [.cyan, .blue, .green, .yellow, .orange, .red, .purple],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .frame(height: 8)
            Text("Heavy")
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(BSColor.mutedText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Colors go from blue and green for light rain or snow to red and purple for heavy")
    }
}
