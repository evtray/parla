import SwiftUI
import SwiftData
import KeyboardShortcuts
import ParlaCore

struct MenuBarPopover: View {
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss
    @Query(MenuBarPopover.lastCard) private var last: [StoredCard]

    static var lastCard: FetchDescriptor<StoredCard> {
        var descriptor = FetchDescriptor<StoredCard>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = 1
        return descriptor
    }

    private var notices: NoticeList {
        NoticeList(runtime: state.runtimeNotices,
                   issues: state.setup.status.issues,
                   priority: state.blockedMode.map { state.setup.status.startBlockers(for: $0) } ?? [])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    ModeTile(model: tile(.voice)) { toggle(.voice) }
                    ModeTile(model: tile(.capture)) { capture() }
                }
                GridRow {
                    ModeTile(model: tile(.subtitles)) { toggle(.subtitles) }
                    ModeTile(model: tile(.live)) { live() }
                }
                GridRow {
                    let libreta = LibretaTileModel(
                        isOpen: state.libreta.isOpen,
                        shortcut: KeyboardShortcuts.getShortcut(for: .toggleLibreta)?.description)
                    TileButton(title: libreta.title, symbol: libreta.symbol, caption: libreta.caption,
                               isActive: libreta.isOpen) {
                        dismiss()
                        state.libreta.toggle()
                    }
                    .gridCellColumns(2)
                }
            }

            Button("Elegir otro recuadro…") { chooseLiveRegion() }
                .buttonStyle(.plain)
                .font(.caption)
                .underline()
                .foregroundStyle(Color.theme(.texto2))
                .frame(maxWidth: .infinity, alignment: .trailing)

            if !notices.visible.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(notices.visible) { notice in
                        switch notice {
                        case .setup(let issue):
                            SetupIssueRow(issue: issue, setup: state.setup) { open(.settings) }
                        case .runtime(let runtime):
                            RuntimeNoticeRow(notice: runtime) { state.dismiss(runtime) }
                        }
                    }
                    if notices.hiddenCount > 0 {
                        Button(notices.hiddenCount == 1 ? "y 1 más" : "y \(notices.hiddenCount) más") {
                            open(nil)
                        }
                        .buttonStyle(.plain)
                        .font(.caption)
                        .underline()
                        .foregroundStyle(Color.theme(.texto2))
                    }
                }
                .padding(10)
                .box()
            }

            if state.mode == .batch, !state.pending.isEmpty {
                Button(state.pending.count == 1
                       ? "Traducir 1 frase"
                       : "Traducir \(state.pending.count) frases") {
                    state.sendBatch()
                }
                .buttonStyle(.primary)
                .disabled(state.isSendingBatch)
                .frame(maxWidth: .infinity)
            }

            if state.review.remaining > 0 {
                Button(ReviewText.menu(remaining: state.review.remaining)) {
                    dismiss()
                    state.startReview()
                }
                .buttonStyle(.outline)
                .frame(maxWidth: .infinity)
            }

            if let card = last.first {
                Divider()
                LastPhraseView(card: card) { show(card) }
            }

            Divider()
            HStack {
                Button("Abrir Estudio") { open(nil) }
                    .buttonStyle(.outline)
                Spacer()
                IconButton("gearshape", help: "Ajustes", size: 28) { open(.settings) }
                IconButton("power", help: "Salir de Parla", size: 28) { NSApplication.shared.terminate(nil) }
            }
        }
        .padding(12)
        .frame(width: 300)
        .task { await state.setup.refresh() }
        .task { await state.review.refresh() }
        .background {
            Button("Ajustes") { open(.settings) }
                .keyboardShortcut(",", modifiers: .command)
                .hidden()
        }
    }

    private func tile(_ mode: ParlaMode) -> ModeTileModel {
        let isActive = switch mode {
        case .voice: state.isListening
        case .subtitles: state.isSubtitling
        case .live: state.liveSession != nil
        case .capture: false
        }
        return ModeTileModel(mode: mode, isActive: isActive,
                             shortcut: KeyboardShortcuts.getShortcut(for: mode.shortcutName)?.description)
    }

    /// Apagar siempre se puede. Encender con algo pendiente no arranca: los
    /// avisos ya están a la vista y lo que lo impide sube arriba.
    private func toggle(_ mode: ParlaMode) {
        let isOn = mode == .voice ? state.isListening : state.isSubtitling
        guard isOn || !state.isBlocked(mode) else { return }
        if mode == .voice {
            state.toggleListening()
        } else {
            state.toggleSubtitles()
        }
    }

    /// La cruz no debe tener el menú emergente delante.
    private func capture() {
        guard !state.isBlocked(.capture) else { return }
        dismiss()
        state.captureScreen()
    }

    /// Apagada, la enciende; encendida, abre su panel: en las vistas A y C es
    /// la forma de llegar a él. Se termina desde el panel o con ⌃⌥L.
    private func live() {
        dismiss()
        if state.liveSession != nil {
            state.live.showPanel()
        } else {
            guard !state.isBlocked(.live) else { return }
            state.toggleLiveReading()
        }
    }

    /// Como la casilla apagada, pero sin arrancar con lo recordado.
    private func chooseLiveRegion() {
        guard !state.isBlocked(.live) else { return }
        dismiss()
        state.chooseLiveRegion()
    }

    private func open(_ section: StudioSection?) {
        dismiss()
        state.windows.showStudio(section)
    }

    private func show(_ card: StoredCard) {
        dismiss()
        state.windows.showStudio(card: card.id)
    }
}
