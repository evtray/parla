import Foundation

/// Modo de color del tema (oscuro o claro).
public enum ColorMode: Sendable { case dark, light }

/// Las fichas de color del tema de la suite. El `rawValue` es el `nombre` de `tema/tema.json`;
/// los valores son los de ese archivo (una prueba los compara). La app los vuelve colores dinámicos.
public enum ThemeToken: String, CaseIterable, Sendable {
    case fondo, fondoLateral, tarjeta, campo, campoTelefono, seleccion, hover, texto, texto2, texto3, linea, lineaFuerte, peligro, bordePeligro, bien, bordeBien, barra, barraEnCurso,
         marcaDesliz, marcaOrtografia, marcaPuntuacion, marcaRedaccion

    public func hex(_ mode: ColorMode) -> UInt32 {
        switch self {
        case .fondo: mode == .dark ? 0x000000 : 0xFFFFFF
        case .fondoLateral: mode == .dark ? 0x000000 : 0xFAFAFA
        case .tarjeta: mode == .dark ? 0x0A0A0A : 0xFAFAFA
        case .campo: mode == .dark ? 0x0A0A0A : 0xFFFFFF
        case .campoTelefono: mode == .dark ? 0x111111 : 0xF2F2F2
        case .seleccion: mode == .dark ? 0x111111 : 0xF0F0F0
        case .hover: mode == .dark ? 0x121212 : 0xF2F2F2
        case .texto: mode == .dark ? 0xF5F5F5 : 0x0A0A0A
        case .texto2: mode == .dark ? 0xA3A3A3 : 0x5C5C5C
        case .texto3: mode == .dark ? 0x7A7A7A : 0x737373
        case .linea: mode == .dark ? 0x1C1C1C : 0xEBEBEB
        case .lineaFuerte: mode == .dark ? 0x2E2E2E : 0xD4D4D4
        case .peligro: mode == .dark ? 0xFF6B6B : 0xD92D20
        case .bordePeligro: mode == .dark ? 0x4A1F1F : 0xF3C4BF
        case .bien: mode == .dark ? 0x6EE7A8 : 0x16794A
        case .bordeBien: mode == .dark ? 0x1F4A33 : 0xB9E0CB
        case .barra: mode == .dark ? 0xE6E6E6 : 0x1A1A1A
        case .barraEnCurso: mode == .dark ? 0x3A3A3A : 0xCFCFCF
        case .marcaDesliz: mode == .dark ? 0xFFA94D : 0xB54708
        case .marcaOrtografia: mode == .dark ? 0xFF6B6B : 0xD92D20
        case .marcaPuntuacion: mode == .dark ? 0x6CB4FF : 0x1D64D8
        case .marcaRedaccion: mode == .dark ? 0xC49BFF : 0x7A3FC9
        }
    }
}

/// Contraste WCAG entre dos colores `0xRRGGBB` (de 1 a 21).
public enum ThemeContrast {
    public static func ratio(_ a: UInt32, _ b: UInt32) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private static func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let c = Double((hex >> shift) & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }
}

public enum ThemeRadius {
    public static let insignia = 4.0, campo = 6.0, aviso = 8.0, recuadro = 10.0, tarjeta = 12.0
}

public enum ThemeSpacing {
    public static let s2 = 2.0, s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0, s24 = 24.0, s32 = 32.0
}

/// Los cuatro tonos del logo de Parla, de adelante hacia atrás (`familias` → `parla` en tema.json).
public enum BrandTones {
    public static let front: [UInt32] = [0xB84A26, 0xE57856, 0xFEC1AD, 0xFDE3DB]
}
