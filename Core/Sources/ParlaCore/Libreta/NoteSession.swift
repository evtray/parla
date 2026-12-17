import Foundation

/// En qué quedó un error (spec de la libreta §6.4b).
public enum ErrorState: String, Codable, Sendable {
    case pending
    /// Lo arregló él: su versión coincide con la corrección, o dijo «Lo tenía bien».
    case fixedByHim
    /// Vio la respuesta, usó «Corrígelo ya» o cerró la nota sin arreglarlo.
    case revealed
    /// Claude se equivocó. No cuenta en ningún sitio.
    case notAnError
}

public struct NoteError: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let fragmento: String
    public let correccion: String
    public let pista: String
    public let porque: String
    public let categoria: ErrorCategory
    public let tema: Topic
    /// En UTF-16 sobre `NoteSession.text`; `nil` si no se encontró en el texto.
    public internal(set) var range: NSRange?
    public internal(set) var state: ErrorState
    /// Lo intentó y su versión no coincidió.
    public internal(set) var attempted: Bool
    /// Está en el texto, pero pisa otra marca: queda sin marca para que
    /// «Corrígelo ya» no borre texto.
    public internal(set) var overlaps = false
    /// Se editó desde la última vez que se comprobó.
    var touched = false
}

/// Una nota de la libreta y sus errores. No sabe nada de ventanas: la app le
/// pasa cada edición y cada movimiento del cursor.
public struct NoteSession: Sendable {
    public let id: UUID
    public private(set) var text: String
    public private(set) var errors: [NoteError] = []
    public private(set) var reviews = 0
    /// A quién va y qué quiere decir: viaja con el texto al revisar.
    public var context = ""
    /// Los errores de la última revisión. Los de antes siguen en `errors` (y se
    /// guardan), pero la libreta ya no los lista ni los marca.
    private var latestIDs: Set<UUID> = []
    public var latestErrors: [NoteError] { errors.filter { latestIDs.contains($0.id) } }
    /// Ediciones hechas mientras una revisión está en camino, para llevar sus
    /// rangos del texto enviado al actual.
    private var journal: [(range: NSRange, newLength: Int)] = []
    private var recording = false

    public init(id: UUID = UUID(), text: String = "") {
        self.id = id
        self.text = text
    }

    // MARK: - Revisión

    /// Empieza a apuntar las ediciones: la revisión que se manda ahora
    /// volverá sobre este texto.
    public mutating func markSent() -> Int {
        journal = []
        recording = true
        return 0
    }

    /// Une una revisión con lo que ya había. Cada fragmento se busca, como
    /// palabra, en el texto que vio Claude (tapado), se lleva al original y de
    /// ahí al texto actual; si algo se editó encima, queda sin marca. Lo
    /// resuelto se queda; lo pendiente se sustituye; un error visto que sigue
    /// en su sitio se vuelve a marcar; lo informal y lo del diccionario se
    /// descarta.
    public mutating func apply(_ review: [ReviewedError], redacted: Redacted, sentAt ticket: Int,
                               accepted: Set<String>) {
        let accepted = Set(accepted.map { $0.lowercased() })
        let edits = ticket < journal.count ? Array(journal[ticket...]) : []
        var kept = errors.filter { $0.state != .pending }
        var fresh: [NoteError] = []

        for item in review {
            let fragmento = redacted.restore(item.fragmento)
            let correccion = redacted.restore(item.correccion)
            // Lo informal aceptado no tapa `registro`: Claude solo lo marca con un contexto formal.
            guard item.tema == .registro
                || !Self.isAccepted(fragmento: fragmento, correccion: correccion, accepted: accepted) else { continue }
            var overlaps = false
            var range = Self.locate(item.fragmento, occurrence: item.ocurrencia, in: redacted.text)
                .flatMap(redacted.originalRange(for:))
                .flatMap { Self.forward($0, through: edits) }
            // Dos marcas pendientes que se pisan: «Corrígelo ya» borraría texto.
            if let r = range, fresh.contains(where: { $0.range.map { NSIntersectionRange($0, r).length > 0 } ?? false }) {
                if fresh.contains(where: { $0.fragmento == fragmento && $0.correccion == correccion && $0.range == r }) {
                    continue
                }
                range = nil
                overlaps = true
            }
            let sameSpot = { (other: NoteError) -> Bool in
                guard other.fragmento == fragmento, other.correccion == correccion else { return false }
                switch (other.range, range) {
                case (nil, nil): return true
                case let (a?, b?): return NSIntersectionRange(a, b).length > 0 || a == b
                default: return false
                }
            }
            if let index = kept.firstIndex(where: sameSpot) {
                // Ya contado. Si lo vio y sigue ahí, se vuelve a marcar.
                if kept[index].state == .revealed, range != nil {
                    kept[index].state = .pending
                    kept[index].range = range
                    kept[index].attempted = false
                    kept[index].touched = false
                    fresh.append(kept.remove(at: index))
                }
                continue
            }
            if range == nil, fresh.contains(where: sameSpot) { continue }
            fresh.append(NoteError(id: UUID(), fragmento: fragmento, correccion: correccion,
                                   pista: item.pista, porque: item.porque, categoria: item.categoria,
                                   tema: item.tema, range: range, state: .pending, attempted: false,
                                   overlaps: overlaps))
        }
        errors = kept + fresh
        latestIDs = Set(fresh.map(\.id))
        reviews += 1
        journal = []
        recording = false
    }

