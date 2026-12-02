import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

/// Selecciona una región con `SelectionOverlay` y la captura con
/// ScreenCaptureKit, que sí funciona dentro del sandbox.
struct ScreenCapturer: Sendable {

    enum Failure: Error, Equatable {
        /// Sin el permiso, macOS no falla: devuelve las ventanas en blanco. Por
        /// eso se comprueba antes y no se intenta adivinar mirando la imagen.
        case noPermission
        case failed(status: Int32)
    }

    let hasPermission: @Sendable () -> Bool
    /// Coordenadas globales de AppKit; `nil` si se canceló.
    let select: @Sendable () async -> CGRect?
    /// Devuelve el PNG de ese rectángulo.
    let grab: @Sendable (CGRect) async throws -> Data

    static let live = ScreenCapturer(
        hasPermission: { CGPreflightScreenCaptureAccess() },
        select: { await SelectionOverlay.selectRegion() },
        grab: { rect in
            let primaryHeight = await MainActor.run { NSScreen.screens.first?.frame.height ?? 0 }
            let region = displaySpace(rect, primaryHeight: primaryHeight)
            let content = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: true)
            guard let index = displayIndex(for: region, among: content.displays.map(\.frame))
            else { throw Failure.failed(status: -1) }
            let display = content.displays[index]
            // Sin excluir a Parla, la foto sacaba el panel flotante que hubiera
            // encima del texto en vez del texto. La lectura en vivo ya lo hace.
            let own = content.applications.filter {
                $0.bundleIdentifier == Bundle.main.bundleIdentifier
            }
            let filter = SCContentFilter(display: display, excludingApplications: own,
                                         exceptingWindows: [])
            let configuration = SCStreamConfiguration()
            configuration.showsCursor = false
            // `sourceRect` va en puntos de la pantalla, no globales.
            configuration.sourceRect = region.offsetBy(dx: -display.frame.minX,
                                                       dy: -display.frame.minY)
            RegionWatcher.size(configuration, for: region, scale: CGFloat(filter.pointPixelScale))
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter,
                                                                   configuration: configuration)
            return try ImageDownscaler.encode(image, as: .png)
        })

    /// La pantalla que tiene más área de la región; la capa de selección cubre
    /// una sola, así que en la práctica es la que la contiene.
    static func displayIndex(for region: CGRect, among frames: [CGRect]) -> Int? {
        let areas = frames.map { frame -> CGFloat in
            let overlap = frame.intersection(region)
            return overlap.isNull ? 0 : overlap.width * overlap.height
        }
        guard let best = areas.indices.max(by: { areas[$0] < areas[$1] }) else { return nil }
        return areas[best] > 0 ? best : nil
    }

    /// `nil` si el usuario canceló con Esc.
    func captureRegion() async throws -> Data? {
        guard hasPermission() else { throw Failure.noPermission }
        guard let rect = await select() else { return nil }
        // La capa tiene que haber desaparecido antes de la foto.
        try await Task.sleep(for: .milliseconds(80))
        return try await grab(rect)
    }

    /// AppKit mide desde abajo a la izquierda de la pantalla principal;
    /// ScreenCaptureKit, desde arriba a la izquierda.
    static func displaySpace(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
