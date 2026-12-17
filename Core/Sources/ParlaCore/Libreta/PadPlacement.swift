import CoreGraphics

/// Dónde va la libreta cuando se abre desde el icono de la barra: centrada bajo
/// el icono y siempre dentro de la pantalla. Si no cabe, se encoge.
public enum PadPlacement {
    /// - Parameters:
    ///   - size: el tamaño que tenía la ventana.
    ///   - anchor: el marco del icono, en coordenadas de pantalla.
    ///   - screen: la zona útil de la pantalla del icono (`visibleFrame`).
    ///   - gap: el espacio entre el icono y la ventana.
    public static func frame(size: CGSize, below anchor: CGRect, in screen: CGRect, gap: CGFloat = 4) -> CGRect {
        let top = min(anchor.minY - gap, screen.maxY)
        let width = min(size.width, screen.width)
        let height = min(size.height, top - screen.minY)
        let centered = anchor.midX - width / 2
        let x = min(max(centered, screen.minX), screen.maxX - width)
        return CGRect(x: x, y: top - height, width: width, height: height)
    }
}
