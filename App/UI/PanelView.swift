import ParlaCore
import SwiftUI

struct PanelView: View {
    @Bindable var state: AppState

    /// La cola se enseña también con la escucha apagada: apagar no manda nada,
    /// así que el botón de traducir tiene que seguir a la vista.
    private var showsQueue: Bool {
        state.mode == .batch
            && (!state.pending.isEmpty || state.isSendingBatch || state.batchError != nil)
    }

    var body: some View {
        PanelChrome(title: "Parla",
                    onClose: { state.hidePanel() },
                    closeDisabledReason: state.panelCanClose
                        ? nil : "Apaga la escucha para cerrar el panel",
                    status: { if state.isListening { ListeningBadge() } },
                    content: { scroll })
    }

    private var scroll: some View {
        RevealingScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let progress = state.downloadProgress {
                    ProgressView("Descargando modelo de español…", value: progress)
                        .font(.caption)
                }

                if !state.partialText.isEmpty {
                    Text(state.partialText)
                        .font(.callout)
                        .foregroundStyle(Color.theme(.texto3))
                        .lineLimit(2)
                }

                ForEach(state.panelIssues) { issue in
                    SetupIssueRow(issue: issue, setup: state.setup) {
                        state.windows.showStudio(.settings)
                    }
                }

                if let error = state.captureError {
                    Banner(tone: .danger) { Text(error) }
                }

                if let notice = state.lookupNotice {
                    Banner {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(notice.message)
                                .fixedSize(horizontal: false, vertical: true)
                            if notice == .noPermission {
                                Button("Abrir Ajustes del Sistema") { state.openAccessibilitySettings() }
                                    .buttonStyle(.outline)
                            }
                        }
                    } trailing: {
                        IconButton("xmark", help: "Quitar", size: 24) { state.dismissLookupNotice() }
                    }
                }

                if let warning = state.silentInputWarning {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(Color.theme(.texto2))
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let error = state.setupError {
                    Banner(tone: .danger) {
                        Text(error).fixedSize(horizontal: false, vertical: true)
                    } trailing: {
                        IconButton("xmark", help: "Quitar", size: 24) { state.dismiss(.setup(error)) }
                    }
                }

                if state.review.isVisible {
                    ReviewCardView(session: state.review,
                                   onHear: { state.say($0) },
                                   onDismiss: { state.dismissReview() })
                }

                if showsQueue {
                    QueueView(utterances: state.pendingPreview,
                              total: state.pending.count,
                              isSending: state.isSendingBatch,
                              error: state.batchError,
                              onSend: { state.sendBatch() },
                              onDiscard: { state.discardPending() })
                }

                if !state.batchSummary.isEmpty {
                    SummaryView(lines: state.batchSummary)
                }

                ForEach(state.visibleCards) { card in
                    if card.capture != nil {
                        CaptureCardView(presentation: card,
                                        lookup: InlineLookup(state: state),
                                        onRetry: { state.retry(card) },
                                        onReclassify: { state.reclassify(card, as: $0) },
                                        onHear: { state.hear($0) },
                                        onDismiss: { state.dismissCard(card) })
                    } else if card.lookup != nil {
                        LookupCardView(presentation: card,
                                       saveState: { state.saveState(for: card, meaningIndex: $0) },
                                       onSave: { state.save(card, meaningIndex: $0) },
                                       onLookUp: { state.lookUp($0, inside: card) },
                                       onHear: { state.say($0) },
                                       onRetry: { state.retry(card) },
                                       onDismiss: { state.dismissCard(card) })
                    } else {
                        CardView(presentation: card) { state.retry(card) }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .animation(.easeOut(duration: 0.18), value: state.visibleCards.count)
        .animation(.easeOut(duration: 0.18), value: state.pending.count)
    }
}
