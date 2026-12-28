import Foundation
import ParlaCore
import SwiftUI
import Synchronization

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

    /// Toda la interfaz está en español: el mes también, aunque la Mac esté en otro idioma.
    static let spanish = Locale(identifier: "es_ES")

    /// `VOZ · 13 DIC 2026 · 14:32`. Una captura dice su caso en lugar de «CAPTURA».
    static func label(origin: String, kind: String?, date: Date,
                      locale: Locale = spanish, timeZone: TimeZone = .current) -> String {
        let name = origin == "screen"
            ? kind.flatMap(CaptureKind.init(rawValue:))?.title.uppercased() ?? badge(origin: origin)
            : badge(origin: origin)
        let p = parts(date, locale, timeZone)
        return "\(name) · \(p.day) \(p.month) \(p.year) · \(p.time)"
    }

    /// La fecha de la fila, sin el año: `13 DIC · 14:32`.
    static func rowDate(_ date: Date, locale: Locale = spanish, timeZone: TimeZone = .current) -> String {
        let p = parts(date, locale, timeZone)
        return "\(p.day) \(p.month) · \(p.time)"
    }

    /// Un formateador por idioma y zona: la lista pide una fecha por fila en cada pasada.
    private static let formatters = Mutex<[String: DateFormatter]>([:])

    /// El día, el mes abreviado en mayúsculas y sin el punto que le pone el español («dic.»), el año y la hora.
    private static func parts(_ date: Date, _ locale: Locale,
                              _ timeZone: TimeZone) -> (day: String, month: String, year: String, time: String) {
        let text = formatters.withLock { cache in
            let key = locale.identifier + "|" + timeZone.identifier
            let formatter = cache[key] ?? {
                let formatter = DateFormatter()
                formatter.locale = locale
                formatter.timeZone = timeZone
                formatter.dateFormat = "d|MMM|yyyy|HH:mm"
                cache[key] = formatter
                return formatter
            }()
            return formatter.string(from: date)
        }
        let fields = text.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard fields.count == 4 else { return (text, "", "", "") }
        let month = fields[1].trimmingCharacters(in: CharacterSet(charactersIn: ".")).uppercased(with: locale)
        return (fields[0], month, fields[2], fields[3])
    }
}

/// Qué frase sigue elegida cuando cambia lo que enseña la lista (un filtro, una búsqueda, una frase borrada). Los
/// cuadernos lo usan igual con sus líneas.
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

    /// El título de una captura en bloques no pasa de esto: el texto entero ya va debajo.
    private static let blockTitleLimit = 120

    /// El inglés grande del detalle: la frase entera o, si la captura va en bloques, la primera oración de su
    /// primera línea, cortada en una palabra con «…» si es muy larga.
    var detailTitle: String { detailTitle(showsBlocks: showsCaptureBlocks) }

    /// Con `showsCaptureBlocks` ya calculado: la vista lo calcula una vez por pasada.
    func detailTitle(showsBlocks: Bool) -> String {
        guard showsBlocks else { return plainEnglishText }
        let line = plainEnglishText
            .split(separator: "\n", omittingEmptySubsequences: true)
            .first.map(String.init) ?? ""
        return Self.shortened(Self.firstSentence(of: line), limit: Self.blockTitleLimit)
    }

    /// Hasta el primer «.», «!» o «?» seguido de un espacio (o del final): un «3.5» no corta.
    private static func firstSentence(of line: String) -> String {
        var index = line.startIndex
        while index < line.endIndex {
            let next = line.index(after: index)
            if ".!?".contains(line[index]), next == line.endIndex || line[next].isWhitespace {
                return String(line[..<next])
            }
            index = next
        }
        return line
    }

    /// Si pasa del límite, lo corta en el último espacio antes de él y le pone «…».
    private static func shortened(_ text: String, limit: Int) -> String {
        guard text.count > limit else { return text }
        let head = text.prefix(limit)
        // Si el límite cae justo antes de un espacio, la última palabra está entera.
        let endsOnWord = text[head.endIndex].isWhitespace
        let cut = endsOnWord ? head : head[..<(head.lastIndex(where: \.isWhitespace) ?? head.endIndex)]
        var trimmed = cut
        while trimmed.last?.isWhitespace == true { trimmed = trimmed.dropLast() }
        // Una sola palabra más larga que el límite: se corta donde caiga.
        return String(trimmed.isEmpty ? head : trimmed) + "…"
    }
}