    /// Lleva un rango a través de ediciones posteriores; `nil` si alguna lo toca.
    private static func forward(_ range: NSRange, through edits: [(range: NSRange, newLength: Int)]) -> NSRange? {
        var r = range
        for edit in edits {
            let touches = NSIntersectionRange(edit.range, r).length > 0
                || (edit.range.location > r.location && edit.range.location < NSMaxRange(r))
            if touches { return nil }
            if NSMaxRange(edit.range) <= r.location {
                r.location += edit.newLength - edit.range.length
            }
        }
        return r
    }

    /// Informal aceptado o del diccionario: el fragmento entero, sin la
    /// puntuación de alrededor, o todas las palabras que la corrección cambia.
    private static func isAccepted(fragmento: String, correccion: String, accepted: Set<String>) -> Bool {
        let trimmed = fragmento.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            .lowercased()
        if trimmed.isEmpty { return true }
        if accepted.contains(trimmed) { return true }
        var remaining = words(correccion)
        var changed: [String] = []
        for word in words(fragmento) {
            if let index = remaining.firstIndex(of: word) { remaining.remove(at: index) } else { changed.append(word) }
        }
        return !changed.isEmpty && changed.allSatisfy(accepted.contains)
    }

    private static func words(_ s: String) -> [String] {
        s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    // MARK: - Edición

    /// Cambia el texto y mueve las marcas. Una marca que la edición toca crece
    /// para cubrir lo escrito y queda pendiente de comprobar.
    public mutating func edit(range: NSRange, replacement: String) {
        let ns = text as NSString
        guard range.location >= 0, NSMaxRange(range) <= ns.length else { return }
        let newLength = (replacement as NSString).length
        let delta = newLength - range.length
        if recording { journal.append((range, newLength)) }
        for index in errors.indices {
            guard let r = errors[index].range else { continue }
            if Self.touches(edit: range, replacement: replacement, mark: r,
                            markText: ns.substring(with: r), correction: errors[index].correccion) {
                let start = min(r.location, range.location)
                let end = max(NSMaxRange(r) + delta, range.location + newLength)
                errors[index].range = NSRange(location: start, length: max(0, end - start))
                errors[index].touched = true
            } else if NSMaxRange(range) <= r.location {
                errors[index].range = NSRange(location: r.location + delta, length: r.length)
            }
        }
        text = ns.replacingCharacters(in: range, with: replacement)
    }

    /// Si una edición cae en la marca. Escribir pegado al final la alarga,
    /// salvo un espacio que no forme parte de la corrección («a ver» sí, la
    /// palabra siguiente no). Escribir pegado al principio la alarga solo si la
    /// corrección empieza así («¿», «¡»).
    private static func touches(edit: NSRange, replacement: String, mark: NSRange,
                                markText: String, correction: String) -> Bool {
        if edit.length > 0 {
            return NSIntersectionRange(edit, mark).length > 0
                || (edit.location > mark.location && edit.location < NSMaxRange(mark))
        }
        if edit.location > mark.location && edit.location < NSMaxRange(mark) { return true }
        if edit.location == mark.location, !replacement.isEmpty,
           correction.lowercased().hasPrefix(replacement.lowercased()) { return true }
        if edit.location == NSMaxRange(mark), let first = replacement.first {
            if !first.isWhitespace { return true }
            return correction.lowercased().hasPrefix((markText + replacement).lowercased())
        }
        return false
    }

    /// Comprueba los errores editados de los que el cursor ya salió. Devuelve
    /// los que él arregló.
    public mutating func cursorMoved(to location: Int) -> [UUID] {
        var fixed: [UUID] = []
        for index in errors.indices where errors[index].state == .pending && errors[index].touched {
            guard let r = errors[index].range, location < r.location || location > NSMaxRange(r) else { continue }
            errors[index].touched = false
            let attempt = (text as NSString).substring(with: r)
            if Self.matches(attempt: attempt, expected: errors[index].correccion) {
                errors[index].state = .fixedByHim
                fixed.append(errors[index].id)
            } else {
                errors[index].attempted = true
            }
        }
        return fixed
    }

    // MARK: - Botones

    public mutating func reveal(_ id: UUID) { set(id, .revealed) }
    public mutating func hadItRight(_ id: UUID) { set(id, .fixedByHim) }
    public mutating func notAnError(_ id: UUID) { set(id, .notAnError) }

    private mutating func set(_ id: UUID, _ state: ErrorState) {
        guard let index = errors.firstIndex(where: { $0.id == id }) else { return }
        errors[index].state = state
        errors[index].touched = false
    }

    /// Un error ya visto cuyo texto equivocado volvió (con ⌘Z, por ejemplo).
    public func isStillWrong(_ error: NoteError) -> Bool {
        guard error.state == .revealed, let r = error.range, r.length > 0,
              NSMaxRange(r) <= (text as NSString).length else { return false }
        return (text as NSString).substring(with: r) == error.fragmento
    }

    /// Lo que se subraya y lo que «Corrígelo ya» arregla: lo pendiente con
    /// marca y lo visto que volvió a estar mal.
    public var markable: [NoteError] {
        latestErrors.filter { ($0.state == .pending && ($0.range?.length ?? 0) > 0) || isStillWrong($0) }
    }

    /// «Corrígelo ya»: aplica lo pendiente de atrás hacia delante y devuelve las
    /// ediciones en ese orden, para repetirlas en la vista (y que ⌘Z funcione).
    public mutating func fixAll() -> [(range: NSRange, replacement: String)] {
        var edits: [(range: NSRange, replacement: String)] = []
        let fixable = Set(markable.map(\.id))
        let order = errors.indices
            .filter { fixable.contains(errors[$0].id) || (errors[$0].state == .pending && errors[$0].range != nil) }
            .sorted { errors[$0].range!.location > errors[$1].range!.location }
        var floor = Int.max
        for index in order {
            let range = errors[index].range!
            // Nunca pisar lo que esta misma pasada acaba de cambiar.
            guard NSMaxRange(range) <= floor else { continue }
            let replacement = errors[index].correccion
            edit(range: range, replacement: replacement)
            edits.append((range, replacement))
            floor = range.location
        }
        for index in errors.indices where errors[index].state == .pending {
            errors[index].state = .revealed
            errors[index].touched = false
        }
        return edits
    }

    /// Al copiar o cerrar: lo pendiente no lo arregló él.
    public mutating func close() {
        for index in errors.indices where errors[index].state == .pending {
            errors[index].state = .revealed
            errors[index].touched = false
        }
    }

    // MARK: - Utilidades

    /// Las ediciones que convierten `old` en `new`. Un ⌘Z puede deshacer
    /// varios cambios antes de avisar una sola vez: si las pistas, en orden,
    /// dan el texto nuevo, se usan todas; si no, una sola deducida.
    public static func inferEdits(old: String, new: String,
                                  hints: [(range: NSRange, replacement: String)]) -> [(range: NSRange, replacement: String)] {
        var current = old as NSString
        var valid = !hints.isEmpty
        for hint in hints {
            guard hint.range.location >= 0, NSMaxRange(hint.range) <= current.length else { valid = false; break }
            current = current.replacingCharacters(in: hint.range, with: hint.replacement) as NSString
        }
        if valid, current as String == new { return hints }
        return [inferEdit(old: old, new: new, hint: nil)]
    }

    /// La edición que convierte `old` en `new`. Usa la que avisó la vista si
    /// cuadra; si no (texto marcado de las teclas muertas, por ejemplo), la
    /// deduce por el principio y el final comunes, sin partir un emoji.
    public static func inferEdit(old: String, new: String,
                                 hint: (range: NSRange, replacement: String)?) -> (range: NSRange, replacement: String) {
        let oldNS = old as NSString
        if let hint, hint.range.location >= 0, NSMaxRange(hint.range) <= oldNS.length,
           oldNS.replacingCharacters(in: hint.range, with: hint.replacement) == new {
            return hint
        }
        let a = Array(old.utf16), b = Array(new.utf16)
        var prefix = 0
        while prefix < a.count, prefix < b.count, a[prefix] == b[prefix] { prefix += 1 }
        if prefix > 0, UTF16.isLeadSurrogate(a[min(prefix, a.count) - 1]) { prefix -= 1 }
        var suffix = 0
        while suffix < a.count - prefix, suffix < b.count - prefix,
              a[a.count - 1 - suffix] == b[b.count - 1 - suffix] { suffix += 1 }
        if suffix > 0, UTF16.isTrailSurrogate(a[a.count - suffix]) { suffix -= 1 }
        let range = NSRange(location: prefix, length: a.count - prefix - suffix)
        let replacement = (new as NSString).substring(with: NSRange(location: prefix, length: b.count - prefix - suffix))
        return (range, replacement)
    }


    /// La aparición `occurrence` (desde 1) de `fragment` como palabra: un
    /// borde con letra o número no puede pegar con otra letra o número («si»
    /// no está dentro de «casi»).
    public static func locate(_ fragment: String, occurrence: Int, in text: String) -> NSRange? {
        guard !fragment.isEmpty, occurrence >= 1 else { return nil }
        let ns = text as NSString
        let startsWord = fragment.first.map { $0.isLetter || $0.isNumber } ?? false
        let endsWord = fragment.last.map { $0.isLetter || $0.isNumber } ?? false
        func isWordChar(at index: Int) -> Bool {
            guard index >= 0, index < ns.length else { return false }
            let s = ns.substring(with: ns.rangeOfComposedCharacterSequence(at: index))
            return s.first.map { $0.isLetter || $0.isNumber } ?? false
        }
        var from = 0
        var found = 0
        while from <= ns.length {
            let range = ns.range(of: fragment, options: .literal,
                                 range: NSRange(location: from, length: ns.length - from))
            guard range.location != NSNotFound else { return nil }
            from = range.location + max(range.length, 1)
            if startsWord, isWordChar(at: range.location - 1) { continue }
            if endsWord, isWordChar(at: NSMaxRange(range)) { continue }
            found += 1
            if found == occurrence { return range }
        }
        return nil
    }

    /// Igual salvo espacios de más y la mayúscula del primer carácter. Las
    /// tildes cuentan.
    public static func matches(attempt: String, expected: String) -> Bool {
        func normalize(_ s: String) -> String {
            let collapsed = s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard let first = collapsed.first else { return "" }
            return first.lowercased() + collapsed.dropFirst()
        }
        return normalize(attempt) == normalize(expected)
    }
}
