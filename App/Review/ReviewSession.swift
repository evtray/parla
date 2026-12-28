import Foundation
import Observation
import ParlaCore

/// El repaso del día en el panel: una pregunta cada vez, con la respuesta
/// tapada hasta que se pide.
@MainActor
@Observable
final class ReviewSession {
    private struct Turn {
        let prompt: ReviewPrompt
        /// Ya se preguntó en este repaso y no se recordó.
        var isRepeat = false
    }

    private var turns: [Turn] = []
    private(set) var position = 0
    private(set) var showsAnswer = false
    private(set) var isOpen = false
    /// El último repaso no se pudo guardar: la pregunta sigue ahí.
    private(set) var saveFailed = false
    private var dismissedAt: Date?

    @ObservationIgnored private let store: StudyStore
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar = Calendar.current
    @ObservationIgnored private var loadedAt: Date?
    /// Desde cuándo se ve lo que hay: la pregunta o la respuesta.
    @ObservationIgnored private var shownAt = Date.distantPast
    @ObservationIgnored private var seconds: TimeInterval = 0
    @ObservationIgnored private var isSaving = false

    /// «Ver respuesta» y los botones de calificar caen en el mismo sitio: lo
    /// pulsado antes de esto es un doble clic, no una respuesta.
    private static let shortestLook: TimeInterval = 0.4

    init(store: StudyStore, preferences: Preferences = .shared, now: @escaping () -> Date = { Date() }) {
        self.store = store
        self.preferences = preferences
        self.now = now
        dismissedAt = preferences.reviewDismissedAt
    }

    var current: ReviewPrompt? { turns.indices.contains(position) ? turns[position].prompt : nil }
    var total: Int { turns.count }
    var remaining: Int { turns.count - position }
    var isFinished: Bool { !turns.isEmpty && remaining == 0 }
    /// Las distintas: la que se olvidó y volvió cuenta una vez.
    var reviewedCount: Int { turns.prefix(position).count { !$0.isRepeat } }

    /// Si sale en el panel. Terminado se queda hasta que se pliega.
    var isVisible: Bool {
        if isOpen { return true }
        let isDismissed = dismissedAt.map { calendar.isDate($0, inSameDayAs: now()) } ?? false
        return remaining > 0 && !isDismissed
    }

    /// Mira qué toca hoy. Un repaso empezado no se toca.
    func refresh() async {
        guard canReload else { return }
        let prompts = await store.reviewPrompts(now: now(), calendar: calendar)
        // Mientras leía pudo abrirse.
        guard canReload else { return }
        loadedAt = now()
        turns = prompts.map { Turn(prompt: $0) }
        position = 0
        showsAnswer = false
        saveFailed = false
        isOpen = false
    }

    private var canReload: Bool {
        if isOpen { return isFinished && !isLoadedToday }
        let isUnderway = !isFinished && (position > 0 || showsAnswer)
        return !(isUnderway && isLoadedToday)
    }

    private var isLoadedToday: Bool {
        loadedAt.map { calendar.isDate($0, inSameDayAs: now()) } ?? false
    }

    func open() {
        guard remaining > 0 else { return }
        dismissedAt = nil
        preferences.reviewDismissedAt = nil
        isOpen = true
        shownAt = now()
    }

    func fold() { isOpen = false }

    /// ✕: hoy ya no sale solo. El menú lo sigue ofreciendo.
    func dismissForToday() {
        isOpen = false
        guard remaining > 0 else { return }
        dismissedAt = now()
        preferences.reviewDismissedAt = dismissedAt
    }

    func reveal() {
        let look = now().timeIntervalSince(shownAt)
        guard current != nil, !showsAnswer, look >= Self.shortestLook else { return }
        seconds = look
        showsAnswer = true
        shownAt = now()
    }

    func grade(_ grade: ReviewGrade) async {
        guard turns.indices.contains(position), showsAnswer, !isSaving,
              now().timeIntervalSince(shownAt) >= Self.shortestLook else { return }
        isSaving = true
        defer { isSaving = false }
        let turn = turns[position]
        do {
            try await store.recordReview(of: turn.prompt.id, grade: grade, seconds: seconds,
                                         isRepeat: turn.isRepeat, now: now(), calendar: calendar)
        } catch {
            Log.pipeline.error("no se pudo guardar el repaso: \(error.localizedDescription)")
            saveFailed = true
            return
        }
        saveFailed = false
        // Hasta recordarla una vez; los demás intentos, otro día.
        if grade == .forgotten { turns.append(Turn(prompt: turn.prompt, isRepeat: true)) }
        position += 1
        showsAnswer = false
        shownAt = now()
    }
}
