import KeyboardShortcuts
import SwiftData
import SwiftUI

/// Los textos de una fila de «Para estudiar», aparte de la vista para probarlos.
enum StudyRowText {
    /// La oración del primer ejemplo con la unidad en seminegrita y subrayada;
    /// sin ejemplo, la unidad sola.
    static func highlighted(_ item: StudyItem) -> AttributedString {
        guard let sentence = item.sortedExamples.first?.sentence else { return AttributedString(item.unit) }
        return marked(item.unit, in: sentence, font: .callout.weight(.semibold))
    }

    static func marked(_ unit: String, in sentence: String, font: Font) -> AttributedString {
        var text = AttributedString(sentence)
        if let range = ExpressionHighlight.ranges(of: [unit], in: sentence).first,
           let attributed = Range(range, in: text) {
            text[attributed].underlineStyle = .single
            text[attributed].font = font
        }
        return text
    }

    /// Solo si hay más de uno: el primero ya se ve.
    static func exampleCount(_ item: StudyItem) -> String? {
        let count = item.examples?.count ?? 0
        return count > 1 ? "\(count) ejemplos" : nil
    }
}

/// Lo guardado de las consultas, lo más reciente arriba.
struct StudySection: View {
    let onHear: (String) -> Void
    @Environment(\.modelContext) private var context
    @Query(sort: \StudyItem.createdAt, order: .reverse) private var items: [StudyItem]
    @State private var deleteFailed = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if deleteFailed {
                    Banner(tone: .danger) { Text("No se pudo borrar. Inténtalo otra vez.") }
                        .padding(.bottom, 12)
                }
                if items.isEmpty { EmptyLine(emptyMessage) }
                ForEach(items) { item in
                    StudyRow(item: item, onHear: { onHear(item.unit) })
                        .contextMenu {
                            Button("Escuchar") { onHear(item.unit) }
                            Divider()
                            Button("Borrar", role: .destructive) { delete(item) }
                        }
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.horizontal, 34)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(Color.theme(.fondo))
    }

    private var emptyMessage: String {
        let start = "Todavía no has guardado nada. "
        guard let shortcut = KeyboardShortcuts.getShortcut(for: .lookUpSelection)?.description else {
            return start + "Ponle un atajo a «Consultar la selección» en Ajustes."
        }
        return start + "Selecciona una palabra en cualquier app y pulsa \(shortcut)."
    }

    /// En el contexto de la vista, como el historial: borrar en otro hilo dejaría
    /// un momento a la vista una fila que ya no existe.
    private func delete(_ item: StudyItem) {
        context.delete(item)
        do {
            try context.save()
            deleteFailed = false
        } catch {
            context.rollback()
            Log.pipeline.error("no se pudo borrar de Para estudiar: \(error.localizedDescription)")
            deleteFailed = true
        }
    }
}

private struct StudyRow: View {
    let item: StudyItem
    let onHear: () -> Void

    var body: some View {
        let example = item.sortedExamples.first
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.unit)
                        .font(.title3.weight(.semibold))
                    if !item.level.isEmpty {
                        Badge(item.level).help("Nivel aproximado de este significado")
                    }
                }
                Text(item.meaning)
                if let example {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(StudyRowText.highlighted(item))
                        if !example.translation.isEmpty {
                            Text(example.translation).foregroundStyle(Color.theme(.texto2))
                        }
                    }
                    .font(.callout)
                    .padding(.top, 4)
                }
                if let count = StudyRowText.exampleCount(item) {
                    Text(count)
                        .font(.figure(.caption))
                        .foregroundStyle(Color.theme(.texto3))
                }
            }
            .foregroundStyle(Color.theme(.texto))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            IconButton("speaker.wave.2", help: "Escuchar en inglés", size: 24, action: onHear)
        }
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.theme(.linea))
                .frame(height: 1)
        }
    }
}
