import AppKit
import ImageIO
import ParlaCore

/// Busca en la pantalla la oración de lo seleccionado, para las apps que no la
/// dan por Accesibilidad (Orca y cualquier terminal). Lee con Vision, en el Mac:
/// la imagen no sale de aquí y solo la oración encontrada va a la API.
enum ScreenContextReader {
    /// Unas líneas por encima y por debajo, y casi el ancho de una columna de
    /// texto: quien acaba de seleccionar con el ratón lo tiene encima.
    static let size = CGSize(width: 900, height: 260)

    /// Centrado en el puntero y sin salirse de la pantalla. Coordenadas de AppKit.
    static func region(around pointer: CGPoint, in screen: CGRect) -> CGRect {
        let width = min(size.width, screen.width)
        let height = min(size.height, screen.height)
        let x = min(max(pointer.x - width / 2, screen.minX), screen.maxX - width)
        let y = min(max(pointer.y - height / 2, screen.minY), screen.maxY - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// El puntero en el espacio de las cajas de Vision: de 0 a 1, desde abajo a
    /// la izquierda del recuadro, como AppKit.
    static func normalized(_ pointer: CGPoint, in region: CGRect) -> CGPoint {
        CGPoint(x: (pointer.x - region.minX) / region.width,
                y: (pointer.y - region.minY) / region.height)
    }

    /// `nil` sin permiso de Grabación de pantalla (no se pide solo para esto:
    /// es el mismo de ⌃⌥C) o si la selección no aparece cerca del puntero.
    static func context(for selection: String) async -> String? {
        guard CGPreflightScreenCaptureAccess() else { return nil }
        let (pointer, screen) = await MainActor.run { () -> (CGPoint, CGRect?) in
            let pointer = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) }
            return (pointer, screen?.frame)
        }
        guard let screen else { return nil }
        let region = region(around: pointer, in: screen)
        guard let png = try? await ScreenCapturer.live.grab(region),
              let source = CGImageSourceCreateWithData(png as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let lines = try? await TextReader.lines(image)
        else { return nil }
        return SentenceContext.sentence(containing: selection, in: lines,
                                        near: normalized(pointer, in: region))
    }
}
