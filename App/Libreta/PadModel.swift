import AppKit
import Observation
import ParlaCore

enum PadStatus: Equatable {
    case idle
    case reviewing
    case failed(String)
}

enum AcceptTarget {
    case dictionary, informal
}

/// Lo que la libreta necesita de su `NSTextView`.
@MainActor
protocol PadEditor: AnyObject {
    var currentText: String { get }
    /// Aplica las ediciones como si las hubiera tecleado Edwin, en un solo
    /// paso de deshacer.
    func applyAll(_ edits: [(range: NSRange, replacement: String)])
    func paint(local: [NSRange], marks: [(range: NSRange, category: ErrorCategory, selected: Bool)])
    func clear()
    func focus()
}

/// La nota abierta en la libreta y lo que se hace con ella.
@MainActor @Observable
final class PadModel {
    private(set) var session = NoteSession()
    private(set) var localIssues: [Issue] = []
    private(set) var status: PadStatus = .idle
    var selectedErrorID: UUID? { didSet { paint() } }
    private(set) var copied = false

    @ObservationIgnored weak var editor: PadEditor?
    @ObservationIgnored private unowned let libreta: Libreta
    @ObservationIgnored private var checkTask: Task<Void, Never>?
    /// Mientras «Corrígelo ya» edita, el cursor salta y no debe contar como arreglo suyo.
    @ObservationIgnored private var applyingFixes = false

    init(libreta: Libreta) {
        self.libreta = libreta
    }

    /// Los errores de la última revisión en el orden del texto; los que no se
    /// encontraron, al final. Los de antes siguen guardados (Estudio › Libreta).
    var orderedErrors: [NoteError] {
        session.latestErrors.sorted { ($0.range?.location ?? .max) < ($1.range?.location ?? .max) }
    }

    /// A quién va y qué quiere decir. Es de la nota: «Nueva» lo vacía.
    var context: String {
        get { session.context }
        set { session.context = newValue }
    }

    var isEmpty: Bool { session.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Hay texto que se perdería: ni revisado ni copiado.
    var hasUnsavedDraft: Bool { !isEmpty && session.reviews == 0 && !copied }

    // MARK: - Lo que llega de la vista

    func didEdit(hints: [(range: NSRange, replacement: String)]) {
        guard let editor else { return }
        let new = editor.currentText
        guard new != session.text else { return }
        for edit in NoteSession.inferEdits(old: session.text, new: new, hints: hints) {
            session.edit(range: edit.range, replacement: edit.replacement)
        }
        copied = false
        if case .failed = status { status = .idle }
        paint()
        scheduleLocalCheck()
    }

    func cursorMoved(to location: Int) {
        guard !applyingFixes else { return }
        let fixed = session.cursorMoved(to: location)
        if let first = fixed.first {
            selectedErrorID = first
            save()
        } else {
            let inside = orderedErrors.first { error in
                guard error.state == .pending, let r = error.range else { return false }
                return location >= r.location && location <= NSMaxRange(r)
            }
            if let inside, inside.id != selectedErrorID { selectedErrorID = inside.id }
        }
        paint()
    }

    // MARK: - Subrayado local

    private func scheduleLocalCheck() {
        checkTask?.cancel()
        guard session.reviews == 0 else {
            localIssues = []
            return
        }
        checkTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, let self else { return }
            let checker = LiveChecker(lexicon: libreta.lexicon, accepted: libreta.accepted)
            localIssues = checker.check(session.text, skipping: [])
            paint()
        }
    }

    // MARK: - Botones

    func review() async {
        guard status != .reviewing, !isEmpty else { return }
        guard let key = libreta.apiKey(), !key.isEmpty else {
            status = .failed(Self.message(for: .missingAPIKey))
            return
        }
        let noteID = session.id
        let reviewer = Reviewer(client: libreta.client, model: libreta.model, apiKey: key)
        let redacted = Redactor.redact(session.text)
        // Se tapa aparte: sus marcadores no se restauran, solo los del texto.
        let context = Redactor.redact(session.context).text
        let ticket = session.markSent()
        status = .reviewing
        do {
            let errors = try await reviewer.review(redacted.text, context: context)
            // Si mientras tanto empezó otra nota, esta respuesta ya no es de nadie.
            guard session.id == noteID else { return }
            session.apply(errors, redacted: redacted, sentAt: ticket, accepted: libreta.accepted)
            localIssues = []
            status = .idle
            selectedErrorID = orderedErrors.first { $0.state == .pending }?.id
            save()
        } catch let error as ReviewError {
            if session.id == noteID { status = .failed(Self.message(for: error)) }
        } catch {
            if session.id == noteID { status = .failed("No se pudo revisar: \(error.localizedDescription)") }
        }
        paint()
    }

    /// «Corrígelo ya»: revisa antes si hace falta y aplica todo lo pendiente.
    func fixAll() async {
        if session.reviews == 0 {
            await review()
            guard session.reviews > 0 else { return }
        }
        var preview = session
        let edits = preview.fixAll()
        applyingFixes = true
        // Un solo ⌘Z deshace todo «Corrígelo ya».
        editor?.applyAll(edits)
        applyingFixes = false
        session.close()
        save()
        paint()
    }

    func copy() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(session.text, forType: .string)
        session.close()
        copied = true
        libreta.store.save(session, copied: true)
        paint()
    }

    /// Guarda la nota si se revisó o se copió, y empieza otra.
    func newNote() {
        checkTask?.cancel()
        if session.reviews > 0 || copied {
            session.close()
            libreta.store.save(session, copied: copied)
        }
        session = NoteSession()
        localIssues = []
        status = .idle
        copied = false
        selectedErrorID = nil
        editor?.clear()
        editor?.focus()
    }

    func reveal(_ id: UUID) { session.reveal(id); afterResolution(id) }
    func hadItRight(_ id: UUID) { session.hadItRight(id); afterResolution(id) }

    func notAnError(_ id: UUID, addTo target: AcceptTarget?) {
        if let target, let error = session.errors.first(where: { $0.id == id }) {
            let word = error.fragmento.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            switch target {
            case .dictionary: libreta.addToDictionary(word)
            case .informal:
                if !libreta.acceptedInformal.contains(word) { libreta.acceptedInformal.append(word) }
            }
        }
        session.notAnError(id)
        afterResolution(id)
    }

    private func afterResolution(_ id: UUID) {
        selectedErrorID = id
        save()
        paint()
    }

    private func save() {
        guard session.reviews > 0 || copied else { return }
        libreta.store.save(session, copied: copied)
    }

    // MARK: - Marcas

    func paint() {
        let local = session.reviews == 0 ? localIssues.map(\.range) : []
        let marks = session.markable.compactMap { error -> (range: NSRange, category: ErrorCategory, selected: Bool)? in
            guard let r = error.range else { return nil }
            return (r, error.categoria, error.id == selectedErrorID)
        }
        editor?.paint(local: local, marks: marks)
    }

    static func message(for error: ReviewError) -> String {
        switch error {
        case .missingAPIKey: "Falta la clave de Claude. Ponla en Ajustes."
        case .rateLimited: "Claude está saturado ahora. Prueba en un momento."
        case .refused: "Claude no quiso revisar este texto."
        case .malformedResponse: "La respuesta de Claude llegó rota. Vuelve a probar."
        case .network(let detail): "Sin conexión: \(detail)"
        case .server(let status, let message): "Error \(status) de la API" + (message.map { ": \($0)" } ?? ".")
        }
    }
}
