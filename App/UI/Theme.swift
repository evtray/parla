import AppKit
import ParlaCore
import SwiftUI

// Las fichas del tema de la suite, dinámicas: siguen la apariencia de la
// ventana. Los valores viven en `ThemeToken` (ParlaCore) y un test los compara
// con `tema.json`.

extension NSColor {
    /// La ficha del tema, oscura o clara según la apariencia donde se dibuje.
    static func theme(_ token: ThemeToken) -> NSColor {
        NSColor(name: nil) { appearance in
            let mode: ColorMode = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
            return NSColor(hex: token.hex(mode))
        }
    }

    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Color {
    static func theme(_ token: ThemeToken) -> Color {
        Color(nsColor: .theme(token))
    }

    /// Un color sRGB fijo, para `BrandFigure`.
    init(hex: UInt32) {
        self.init(nsColor: NSColor(hex: hex))
    }
}

extension Font {
    /// SF Mono relativa a un estilo del sistema: números con unidad.
    static func figure(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .monospaced, weight: weight)
    }

    /// Etiquetas de sección e insignias.
    static var label: Font { .system(.caption2, design: .monospaced, weight: .medium) }
}
