import AppKit
import ParlaCore
import SwiftUI

/// Un texto de una captura o del historial: en inglés se puede consultar; en
/// español es un `Text` como los demás.
struct CardText: View {
    /// Lo pulsado y la oración donde está.
    typealias LookUp = @MainActor (String, String?) -> Void

    let text: AttributedString
    let font: Font
    let color: ThemeToken
    /// `nil` si no es inglés.
    let onLookUp: LookUp?

    var body: some View {
        if let onLookUp {
            EnglishText(text: text, font: font, color: color, onLookUp: onLookUp)
        } else {
            Text(text).font(font).foregroundStyle(Color.theme(color))
        }
    }
}

/// Un texto en inglés que responde al doble clic (la palabra), al triple (la
/// oración) y a arrastrar (las palabras que toca). Se ve y se copia como un
/// `Text` seleccionable.
///
/// `NSTextView` y no `Text`: SwiftUI no dice qué palabra se pulsó.
struct EnglishText: View {
    /// Con el Markdown de línea ya resuelto.
    let text: AttributedString
    let font: Font
    let color: ThemeToken
    let onLookUp: CardText.LookUp
    @Environment(\.fontResolutionContext) private var fontContext

    var body: some View {
        let base = resolved(font)
        EnglishTextView(look: .init(text: text, font: base, color: color),
                        styled: styled, onLookUp: onLookUp)
            // Sin esto, la viñeta de una lista no queda a la altura de su texto.
            .alignmentGuide(.firstTextBaseline) { _ in NSLayoutManager().defaultBaselineOffset(for: base) }
    }

    private func resolved(_ font: Font) -> NSFont {
        font.resolve(in: fontContext).ctFont as NSFont
    }

    private func styled() -> NSAttributedString {
        let result = NSMutableAttributedString()
        for run in text.runs {
            let intent = run.inlinePresentationIntent ?? []
            var font = font
            if intent.contains(.stronglyEmphasized) { font = font.bold() }
            if intent.contains(.emphasized) { font = font.italic() }
            if intent.contains(.code) { font = font.monospaced() }
            var attributes: [NSAttributedString.Key: Any] = [
                .font: resolved(font), .foregroundColor: NSColor.theme(color),
            ]
            if intent.contains(.strikethrough) {
                attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            }
            if let link = run.link { attributes[.link] = link }
            result.append(NSAttributedString(string: String(text[run.range].characters),
                                             attributes: attributes))
        }
        return result
    }
}

private struct EnglishTextView: NSViewRepresentable {
    /// Lo que decide cómo se ve. Si no cambia, el texto no se toca y la palabra
    /// marcada se queda marcada.
    struct Look: Equatable {
        let text: AttributedString
        let font: NSFont
        let color: ThemeToken
    }

    let look: Look
    let styled: () -> NSAttributedString
    let onLookUp: CardText.LookUp

    final class Coordinator { var look: Look? }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> LookupTextView { .make() }

    func updateNSView(_ view: LookupTextView, context: Context) {
        view.onLookUp = onLookUp
        guard context.coordinator.look != look else { return }
        context.coordinator.look = look
        view.textStorage?.setAttributedString(styled())
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: LookupTextView, context: Context) -> CGSize? {
        nsView.size(fitting: proposal.width)
    }
}

final class LookupTextView: NSTextView {
    var onLookUp: CardText.LookUp?

    /// Un doble clic espera un momento: si llega otro clic, era la oración.
    private static let tripleClickPause = Duration.milliseconds(250)
    private var pendingLookUp: Task<Void, Never>?

    /// Nadie más lo retiene: la vista solo guarda su contenedor.
    private var storage: NSTextStorage?
    /// Mide a otro ancho sin mover el texto que se está pintando.
    private var measuring: NSTextContainer?

    /// TextKit 1, como en «Escuchar».
    static func make() -> LookupTextView {
        func container() -> NSTextContainer {
            let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
            container.lineFragmentPadding = 0
            return container
        }
        let storage = NSTextStorage()
        let (shown, measuring) = (container(), container())
        for container in [shown, measuring] {
            let layoutManager = NSLayoutManager()
            storage.addLayoutManager(layoutManager)
            layoutManager.addTextContainer(container)
        }
        shown.widthTracksTextView = true

        let view = LookupTextView(frame: .zero, textContainer: shown)
        view.storage = storage
        view.measuring = measuring
        view.isEditable = false
        view.isSelectable = true
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.isVerticallyResizable = false
        view.isHorizontallyResizable = false
        view.linkTextAttributes = [
            .foregroundColor: NSColor(named: "AccentColor") ?? .controlAccentColor,
            .cursor: NSCursor.pointingHand,
        ]
        view.setAccessibilityRole(.staticText)
        return view
    }

