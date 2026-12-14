import Foundation
import ParlaCore
import SwiftUI

/// Los textos de la cabecera del detalle y de la fila: el origen en mayúsculas, la fecha y la hora, para SF Mono.
enum HistoryDetailHeader {
    /// La insignia de la fila: solo el origen.
    static func badge(origin: String) -> String {
        switch origin {
        case "screen": "CAPTURA"
        case "system": "SUBTÍTULO"
        default: "VOZ"
        }
    }

    /// `VOZ · 13 DIC 2026 · 14:32`. Una captura dice su caso en lugar de «CAPTURA».
    static func label(origin: String, kind: String?, date: Date,
                      locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        let name = origin == "screen"
            ? kind.flatMap(CaptureKind.init(rawValue:))?.title.uppercased() ?? badge(origin: origin)
            : badge(origin: origin)
        return [name,
                format(date, "d", locale, timeZone) + " " + month(date, locale, timeZone) + " "
                    + format(date, "yyyy", locale, timeZone),
                format(date, "HH:mm", locale, timeZone)]
            .joined(separator: " · ")
    }

    /// La fecha de la fila, sin el año: `13 DIC · 14:32`.
    static func rowDate(_ date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        format(date, "d", locale, timeZone) + " " + month(date, locale, timeZone) + " · "
            + format(date, "HH:mm", locale, timeZone)
    }

    /// El mes abreviado en mayúsculas y sin el punto que le pone el español («dic.»).
    private static func month(_ date: Date, _ locale: Locale, _ timeZone: TimeZone) -> String {
        format(date, "MMM", locale, timeZone)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
            .uppercased(with: locale)
    }

    private static func format(_ date: Date, _ pattern: String, _ locale: Locale, _ timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

/// Qué frase sigue elegida cuando cambia lo que enseña la lista (un filtro, una búsqueda, una frase borrada).
enum HistorySelection {
    /// Solo la que sigue a la vista: el detalle no enseña una frase que la lista ya no tiene.
    static func surviving(_ selected: UUID?, visible: [UUID]) -> UUID? {
        guard let selected, visible.contains(selected) else { return nil }
        return selected
    }
}

extension StoredCard {
    /// Más largo que esto, el inglés de una captura no cabe como título.
    private static let titleLimit = 160

    /// Una captura con estructura (tabla, lista, varios párrafos) o larga va entera debajo de la cabecera, en
    /// bloques o intercalada; una corta de un solo párrafo se ve como una frase.
    var showsCaptureBlocks: Bool {
        guard origin == "screen" else { return false }
        return !CardMarkdown.isPlain(CardMarkdown.parse(source))
            || !CardMarkdown.isPlain(CardMarkdown.parse(result))
            || plainEnglishText.count > Self.titleLimit
            || plainOtherText.count > Self.titleLimit
    }

    /// El inglés grande del detalle: la frase entera o, si la captura va en bloques, su primera línea.
    var detailTitle: String {
        guard showsCaptureBlocks else { return plainEnglishText }
        return plainEnglishText
            .split(separator: "\n", omittingEmptySubsequences: true)
            .first.map(String.init) ?? ""
    }
}

/// El detalle de una frase del historial: la cabecera del tema (etiqueta, el inglés grande, el otro texto y las
/// acciones) y, debajo, el contenido de la tarjeta.
struct HistoryDetail: View {
    let card: StoredCard
    let onHear: () -> Void
    let onCopy: () -> Void
    let onToggleFavorite: () -> Void
    let onDelete: () -> Void
    /// La misma elección que la tarjeta del panel.
    @AppStorage(Preferences.captureLayoutKey) private var layout: CaptureLayout = .blocks

    private var captureKind: CaptureKind? {
        guard card.origin == "screen" else { return nil }
        return card.kind.flatMap(CaptureKind.init(rawValue:)) ?? .understand
    }

    /// Un subtítulo no trae porqué ni vocabulario: entonces no hay raya ni nada debajo.
    private var hasContent: Bool {
        captureKind == .correct || !card.why.isEmpty || !card.vocab.isEmpty || card.showsCaptureBlocks
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if hasContent {
                    Rectangle()
                        .fill(Color.theme(.linea))
                        .frame(height: 1)
                        .padding(.vertical, 20)
                    content
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 28)
            .padding(.horizontal, 34)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(HistoryDetailHeader.label(origin: card.origin, kind: card.kind, date: card.createdAt))
                .font(.label)
                .tracking(0.6)
                .foregroundStyle(Color.theme(.texto3))

            Group {
                if card.detailTitle.isEmpty {
                    Text("(sin traducción)").foregroundStyle(Color.theme(.texto3))
                } else {
                    Text(card.detailTitle).foregroundStyle(Color.theme(.texto))
                }
            }
            .font(.system(.title2).weight(.semibold))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)

            // En bloques, el otro texto va entero abajo con su nombre.
            if !card.showsCaptureBlocks, !card.plainOtherText.isEmpty {
                Text(card.plainOtherText)
                    .foregroundStyle(Color.theme(.texto2))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }

            HStack(spacing: 8) {
                Button(action: onHear) {
                    Label("Escuchar", systemImage: "play.fill")
                }
                .buttonStyle(.primary)
                IconButton("doc.on.doc", help: "Copiar el inglés", action: onCopy)
                IconButton(card.isFavorite ? "star.fill" : "star",
                           help: card.isFavorite ? "Quitar de favoritas" : "Marcar como favorita",
                           isOn: card.isFavorite, action: onToggleFavorite)
                ActionSeparator()
                IconButton("trash", help: "Borrar…", action: onDelete)
            }
            .padding(.top, 18)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            if captureKind == .correct, card.why.isEmpty {
                Label("Nada que corregir", systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(Color.theme(.bien))
            } else if !card.why.isEmpty {
                WhyList(lines: card.why)
            }

            if !card.vocab.isEmpty {
                VocabChips(vocab: card.vocab.map { VocabTerm(term: $0.term, meaning: $0.meaning) })
            }

            if let captureKind, card.showsCaptureBlocks {
                capture(captureKind)
            }
        }
    }

    /// Como en el panel: intercalada si se eligió así y se puede; si no, en bloques.
    @ViewBuilder
    private func capture(_ kind: CaptureKind) -> some View {
        let side = card.englishSide
        if layout == .interlinear, let pairs = Interlinear.pair(source: card.source, result: card.result) {
            InterlinearView(blocks: pairs,
                            sourceIsEnglish: side.sourceIsEnglish,
                            resultIsEnglish: side.resultIsEnglish)
        } else {
            CaptureBlocksView(source: card.source, result: card.result, kind: kind, side: side)
        }
    }
}
