import CoreGraphics

/// Qué hace la capa de selección con cada gesto. Soltar el ratón ya no envía
/// nada: el recuadro queda a la vista hasta que se confirma con Enter o se
/// cancela con Esc, y arrastrar otra vez lo rehace. Así una captura mal hecha
/// no llega a Claude ni al historial.
struct RegionSelection {

    enum Outcome: Equatable {
        /// La capa sigue abierta.
        case keepOpen
        /// La capa se cierra con este recuadro, o `nil` si se canceló.
        case finish(CGRect?)
    }

    /// El recuadro a la vista; `nil` hasta el primer arrastre válido.
    private(set) var region: CGRect?

    /// Un clic sin arrastrar no es una región.
    static func isRegion(_ rect: CGRect?) -> Bool {
        guard let rect else { return false }
        return rect.width >= 4 && rect.height >= 4
    }

    /// Un arrastre válido reemplaza el recuadro; un clic conserva el que había.
    mutating func dragEnded(_ candidate: CGRect?) -> Outcome {
        if Self.isRegion(candidate) { region = candidate }
        return .keepOpen
    }

    /// Enter o «Traducir»: sin recuadro no hay nada que confirmar.
    func confirm() -> Outcome {
        region.map { .finish($0) } ?? .keepOpen
    }

    /// Esc o «Cancelar»: en cualquier momento.
    func cancel() -> Outcome { .finish(nil) }

    /// Dónde va la barra, en coordenadas de AppKit (y hacia arriba): debajo del
    /// recuadro si cabe; si no, encima; si tampoco, dentro, pegada a su borde
    /// inferior. Nunca se sale por los lados.
    static func barOrigin(for selection: CGRect, barSize: CGSize, in bounds: CGRect,
                          gap: CGFloat = 8) -> CGPoint {
        let below = selection.minY - gap - barSize.height
        let above = selection.maxY + gap
        let y: CGFloat
        if below >= bounds.minY {
            y = below
        } else if above + barSize.height <= bounds.maxY {
            y = above
        } else {
            y = selection.minY + gap
        }
        let x = min(max(selection.minX, bounds.minX), bounds.maxX - barSize.width)
        return CGPoint(x: x, y: y)
    }
}