    /// Sin ancho propuesto, en una sola línea.
    func size(fitting width: CGFloat?) -> CGSize {
        guard let measuring, let layoutManager = measuring.layoutManager else { return .zero }
        // Un contenedor de ancho 0 no tiene límite: sería lo contrario de lo que se pide.
        let width = min(max(width ?? .infinity, 20), 1_000_000)
        measuring.size = NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        layoutManager.ensureLayout(for: measuring)
        let used = layoutManager.usedRect(for: measuring)
        return CGSize(width: used.width.rounded(.up), height: used.height.rounded(.up))
    }

    // MARK: - El ratón

    /// El panel nunca es la ventana con foco: sin esto, el primer clic se pierde.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// El panel se arrastra por el fondo, y este texto es transparente.
    override var mouseDownCanMoveWindow: Bool { false }

    /// Mientras dura un arrastre sin doble clic.
    private var isDragging = false

    override func mouseDown(with event: NSEvent) {
        pendingLookUp?.cancel()
        pendingLookUp = nil
        isDragging = event.clickCount == 1
        defer { isDragging = false }
        // Al apretar un momento sobre algo marcado, macOS lo toma para moverlo a
        // otro sitio: sin nada marcado, siempre selecciona. ⇧ amplía lo que había.
        if isDragging, !event.modifierFlags.contains(.shift) {
            setSelectedRange(NSRange(location: selectedRange().location, length: 0))
        }
        // Vuelve al soltar el botón, con la selección ya hecha.
        super.mouseDown(with: event)
        if event.clickCount == 2 {
            pendingLookUp = Task { [weak self] in
                try? await Task.sleep(for: Self.tripleClickPause)
                guard !Task.isCancelled else { return }
                self?.lookUpSelection()
            }
        } else {
            // Tres clics, o un arrastre; un clic suelto no deja nada marcado.
            lookUpSelection()
        }
    }

    /// Este texto se selecciona; no se lleva a otro sitio.
    override func dragSelection(with event: NSEvent, offset mouseOffset: NSSize, slideBack: Bool) -> Bool { false }

    /// Tres clics eligen la oración, no el párrafo. Al arrastrar se marcan
    /// palabras enteras, y se ve lo que se va a consultar.
    override func selectionRange(forProposedRange proposed: NSRange,
                                 granularity: NSSelectionGranularity) -> NSRange {
        if isDragging, granularity == .selectByCharacter { return words(touchedBy: proposed) }
        guard granularity == .selectByParagraph, let range = Range(proposed, in: string)
        else { return super.selectionRange(forProposedRange: proposed, granularity: granularity) }
        return NSRange(SentenceContext.sentenceRange(in: string, around: range), in: string)
    }

    private func words(touchedBy proposed: NSRange) -> NSRange {
        // Una sola letra es la mano que tiembla al pulsar.
        guard proposed.length > 1 else { return NSRange(location: proposed.location, length: 0) }
        let words = super.selectionRange(forProposedRange: proposed, granularity: .selectByWord)
        guard var range = Range(words, in: string) else { return words }
        while let last = string[range].last, last.isWhitespace {
            range = range.lowerBound..<string.index(before: range.upperBound)
        }
        while let first = string[range].first, first.isWhitespace {
            range = string.index(after: range.lowerBound)..<range.upperBound
        }
        return NSRange(range, in: string)
    }

    /// La palabra marcada es la que se explica: al pulsar en otro texto, este se desmarca.
    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        setSelectedRange(NSRange(location: selectedRange().location, length: 0))
        return true
    }

    private func lookUpSelection() {
        guard let range = Range(selectedRange(), in: string) else { return }
        let text = string[range].trimmingCharacters(in: .whitespacesAndNewlines)
        // Un signo o un número suelto no tienen nada que explicar.
        guard text.contains(where: \.isLetter) else { return }
        onLookUp?(text, SentenceContext.sentence(in: string, around: range))
    }
}
