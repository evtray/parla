import SwiftData
import SwiftUI
import ParlaCore

/// Las notas de la libreta por día, con sus errores y en qué quedaron.
struct LibretaSection: View {
    @Query(sort: \NoteRecord.updatedAt, order: .reverse) private var notes: [NoteRecord]
    @Query(sort: \ErrorRecord.at) private var errors: [ErrorRecord]

    private var days: [(day: Date, notes: [NoteRecord])] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: notes) { calendar.startOfDay(for: $0.updatedAt) }
        return groups.keys.sorted(by: >).map { ($0, groups[$0]!) }
    }

    private var errorsByNote: [UUID: [ErrorRecord]] {
        Dictionary(grouping: errors) { $0.noteID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if notes.isEmpty {
                    EmptyLine("Cada nota que revisas o copias en la libreta aparece aquí.")
                }
                ForEach(days, id: \.day) { day in
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(day.day.formatted(date: .complete, time: .omitted))
                        ForEach(day.notes) { note in
                            NoteRow(note: note, errors: errorsByNote[note.id] ?? [])
                        }
                    }
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.horizontal, 34)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(Color.theme(.fondo))
    }
}

private struct NoteRow: View {
    let note: NoteRecord
    let errors: [ErrorRecord]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(note.updatedAt.formatted(date: .omitted, time: .shortened))
                Text("· \(note.words) palabras")
                if note.copied { Text("· copiada") }
            }
            .font(.figure(.caption))
            .foregroundStyle(Color.theme(.texto3))
            if !note.context.isEmpty {
                Text("Contexto: \(note.context)").font(.callout).foregroundStyle(Color.theme(.texto2))
            }
            if let text = note.text {
                Text(text).foregroundStyle(Color.theme(.texto)).textSelection(.enabled)
            } else {
                Text("Texto borrado a los 30 días").italic().foregroundStyle(Color.theme(.texto3))
            }
            ForEach(errors) { error in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle()
                        .fill(Color(nsColor: ErrorCategory(rawValue: error.categoria)?.color ?? .theme(.texto3)))
                        .frame(width: 7, height: 7)
                    Text("«\(error.fragmento)» → «\(error.correccion)»").foregroundStyle(Color.theme(.texto))
                    Text(ErrorCategory(rawValue: error.categoria)?.title ?? error.categoria)
                        .font(.caption).foregroundStyle(Color.theme(.texto2))
                    Spacer()
                    Text(Self.label(error.state)).font(.caption).foregroundStyle(Color.theme(.texto2))
                }
                .font(.callout)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .box()
    }

    static func label(_ raw: String) -> String {
        switch ErrorState(rawValue: raw) {
        case .fixedByHim: "Lo arreglaste"
        case .revealed: "Visto"
        case .notAnError: "No era error"
        case .pending, nil: "Pendiente"
        }
    }
}
