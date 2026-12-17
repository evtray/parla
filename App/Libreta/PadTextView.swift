import AppKit
import SwiftUI
import ParlaCore

struct PadTextView: NSViewRepresentable {
    let model: PadModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false

        let textView = NSTextView(usingTextLayoutManager: false)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.font = .systemFont(ofSize: 15)
        textView.drawsBackground = false
        textView.textColor = .theme(.texto)
        textView.insertionPointColor = .theme(.texto)
        textView.textContainerInset = NSSize(width: 10, height: 12)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        // Si macOS arregla el error, Edwin no aprende nada.
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.smartInsertDeleteEnabled = false
        textView.enabledTextCheckingTypes = 0
        // Ni la predicción en gris ni «Corregir» de Writing Tools: darían la respuesta.
        textView.inlinePredictionType = .no
        textView.writingToolsBehavior = .none
        textView.delegate = context.coordinator

        scroll.documentView = textView
        context.coordinator.textView = textView
        model.editor = context.coordinator
        return scroll
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate, PadEditor {
        let model: PadModel
        weak var textView: NSTextView?
        /// Los cambios avisados desde el último `textDidChange` (un ⌘Z puede traer varios).
        private var hints: [(range: NSRange, replacement: String)] = []
        /// Entre `shouldChangeTextIn` y `textDidChange` el cursor ya se movió
        /// pero el texto de la sesión todavía no: el cursor se mira al final.
        private var editing = false

        init(model: PadModel) {
            self.model = model
        }

        // MARK: NSTextViewDelegate

        func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange, replacementString: String?) -> Bool {
            if let replacementString { hints.append((range, replacementString)) }
            editing = true
            return true
        }

        func textDidChange(_ notification: Notification) {
            model.didEdit(hints: hints)
            hints = []
            editing = false
            if let textView, !textView.hasMarkedText() {
                model.cursorMoved(to: textView.selectedRange().location)
            }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView, !editing, !textView.hasMarkedText() else { return }
            model.cursorMoved(to: textView.selectedRange().location)
        }

        // MARK: PadEditor

        var currentText: String { textView?.string ?? "" }

        func applyAll(_ edits: [(range: NSRange, replacement: String)]) {
            guard let textView, !edits.isEmpty else { return }
            let undo = textView.undoManager
            textView.breakUndoCoalescing()
            undo?.beginUndoGrouping()
            for edit in edits where NSMaxRange(edit.range) <= (textView.string as NSString).length {
                textView.insertText(edit.replacement, replacementRange: edit.range)
            }
            undo?.endUndoGrouping()
            undo?.setActionName("Corrígelo ya")
            textView.breakUndoCoalescing()
        }

        func paint(local: [NSRange], marks: [(range: NSRange, category: ErrorCategory, selected: Bool)]) {
            guard let textView, let layout = textView.layoutManager else { return }
            let length = (textView.string as NSString).length
            let all = NSRange(location: 0, length: length)
            for key in [NSAttributedString.Key.underlineStyle, .underlineColor, .backgroundColor] {
                layout.removeTemporaryAttribute(key, forCharacterRange: all)
            }
            func valid(_ r: NSRange) -> Bool { r.location >= 0 && NSMaxRange(r) <= length && r.length > 0 }
            for range in local where valid(range) {
                layout.addTemporaryAttributes([
                    .underlineStyle: NSUnderlineStyle.single.union(.patternDot).rawValue,
                    .underlineColor: NSColor.theme(.peligro),
                ], forCharacterRange: range)
            }
            for mark in marks where valid(mark.range) {
                var attributes: [NSAttributedString.Key: Any] = [
                    .underlineStyle: NSUnderlineStyle.thick.rawValue,
                    .underlineColor: mark.category.color,
                ]
                if mark.selected { attributes[.backgroundColor] = mark.category.color.withAlphaComponent(0.15) }
                layout.addTemporaryAttributes(attributes, forCharacterRange: mark.range)
            }
        }

        func clear() {
            textView?.string = ""
            textView?.undoManager?.removeAllActions()
        }

        func focus() {
            guard let textView else { return }
            textView.window?.makeFirstResponder(textView)
        }
    }
}

extension ErrorCategory {
    /// Los colores de las marcas salen del tema (`tema.json`, fichas `marca…`).
    var color: NSColor {
        switch self {
        case .desliz: .theme(.marcaDesliz)
        case .ortografia: .theme(.marcaOrtografia)
        case .puntuacion: .theme(.marcaPuntuacion)
        case .redaccion: .theme(.marcaRedaccion)
        }
    }
}
