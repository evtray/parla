import AppKit
import SwiftUI

/// Lo que se pide con el teclado en la ventana de escucha.
enum ListeningCommand { case playPause, previous, next }

/// El texto de la ventana de escucha: de solo lectura, seleccionable, con la
/// palabra que suena resaltada.
///
/// `NSTextView` y no `Text` de SwiftUI: SwiftUI no dice qué texto está
/// seleccionado, y aquí elegir unas palabras es lo que las hace sonar. TextKit 1
/// porque sus atributos temporales resaltan sin tocar el texto.
struct ListeningTextView: NSViewRepresentable {
    let text: String
    let currentWord: NSRange?
    let selection: NSRange?
    let onClick: (Int) -> Void
    let onSelect: (NSRange) -> Void
    let onCommand: (ListeningCommand) -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let storage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layoutManager.addTextContainer(container)

        let textView = ListeningNSTextView(frame: .zero, textContainer: container)
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.textContainerInset = NSSize(width: 20, height: 18)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude,
                                  height: CGFloat.greatestFiniteMagnitude)

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? ListeningNSTextView else { return }
        textView.onClick = onClick
        textView.onSelect = onSelect
        textView.onCommand = onCommand
        if textView.string != text {
            textView.show(text)
        }
        textView.highlight(currentWord)
        // El reproductor quitó la selección (⏮, ⏭, un clic): la vista también.
        // Nunca a mitad de un arrastre, que es cuando se está eligiendo.
        if selection == nil, textView.selectedRange().length > 0, NSEvent.pressedMouseButtons == 0 {
            textView.setSelectedRange(NSRange(location: textView.selectedRange().location, length: 0))
        }
    }
}

final class ListeningNSTextView: NSTextView {
    var onClick: ((Int) -> Void)?
    var onSelect: ((NSRange) -> Void)?
    var onCommand: ((ListeningCommand) -> Void)?

    /// Un clic espera antes de sonar: si llega otro, era un doble clic y suena
    /// solo la palabra.
    private var pendingClick: Task<Void, Never>?
    private var highlighted: NSRange?

    /// Serif de 18 pt: `Theme.english` en AppKit.
    private static let font: NSFont = {
        let base = NSFont.systemFont(ofSize: 18)
        return base.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: 18) } ?? base
    }()

    private static var highlightColor: NSColor {
        (NSColor(named: "AccentColor") ?? .controlAccentColor).withAlphaComponent(0.35)
    }

    func show(_ text: String) {
        highlighted = nil
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        paragraph.paragraphSpacing = 8
        textStorage?.setAttributedString(NSAttributedString(string: text, attributes: [
            .font: Self.font,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: paragraph,
        ]))
        setSelectedRange(NSRange(location: 0, length: 0))
        scrollToBeginningOfDocument(nil)
        window?.makeFirstResponder(self)
    }

    func highlight(_ word: NSRange?) {
        guard word != highlighted, let layoutManager, let textContainer else { return }
        if let highlighted {
            layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: highlighted)
        }
        highlighted = nil
        guard let word, NSMaxRange(word) <= (string as NSString).length else { return }
        layoutManager.addTemporaryAttribute(.backgroundColor, value: Self.highlightColor,
                                            forCharacterRange: word)
        highlighted = word
        // Que la palabra que suena siempre esté a la vista.
        let glyphs = layoutManager.glyphRange(forCharacterRange: word, actualCharacterRange: nil)
        let rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
            .offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y)
        if !visibleRect.contains(rect) { scrollRangeToVisible(word) }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }

    override func mouseDown(with event: NSEvent) {
        pendingClick?.cancel()
        pendingClick = nil
        // Vuelve al soltar el botón, con la selección ya hecha.
        super.mouseDown(with: event)
        let selected = selectedRange()
        if selected.length > 0 {
            onSelect?(selected)
        } else if event.clickCount == 1 {
            let location = selected.location
            pendingClick = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                self?.onClick?(location)
            }
        }
    }

    /// Espacio, ← y → manejan la escucha en vez de mover el cursor. Con una
    /// tecla modificadora (⇧← amplía la selección) siguen siendo del texto.
    override func keyDown(with event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard modifiers.isEmpty else { return super.keyDown(with: event) }
        switch event.keyCode {
        case 49: onCommand?(.playPause)
        case 123: onCommand?(.previous)
        case 124: onCommand?(.next)
        default: super.keyDown(with: event)
        }
    }
}
