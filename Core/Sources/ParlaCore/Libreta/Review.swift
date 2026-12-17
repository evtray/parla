import Foundation

/// El tipo de error. Coincide con el enum del esquema que se manda a Claude.
public enum ErrorCategory: String, Codable, CaseIterable, Sendable {
    case desliz, ortografia, puntuacion, redaccion

    public var title: String {
        switch self {
        case .desliz: "Desliz"
        case .ortografia: "Ortografía"
        case .puntuacion: "Puntuación"
        case .redaccion: "Redacción"
        }
    }
}

/// Catálogo fijo de temas (spec original §6.5). Los valores se guardan para
/// siempre y el progreso se cuenta con ellos: no se renombran.
public enum Topic: String, Codable, CaseIterable, Sendable {
    case tilde_diacritica, por_que, tilde_interrogativos, tilde_general
    case b_v, h, ll_y, c_s_z, g_j
    case haber_a_ver, hay_ahi_ay, homofonos
    case mayusculas, signos_apertura
    case coma_vocativo, coma_conectores, coma_sujeto_verbo, coma_incisos
    case punto_seguido, oraciones_cosidas, y_e_o_u
    case concordancia, dequeismo, preposiciones
    case palabra_faltante, palabra_sobrante, desliz_teclado, otro
    case registro

    public var title: String {
        switch self {
        case .tilde_diacritica: "Tilde diacrítica: tú/tu, sé/se, más/mas"
        case .por_que: "por qué / porque / porqué / por que"
        case .tilde_interrogativos: "Tilde en qué, cómo, cuándo…"
        case .tilde_general: "Agudas, llanas y esdrújulas"
        case .b_v: "b / v"
        case .h: "La h"
        case .ll_y: "ll / y"
        case .c_s_z: "c / s / z"
        case .g_j: "g / j"
        case .haber_a_ver: "haber / a ver"
        case .hay_ahi_ay: "hay / ahí / ay"
        case .homofonos: "Otros homófonos: echo/hecho, vaya/valla…"
        case .mayusculas: "Mayúsculas"
        case .signos_apertura: "¿ y ¡"
        case .coma_vocativo: "Coma al nombrar a alguien"
        case .coma_conectores: "Coma antes de pero, sino, aunque"
        case .coma_sujeto_verbo: "Sin coma entre sujeto y verbo"
        case .coma_incisos: "Comas en incisos y conectores"
        case .punto_seguido: "Punto y seguido en mensajes largos"
        case .oraciones_cosidas: "Frases cosidas con «y»"
        case .y_e_o_u: "y/e, o/u"
        case .concordancia: "Concordancia"
        case .dequeismo: "Dequeísmo"
        case .preposiciones: "Preposiciones"
        case .palabra_faltante: "Palabra que falta"
        case .palabra_sobrante: "Palabra que sobra"
        case .desliz_teclado: "Desliz de teclado"
        case .otro: "Otro"
        case .registro: "Registro: informal donde no toca"
        }
    }
}

/// Un error tal como lo devuelve Claude. Las claves JSON son los nombres.
public struct ReviewedError: Codable, Equatable, Sendable {
    public var fragmento: String
    public var ocurrencia: Int
    public var correccion: String
    public var pista: String
    public var categoria: ErrorCategory
    public var tema: Topic
    public var porque: String

    public init(fragmento: String, ocurrencia: Int, correccion: String, pista: String,
                categoria: ErrorCategory, tema: Topic, porque: String) {
        self.fragmento = fragmento
        self.ocurrencia = ocurrencia
        self.correccion = correccion
        self.pista = pista
        self.categoria = categoria
        self.tema = tema
        self.porque = porque
    }
}

public struct ReviewResponse: Codable, Sendable {
    public var errores: [ReviewedError]
}

public enum ReviewError: Error, Equatable, Sendable {
    /// No hay clave en el Llavero.
    case missingAPIKey
    /// 429.
    case rateLimited
    /// El mensaje viene del cuerpo de la respuesta.
    case server(status: Int, message: String?)
    case refused
    /// Sin JSON válido, o cortada por `max_tokens`.
    case malformedResponse
    case network(String)
}
