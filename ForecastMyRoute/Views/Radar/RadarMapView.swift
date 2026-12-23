import MapKit
import SwiftUI

/// SwiftUI's own map can't draw image layers, so this wraps the UIKit one.
struct RadarMapView: UIViewRepresentable {
    let center: Coordinate
    let frames: [Date]
    let shownFrame: Date?
    let isInteractive: Bool
    let onTileFailure: @MainActor () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        let configuration = MKStandardMapConfiguration(emphasisStyle: .muted)
        configuration.pointOfInterestFilter = .excludingAll
        map.preferredConfiguration = configuration
        map.isPitchEnabled = false
        map.isRotateEnabled = false
        map.isUserInteractionEnabled = isInteractive
        // Radar has no detail closer in than this.
        map.cameraZoomRange = MKMapView.CameraZoomRange(minCenterCoordinateDistance: 40_000)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator

        if coordinator.center?.weatherKey != center.weatherKey {
            coordinator.center = center
            map.setRegion(
                MKCoordinateRegion(
                    center: center.clCoordinate,
                    latitudinalMeters: 320_000,
                    longitudinalMeters: 320_000
                ),
                animated: false
            )
            map.removeAnnotations(map.annotations)
            let pin = MKPointAnnotation()
            pin.coordinate = center.clCoordinate
            map.addAnnotation(pin)
        }

        if coordinator.overlays.map(\.frame) != frames {
            map.removeOverlays(coordinator.overlays)
            let onTileFailure = onTileFailure
            coordinator.overlays = frames.map { frame in
                RadarTileOverlay(frame: frame) {
                    Task { @MainActor in onTileFailure() }
                }
            }
            coordinator.shownFrame = shownFrame
            map.addOverlays(coordinator.overlays, level: .aboveRoads)
        } else if coordinator.shownFrame != shownFrame {
            coordinator.shownFrame = shownFrame
            for overlay in coordinator.overlays {
                map.renderer(for: overlay)?.alpha = coordinator.alpha(for: overlay)
            }
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var center: Coordinate?
        var overlays: [RadarTileOverlay] = []
        var shownFrame: Date?

        /// Every frame stays on the map and only its visibility changes, so playing doesn't flicker.
        func alpha(for overlay: RadarTileOverlay) -> CGFloat {
            overlay.frame == shownFrame ? 0.7 : 0
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
            guard let overlay = overlay as? RadarTileOverlay else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKTileOverlayRenderer(tileOverlay: overlay)
            renderer.alpha = alpha(for: overlay)
            return renderer
        }
    }
}