/// El detalle de una frase del historial: la cabecera del tema (etiqueta, el inglés grande, el otro texto y las
/// acciones) y, debajo, el contenido de la tarjeta.
struct HistoryDetail: View {
    let card: StoredCard
    /// La consulta de un doble clic en su inglés. SwiftUI conserva la primera.
    @State var lookup: InlineLookup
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
    private func hasContent(showsBlocks: Bool) -> Bool {
        captureKind == .correct || !card.why.isEmpty || !card.vocab.isEmpty || showsBlocks
    }

    var body: some View {
        // Una vez por pasada: lee el Markdown de los dos textos.
        let showsBlocks = card.showsCaptureBlocks
        RevealingScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(showsBlocks: showsBlocks)
                if hasContent(showsBlocks: showsBlocks) {
                    Rectangle()
                        .fill(Color.theme(.linea))
                        .frame(height: 1)
                        .padding(.vertical, 20)
                    content(showsBlocks: showsBlocks)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 28)
            .padding(.horizontal, 34)
        }
    }

    /// `.title` es de 22 pt en la Mac, lo que pide la cabecera de detalle del tema.
    private static let titleFont = Font.system(.title).weight(.semibold)

    private func header(showsBlocks: Bool) -> some View {
        let title = card.detailTitle(showsBlocks: showsBlocks)
        return VStack(alignment: .leading, spacing: 0) {
            Text(HistoryDetailHeader.label(origin: card.origin, kind: card.kind, date: card.createdAt))
                .font(.label)
                .tracking(0.6)
                .foregroundStyle(Color.theme(.texto3))

            Group {
                if title.isEmpty {
                    Text("(sin traducción)").foregroundStyle(Color.theme(.texto3))
                } else {
                    CardText(text: AttributedString(title), font: Self.titleFont, color: .texto,
                             onLookUp: lookup.asking(at: .title))
                }
            }
            .font(Self.titleFont)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)
            InlineLookupSlot(lookup: lookup, place: .title,
                             translated: showsBlocks || card.englishSide == .both || card.plainOtherText.isEmpty
                                 ? nil : title)
                .padding(.top, 10)

            // En bloques, el otro texto va entero abajo con su nombre.
            if !showsBlocks, !card.plainOtherText.isEmpty {
                // En una corrección, el borrador también es inglés.
                CardText(text: AttributedString(card.plainOtherText), font: .body, color: .texto2,
                         onLookUp: card.englishSide == .both ? lookup.asking(at: .draft) : nil)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                InlineLookupSlot(lookup: lookup, place: .draft)
                    .padding(.top, 10)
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

    private func content(showsBlocks: Bool) -> some View {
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

            if let captureKind, showsBlocks {
                capture(captureKind)
            }
        }
    }

    /// Como en el panel: intercalada si se eligió así y se puede; si no, el aviso y los bloques.
    @ViewBuilder
    private func capture(_ kind: CaptureKind) -> some View {
        let side = card.englishSide
        if layout == .interlinear, let pairs = Interlinear.pair(source: card.source, result: card.result) {
            InterlinearView(blocks: pairs,
                            sourceIsEnglish: side.sourceIsEnglish,
                            resultIsEnglish: side.resultIsEnglish,
                            lookup: lookup)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                if layout == .interlinear { InterlinearUnavailableNote() }
                CaptureBlocksView(source: card.source, result: card.result, kind: kind, side: side,
                                  lookup: lookup)
            }
        }
    }
}
