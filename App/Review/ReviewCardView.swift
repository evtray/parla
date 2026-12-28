import ParlaCore
import SwiftUI

/// Los textos del repaso, aparte de la vista para probarlos.
enum ReviewText {
    /// La palabra, si no se puede marcar en su oración: guardada sin contexto,
    /// o un bloque que ahí va partido («look it up»).
    static func title(_ prompt: ReviewPrompt) -> String? {
        guard let sentence = prompt.sentence,
              !ExpressionHighlight.ranges(of: [prompt.unit], in: sentence).isEmpty
        else { return prompt.unit }
        return nil
    }

    static func sentence(_ prompt: ReviewPrompt) -> AttributedString? {
        prompt.sentence.map { StudyRowText.marked(prompt.unit, in: $0, font: .title3.weight(.semibold)) }
    }

    static func folded(remaining: Int) -> String { "\(remaining) por repasar" }
    static func menu(remaining: Int) -> String { "Repasar lo guardado · \(remaining)" }
    static func finished(_ count: Int) -> String { "Listo por hoy. Repasaste \(count)." }
}

/// El repaso en el panel. Plegado es una línea, para no tapar lo que se acaba
/// de pedir; abierto, una pregunta cada vez.
struct ReviewCardView: View {
    let session: ReviewSession
    let onHear: (String) -> Void
    let onDismiss: () -> Void
    @Environment(\.revealInScroll) private var reveal

    private static let scrollID = "repaso"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if session.isOpen {
                if let prompt = session.current {
                    question(prompt)
                    if session.showsAnswer { answer(prompt) } else { revealButton }
                } else {
                    Text(ReviewText.finished(session.reviewedCount))
                        .font(.callout)
                }
            }
        }
        .foregroundStyle(Color.theme(.texto))
        .padding(.horizontal, 14)
        .padding(.vertical, session.isOpen ? 12 : 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .box(radius: ThemeRadius.tarjeta)
        .id(Self.scrollID)
        // Al abrirse desde el menú con el panel bajado, y al crecer con la
        // respuesta: los botones quedarían escondidos.
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { _ in
            if session.isOpen { reveal(Self.scrollID) }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.theme(.texto3))
                    .rotationEffect(.degrees(session.isOpen ? 90 : 0))
                    .frame(width: 10)
                Text("🔁 Repaso")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.theme(.texto2))
                    .fixedSize()
                if !session.isOpen {
                    Text(ReviewText.folded(remaining: session.remaining))
                        .font(.caption)
                } else if session.current != nil {
                    Text("\(session.position + 1) de \(session.total)")
                        .font(.figure(.caption))
                        .foregroundStyle(Color.theme(.texto3))
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.easeOut(duration: 0.18)) {
                    if session.isOpen { session.fold() } else { session.open() }
                }
            }
            .help(session.isOpen ? "Plegar" : "Empezar el repaso")
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            if session.isOpen, let prompt = session.current {
                IconButton("speaker.wave.2", help: "Escuchar en inglés", size: 24) { onHear(prompt.unit) }
            }
            IconButton("xmark", help: session.isFinished ? "Quitar del panel" : "Dejarlo por hoy", size: 24,
                       action: onDismiss)
        }
    }

    private func question(_ prompt: ReviewPrompt) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let title = ReviewText.title(prompt) {
                Text(title).font(.title3.weight(.semibold))
            }
            if let sentence = ReviewText.sentence(prompt) {
                Text(sentence).font(ReviewText.title(prompt) == nil ? .title3 : .callout)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var revealButton: some View {
        Button("Ver respuesta") { session.reveal() }
            .buttonStyle(.outline)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func answer(_ prompt: ReviewPrompt) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(prompt.meaning).font(.body.weight(.medium))
                if !prompt.translation.isEmpty {
                    Text(prompt.translation)
                        .font(.callout)
                        .foregroundStyle(Color.theme(.texto2))
                }
            }
            if !prompt.warning.isEmpty {
                Label(prompt.warning, systemImage: "exclamationmark.triangle").font(.callout)
            }
            if session.saveFailed {
                Banner(tone: .danger) { Text("No se pudo guardar el repaso. Inténtalo otra vez.") }
            }
            FlowLayout {
                Button("No me acordé") { grade(.forgotten) }
                Button("Me costó") { grade(.hard) }
                Button("La sabía") { grade(.known) }
            }
            .buttonStyle(.outline)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func grade(_ grade: ReviewGrade) {
        Task { await session.grade(grade) }
    }
}
