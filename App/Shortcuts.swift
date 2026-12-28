import KeyboardShortcuts
import ParlaCore

extension KeyboardShortcuts.Name {
    static let toggleListening = Self("toggleListening",
                                      default: .init(.space, modifiers: [.control, .option]))
    static let captureScreen = Self("captureScreen",
                                    initial: .init(.c, modifiers: [.control, .option]))
    static let toggleSubtitles = Self("toggleSubtitles",
                                      initial: .init(.s, modifiers: [.control, .option]))
    static let toggleLiveReading = Self("toggleLiveReading",
                                        initial: .init(.l, modifiers: [.control, .option]))
    static let readLiveNow = Self("readLiveNow",
                                  initial: .init(.r, modifiers: [.control, .option]))
    /// E de «explicar»: explica lo seleccionado en la app de delante.
    static let lookUpSelection = Self("lookUpSelection",
                                      initial: .init(.e, modifiers: [.control, .option]))
    /// El de Tilde, para no cambiarle la costumbre a Edwin.
    static let toggleLibreta = Self("toggleLibreta",
                                    initial: .init(.t, modifiers: [.control, .option, .command]))
}

extension ParlaMode {
    /// El atajo global de cada modo, para enseñarlo donde se ofrece el modo.
    var shortcutName: KeyboardShortcuts.Name {
        switch self {
        case .voice: .toggleListening
        case .capture: .captureScreen
        case .subtitles: .toggleSubtitles
        case .live: .toggleLiveReading
        }
    }
}
