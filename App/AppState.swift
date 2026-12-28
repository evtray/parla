import AVFoundation
import AppKit
import Foundation
import Observation
import SwiftData
import SwiftUI
import ParlaCore

@MainActor
@Observable
final class AppState {

    private(set) var isListening = false
    private(set) var partialText = ""
    private(set) var setupError: String?
    private(set) var downloadProgress: Double?
    /// Mensaje visible cuando el dispositivo de entrada no entrega audio.
    private(set) var silentInputWarning: String?
    private(set) var cards: [CardPresentation] = []

    private(set) var captureError: String?
    private(set) var isSubtitling = false
    @ObservationIgnored let subtitleModel = SubtitleModel()
    @ObservationIgnored private var subtitleOverlay: SubtitleOverlay?
    @ObservationIgnored private var subtitleTask: Task<Void, Never>?
    @ObservationIgnored private var subtitleEngine: SpeechTranscriberEngine?
    @ObservationIgnored private var subtitleSpeaker: Speaker?

    /// La voz elegida para cada idioma (código de dos letras); sin entrada,
    /// la automática. Se persiste, y la de español vale desde la siguiente
    /// frase de los subtítulos.
    var voiceIDs: [String: String] = Preferences.shared.voiceIDs {
        didSet {
            Preferences.shared.voiceIDs = voiceIDs
            if oldValue["es"] != voiceIDs["es"] {
                subtitleSpeaker?.setVoice(identifier: voiceIDs["es"])
            }
            listening.voiceID = voiceIDs[listening.language]
        }
    }
    /// El reproductor de la ventana «Escuchar».
    let listening = ListeningPlayer()
    /// Cerrada mientras suena la ventana «Escuchar»: por altavoces, el modo Voz
    /// oiría la voz en inglés y la convertiría en frases sin sentido.
    let microphoneGate = MicrophoneGate()
    /// «Probar» en Ajustes: aparte, para no cortar los subtítulos.
    @ObservationIgnored private var previewSpeaker: Speaker?
    /// Sube cuando el sistema avisa de que cambiaron las voces (una descargada
    /// con «Descargar más voces…»): los selectores las vuelven a leer.
    private(set) var voicesVersion = 0
    @ObservationIgnored private var voicesObserver: (any NSObjectProtocol)?

    /// Se persiste al cambiarlo. Apagarla calla lo que esté sonando.
    var readsSubtitlesAloud: Bool = Preferences.shared.readsSubtitlesAloud {
        didSet {
            Preferences.shared.readsSubtitlesAloud = readsSubtitlesAloud
            if !readsSubtitlesAloud { subtitleSpeaker?.stop() }
        }
    }

    /// Se persiste al cambiarlo: el modo sobrevive a cerrar la app.
    var mode: TranslationMode = Preferences.shared.translationMode {
        didSet { Preferences.shared.translationMode = mode }
    }

    /// Vale para la siguiente escucha, lote o reintento: una sesión en marcha
    /// no cambia de modelo a mitad.
    var model: ClaudeModel = Preferences.shared.model {
        didSet { Preferences.shared.model = model }
    }

    /// `nil` es el micrófono del sistema. Como el modelo, vale para la
    /// siguiente escucha.
    var inputDeviceUID: String? = Preferences.shared.inputDeviceUID {
        didSet { Preferences.shared.inputDeviceUID = inputDeviceUID }
    }

    let audioDevices = AudioDeviceMonitor()

    /// Qué falta por preparar. Lo leen la bienvenida, el menú emergente,
    /// Estudio y el panel.
    let setup = SetupMonitor(sources: LiveSetupSources())

    /// El modo que se intentó arrancar sin tener lo que necesita. El panel y el
    /// menú emergente enseñan primero sus pendientes.
    private(set) var blockedMode: ParlaMode?

    /// Los pendientes del modo bloqueado, con su arreglo.
    var panelIssues: [SetupIssue] {
        blockedMode.map { setup.status.blockers(for: $0) } ?? []
    }

    /// Los errores de esta sesión, en el orden en que se enseñan.
    var runtimeNotices: [RuntimeNotice] {
        [setupError.map(RuntimeNotice.setup),
         captureError.map(RuntimeNotice.capture),
         silentInputWarning.map(RuntimeNotice.silentInput),
         batchError.map(RuntimeNotice.batch)]
            .compactMap { $0 }
    }

    func dismiss(_ notice: RuntimeNotice) {
        switch notice {
        case .setup: setupError = nil
        case .capture: captureError = nil
        case .silentInput: silentInputWarning = nil
        case .batch: batchError = nil
        }
    }

    /// Lo que se arregla fuera de Parla impide arrancar; pedir un permiso no,
    /// porque el propio arranque lanza el diálogo del sistema. Lo usa el menú
    /// emergente, que ya enseña los avisos y no necesita el panel.
    func isBlocked(_ mode: ParlaMode) -> Bool {
        setup.refreshNow()
        let blocked = !setup.status.startBlockers(for: mode).isEmpty
        blockedMode = blocked ? mode : nil
        return blocked
    }

    /// Desde un atajo: si falta algo, el panel lo enseña con su botón.
    private func canStart(_ mode: ParlaMode) -> Bool {
        guard !isBlocked(mode) else {
            showPanel()
            return false
        }
        return true
    }

    /// Las ventanas de Estudio y de la bienvenida. Se crea en `init` porque su
    /// contenido necesita a `self`.
    @ObservationIgnored private(set) var windows: WindowCoordinator!

    /// La libreta: escribir en español y que Claude marque los errores.
    @ObservationIgnored private(set) var libreta: Libreta!

    /// El repaso diario de «Para estudiar», que sale en el panel.
    let review: ReviewSession

    init(selectionReader: SelectionReader = .live,
         lookupKey: @escaping () -> String? = { KeychainStore.shared.apiKey },
         study: StudyStore = StudyStore(modelContainer: Persistence.container),
         makeSelectionExplainer: ((_ apiKey: String) -> any SelectionExplainer)? = nil,
         review: ReviewSession? = nil) {
        self.selectionReader = selectionReader
        self.lookupKey = lookupKey
        self.study = study
        self.review = review ?? ReviewSession(store: study)
        self.makeSelectionExplainer = makeSelectionExplainer
        windows = WindowCoordinator(
            studioContent: { [unowned self] router in
                AnyView(StudioView(state: self, router: router)
                    .modelContainer(Persistence.container))
            },
            welcomeContent: { [unowned self] in
                AnyView(WelcomeView(state: self, onFinish: { [unowned self] in
                    self.windows.closeWelcome()
                }))
            },
            listeningContent: { [unowned self] in AnyView(ListeningView(state: self)) },
            onListeningClose: { [unowned self] in self.listening.stop() })
        libreta = Libreta(openStudio: { [unowned self] section in self.windows.showStudio(section) })
        // Sin menú Edición a la vista, ⌘C/⌘V/⌘X/⌘A/⌘Z podrían no llegar a los campos.
        EditCommands.install()
        listening.onAudibleChange = { [microphoneGate] in microphoneGate.set(closed: $0) }
        voicesObserver = NotificationCenter.default.addObserver(
            forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in self?.voicesVersion += 1 }
        }
        setup.startObserving()
        Task { await setup.refresh() }
    }

    /// La primera vez, la bienvenida; las demás, nada.
    func showWelcomeIfFirstLaunch() {
        guard !Preferences.shared.hasSeenWelcome else { return }
        windows.showWelcome()
    }

    private func makeExplainer(apiKey: String) -> ClaudeExplainer {
        ClaudeExplainer(builder: model.requestBuilder, apiKey: apiKey)
    }

    // MARK: - Estado del modo lote

    /// Frases oídas y todavía sin traducir. Sobreviven a apagar la escucha:
    /// apagar no manda nada, y perderlas sería perder la sesión entera.
    private(set) var pending: [Utterance] = []
    private(set) var isSendingBatch = false
    /// Los patrones del último lote. No son de ninguna frase: son del conjunto.
    private(set) var batchSummary: [String] = []
    private(set) var batchError: String?

    /// Las últimas primero, como las tarjetas.
    var pendingPreview: [Utterance] {
        Array(pending.sorted { $0.startedAt > $1.startedAt }.prefix(4))
    }

    var visibleCards: [CardPresentation] {
        // En lote las tarjetas llegan de veinte en veinte: recortar a tres
        // escondería justo lo que acabas de pedir.
        Self.mostRecent(cards, limit: mode == .batch ? 30 : 3)
    }

    /// Las más recientes primero, ordenadas por cuándo se dijo la frase y no por
    /// cuándo llegó la respuesta: las llamadas se resuelven desordenadas.
    ///
    /// La nueva entra arriba, pegada al texto en vivo, para no tener que buscar
    /// con la vista dónde apareció.
    ///
    /// Las capturas y las consultas tienen su propio tope, más alto: las
    /// anteriores van plegadas en una línea y el panel sirve para volver a ellas.
    static func mostRecent(_ cards: [CardPresentation],
                           limit: Int = 3,
                           foldingLimit: Int = 10) -> [CardPresentation] {
        let sorted = cards.sorted { $0.date > $1.date }
        let voice = sorted.filter { !$0.folds }.prefix(limit)
        let folding = sorted.filter(\.folds).prefix(foldingLimit)
        return (voice + folding).sorted { $0.date > $1.date }
    }

    /// No opcional a propósito: un store ausente perdía tarjetas en silencio.
    /// Nada de la UI depende de él, así que queda fuera de la observación.
    @ObservationIgnored
    private let store = CardStore(modelContainer: Persistence.container)

    private var engine: SpeechTranscriberEngine?
    private var pipelineTask: Task<Void, Never>?
    private var panel: FloatingPanel?
    @ObservationIgnored private let capturer = ScreenCapturer.live
    /// Mientras la cruz está abierta, otro atajo no abre una segunda.
    private var isSelectingRegion = false

    func toggleListening() {
        isListening ? stop() : start()
    }

    private func start() {
        // Los dos modos usan el reconocimiento de voz: uno apaga al otro.
        if isSubtitling { stopSubtitles() }
        guard canStart(.voice) else { return }
        // `hasAPIKey` dijo que hay clave, pero leerla puede fallar igual (se
        // canceló el diálogo del Llavero).
        guard let apiKey = KeychainStore.shared.apiKey else {
            setupError = ExplainerError.missingAPIKey.readableMessage
            showPanel()
            return
        }
        isListening = true
        setupError = nil
        showPanel()

        let engine = SpeechTranscriberEngine(
            source: AudioCapture(preferredInputUID: inputDeviceUID, gate: microphoneGate),
            locales: [Locale(identifier: "es-419"), Locale(identifier: "es-ES")])
        self.engine = engine
        let explainer = makeExplainer(apiKey: apiKey)
        let pipelineMode: SessionPipeline.Mode = mode == .batch ? .deferred : .immediate

        pipelineTask = Task {
            let phaseWatcher = Task { [weak self] in
                while !Task.isCancelled {
                    if case .downloadingModel(let fraction) = engine.phase {
                        self?.downloadProgress = fraction
                    } else {
                        self?.downloadProgress = nil
                    }
                    if engine.phase == .ready, !engine.isReceivingAudio {
                        self?.silentInputWarning =
                            "No llega audio desde \(engine.inputDeviceName). "
                            + "Si es un auricular Bluetooth, macOS puede tenerlo en "
                            + "modo solo salida: elige otra entrada en Ajustes del "
                            + "Sistema › Sonido."
                    } else {
                        self?.silentInputWarning = nil
                    }
                    try? await Task.sleep(for: .milliseconds(300))
                }
            }
            defer { phaseWatcher.cancel() }

            do {
                try await engine.start()
            } catch {
                voiceFailedToStart(error)
                return
            }

            let pipeline = SessionPipeline(transcriber: engine,
                                           explainer: explainer,
                                           mode: pipelineMode)
            for await output in pipeline.outputs {
                switch output {
                case .partial(let text):
                    Log.pipeline.info("parcial: \(text)")
                    partialText = text
                case .pending(let utterance):
                    Log.pipeline.info("frase en cola: \(utterance.text)")
                    partialText = ""
                    pending.append(utterance)
                case .card(let utterance, let card):
                    Log.pipeline.info("tarjeta lista para: \(utterance.text)")
                    partialText = ""
                    upsert(utterance, .ready(card))
                    await store.save(utterance: utterance, card: card)
                case .failure(let utterance, let error):
                    Log.pipeline.error("fallo en «\(utterance.text)»: \(error.readableMessage)")
                    partialText = ""
                    upsert(utterance, .failed(error))
                }
            }
        }
    }

    /// La escucha no llegó a arrancar. Lo que pasó tiene que quedar en el panel,
    /// que es lo único que se ve si se arrancó con el atajo.
    ///
    /// `stop()` va primero: esconde el panel y con él olvida el modo bloqueado,
    /// así que lo que hay que enseñar se apunta después.
    func voiceFailedToStart(_ error: any Error) {
        stop()
        switch error {
        case TranscriberSetupError.microphoneDenied:
            setup.refreshNow()
            blockedMode = .voice
        case TranscriberSetupError.localeUnsupported:
            setupError = "Tu Mac no tiene un modelo de voz en español disponible."
        default:
            Log.audio.error("no se pudo encender la escucha: \(error)")
            setupError = "No se pudo encender la escucha."
        }
        showPanel()
    }

    /// Sin escucha en marcha, el panel siempre se puede cerrar: un aviso que se
    /// resuelve solo, o uno descartado desde el menú emergente, lo dejaba vacío
    /// y sin forma de cerrarlo.
    var panelCanClose: Bool { !isListening }

    private func stop() {
        isListening = false
        partialText = ""
        downloadProgress = nil
        silentInputWarning = nil
        pipelineTask?.cancel()
        pipelineTask = nil
        let engine = self.engine
        self.engine = nil
        Task { await engine?.stop() }
        // El panel se queda si hay frases en cola: ahí está el botón de
        // traducirlas, y apagar la escucha no las manda.
        if pending.isEmpty { hidePanel() }
    }

    func hidePanel() {
        panel?.orderOut(nil)
        panel = nil
        blockedMode = nil
        lookupNotice = nil
        review.fold()
    }

    private func upsert(_ utterance: Utterance, _ state: CardState) {
        if let existing = cards.first(where: { $0.id == utterance.id }) {
            existing.state = state
        } else {
            cards.append(CardPresentation(utterance: utterance, state: state))
        }
        trimCards()
    }

    /// El panel guarda las 30 últimas. Al salir del búfer, la imagen de una
    /// captura deja de existir en memoria.
    private func trimCards() {
        if cards.count > 30 { cards.removeFirst(cards.count - 30) }
    }

    // MARK: - El lote

    /// Manda de una vez todo lo que se ha oído. Es el único gesto que gasta
    /// tokens en modo lote.
    func sendBatch() {
        guard !pending.isEmpty, !isSendingBatch else { return }
        guard let apiKey = KeychainStore.shared.apiKey else {
            batchError = ExplainerError.missingAPIKey.readableMessage
            showPanel()
            return
        }

        let batch = pending.sorted { $0.startedAt < $1.startedAt }
        pending = []
        batchSummary = []
        batchError = nil
        isSendingBatch = true
        showPanel()
        for utterance in batch { upsert(utterance, .pending) }

        let explainer = makeExplainer(apiKey: apiKey)
        Task {
            defer { isSendingBatch = false }

            let outcome: BatchOutcome
            do {
                outcome = try await explainer.explainBatch(batch)
            } catch let error as ExplainerError {
                returnToQueue(batch, error: error)
                return
            } catch {
                returnToQueue(batch, error: .network(error.localizedDescription))
                return
            }

            for utterance in batch {
                guard let card = outcome.cards[utterance.id] else {
                    // Sin tarjeta: o el modelo la descartó por no ser una frase,
                    // o falló y vuelve a la cola. En ambos casos, fuera del panel.
                    cards.removeAll { $0.id == utterance.id }
                    continue
                }
                upsert(utterance, .ready(card))
                await store.save(utterance: utterance, card: card)
            }

            batchSummary = outcome.summary
            Log.pipeline.info(
                "lote de \(batch.count): \(outcome.cards.count) tarjetas, "
                + "\(outcome.failures.count) fallos")

            if let first = outcome.failures.first {
                returnToQueue(outcome.failures.map(\.utterance), error: first.error)
            }
        }
    }

    func discardPending() {
        pending = []
        batchError = nil
        // Solo se cierra si no queda nada que leer: descartar la cola no es
        // motivo para llevarse por delante las tarjetas del lote anterior.
        hidePanelIfEmpty()
    }

    /// Lo que no recibió respuesta vuelve a la cola: el botón de traducir es su
    /// reintento. Nada se pierde en silencio.
    private func returnToQueue(_ utterances: [Utterance], error: ExplainerError) {
        for utterance in utterances { cards.removeAll { $0.id == utterance.id } }
        pending.append(contentsOf: utterances)
        pending.sort { $0.startedAt < $1.startedAt }
        batchError = utterances.count == 1
            ? error.readableMessage
            : "\(utterances.count) frases se quedaron sin traducir. \(error.readableMessage)"
    }

    // MARK: - Reintento de una tarjeta suelta

    func retry(_ presentation: CardPresentation) {
        if presentation.capture != nil {
            guard let apiKey = KeychainStore.shared.apiKey else { return }
            sendCapture(presentation, apiKey: apiKey)
            return
        }
        if presentation.lookup != nil {
            guard let apiKey = lookupKey() else { return }
            sendLookup(presentation, apiKey: apiKey)
            return
        }
        guard let apiKey = KeychainStore.shared.apiKey,
              let utterance = presentation.utterance
        else { return }
        presentation.state = .pending
        let explainer = makeExplainer(apiKey: apiKey)
        Task {
            do {
                if let card = try await explainer.explain(utterance) {
                    presentation.state = .ready(card)
                    await store.save(utterance: utterance, card: card)
                }
            } catch let error as ExplainerError {
                presentation.state = .failed(error)
            } catch {
                presentation.state = .failed(.network(error.localizedDescription))
            }
        }
    }

    // MARK: - Subtítulos del sistema

    func toggleSubtitles() {
        isSubtitling ? stopSubtitles() : startSubtitles()
    }

    private func startSubtitles() {
        if isListening { stop() }
        guard canStart(.subtitles) else { return }
        isSubtitling = true
        setupError = nil
        subtitleModel.notice = nil
        subtitleModel.frame = nil
        subtitleModel.isVisible = false
        showSubtitleOverlay()

        subtitleTask = Task {
            let readiness = await LiveTranslator.readiness()
            if let notice = LiveTranslator.notice(for: readiness) {
                subtitleModel.notice = notice
                await setup.refresh()
                blockedMode = .subtitles
                showPanel()
                try? await Task.sleep(for: .seconds(6))
                stopSubtitles()
                return
            }

            let engine = SpeechTranscriberEngine(
                source: SystemAudioCapture(),
                locales: [Locale(identifier: "en-US"), Locale(identifier: "en-GB")],
                logsText: false)
            subtitleEngine = engine
            let downloadWatcher = Task { [weak self] in
                while !Task.isCancelled {
                    if case .downloadingModel(let fraction) = engine.phase {
                        self?.subtitleModel.notice =
                            "Descargando el modelo de inglés… \(Int(fraction * 100)) %"
                    } else if self?.subtitleModel.notice?.hasPrefix("Descargando") == true {
                        self?.subtitleModel.notice = nil
                    }
                    try? await Task.sleep(for: .milliseconds(300))
                }
            }
            defer { downloadWatcher.cancel() }

            do {
                try await engine.start()
            } catch TranscriberSetupError.screenRecordingDenied {
                // Igual que la captura: el diálogo del sistema, una sola vez.
                setup.screenRecordingWasDenied()
                blockedMode = .subtitles
                showPanel()
                stopSubtitles()
                return
            } catch {
                // Apagados mientras arrancaban: no es un error que enseñar.
                guard isSubtitling, !(error is CancellationError) else { return }
                Log.audio.error("no se pudieron encender los subtítulos: \(error)")
                setupError = "No se pudieron encender los subtítulos."
                showPanel()
                stopSubtitles()
                return
            }
            Log.pipeline.info("subtítulos encendidos")

            let speaker = Speaker(language: "es", voiceID: voiceIDs["es"])
            subtitleSpeaker = speaker
            let pipeline = SubtitlePipeline(transcriber: engine, translator: LiveTranslator())
            for await output in pipeline.outputs {
                guard isSubtitling else { break }
                switch output {
                case .show(let frame):
                    subtitleModel.notice = nil
                    subtitleModel.frame = frame
                    subtitleModel.isVisible = true
                case .hide:
                    subtitleModel.isVisible = false
                case .line(let line):
                    Log.pipeline.info("subtítulos: frase guardada")
                    // Solo lo traducido: el inglés de una traducción fallida no se lee.
                    if readsSubtitlesAloud, !line.spanish.isEmpty { speaker.say(line.spanish) }
                    await store.save(subtitle: line)
                }
            }
            // El stream terminó sin que nadie apagara: el audio se cortó y no volvió.
            if isSubtitling {
                setupError = "El audio del sistema se cortó y se apagaron los subtítulos."
                showPanel()
                stopSubtitles()
            }
        }
    }

    func stopSubtitles() {
        guard isSubtitling else { return }
        isSubtitling = false
        subtitleTask?.cancel()
        subtitleTask = nil
        let engine = subtitleEngine
        subtitleEngine = nil
        Task { await engine?.stop() }
        subtitleSpeaker?.stop()
        subtitleSpeaker = nil
        subtitleOverlay?.orderOut(nil)
        subtitleOverlay = nil
        subtitleModel.frame = nil
        subtitleModel.isVisible = false
        Log.pipeline.info("subtítulos apagados")
    }

    /// En la pantalla donde está el ratón al encenderlos.
    private func showSubtitleOverlay() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
                ?? NSScreen.main
        else { return }
        let overlay = SubtitleOverlay(model: subtitleModel, screen: screen)
        overlay.orderFrontRegardless()
        subtitleOverlay = overlay
    }

    // MARK: - Consultar lo seleccionado

    @ObservationIgnored private let selectionReader: SelectionReader
    @ObservationIgnored private let lookupKey: () -> String?
    /// «Para estudiar»: lo que se guarda de las consultas.
    @ObservationIgnored let study: StudyStore
    /// `nil`: Claude, con el modelo elegido en Ajustes.
    @ObservationIgnored private let makeSelectionExplainer: ((String) -> any SelectionExplainer)?
    /// Una lectura a la vez: dos ⌘C cruzados dejarían el portapapeles cambiado.
    private var isReadingSelection = false
    @ObservationIgnored private var lookupSpeaker: Speaker?
    /// Por qué la última consulta no llegó a ser una tarjeta.
    private(set) var lookupNotice: LookupNotice?

    /// ⌃⌥E: explica lo seleccionado en la app de delante. La clave se comprueba
    /// antes de leer nada, como en la captura.
    func lookUpSelection() {
        guard !isReadingSelection else { return }
        guard lookupKey() != nil else {
            setupError = ExplainerError.missingAPIKey.readableMessage
            showPanel()
            return
        }
        isReadingSelection = true
        Task {
            defer { isReadingSelection = false }
            switch await selectionReader.read() {
            case .noPermission: notify(.noPermission)
            case .nothing: notify(.nothingSelected)
            case .text(let selected):
                // Sin el texto: el log del sistema acaba en los sysdiagnose.
                Log.pipeline.info("""
                    selección: \(selected.path.rawValue), \(selected.text.count) letras, \
                    contexto: \(selected.context == nil ? "no" : selected.contextFromScreen ? "pantalla" : "app")
                    """)
                lookUp(selected.text, context: selected.context, appName: selected.appName)
            }
        }
    }

    /// Consulta un texto que ya se tiene: lo leído de otra app o una palabra
    /// pulsada en una tarjeta. No va al historial: solo se queda lo guardado.
    func lookUp(_ text: String, context: String?, appName: String?) {
        guard let apiKey = lookupKey() else {
            setupError = ExplainerError.missingAPIKey.readableMessage
            showPanel()
            return
        }
        switch LookupGate.check(text) {
        case .empty: notify(.nothingSelected)
        case .tooLong: notify(.tooLong)
        case .spanish: notify(.spanish)
        case .ok(let selection):
            lookupNotice = nil
            clearSolvedErrors()
            Task {
                let presentation = await makeLookup(selection, context: context, appName: appName)
                present(presentation)
                sendLookup(presentation, apiKey: apiKey)
            }
        }
    }

    /// Un doble clic en un texto de Parla: la consulta sale debajo de él, no en
    /// la lista del panel, y lo que no se manda también se dice ahí. `nil` si ya
    /// no hace falta porque se pulsó otra cosa.
    func lookUpInline(_ text: String, context: String?) async -> InlineLookup.Content? {
        guard let apiKey = lookupKey() else {
            return .notice(ExplainerError.missingAPIKey.readableMessage)
        }
        switch LookupGate.check(text) {
        case .empty: return nil
        case .tooLong: return .notice("Es mucho texto para una consulta. Haz doble clic en una palabra.")
        case .spanish: return .notice(LookupNotice.spanish.message)
        case .ok(let selection):
            let presentation = await makeLookup(selection, context: context, appName: "Parla")
            guard !Task.isCancelled else { return nil }
            clearSolvedErrors()
            sendLookup(presentation, apiKey: apiKey)
            return .card(presentation)
        }
    }

    private func makeLookup(_ selection: String, context: String?, appName: String?) async -> CardPresentation {
        // Van con la petición para que Claude diga si ya está guardada.
        let saved = await study.candidates(for: selection)
        return CardPresentation(lookup: LookupQuery(
            selection: selection, context: context, appName: appName, savedSenses: saved))
    }

    /// Resuelto: hay clave, y un guardado que falló ya se puede repetir.
    private func clearSolvedErrors() {
        if [ExplainerError.missingAPIKey.readableMessage, Self.saveFailed].contains(setupError) {
            setupError = nil
        }
    }

    /// Qué ofrece «Guardar» en una consulta: la glosa principal (`nil`) o una
    /// de sus acepciones.
    func saveState(for presentation: CardPresentation, meaningIndex: Int?) -> LookupSaveState {
        if presentation.savedMeanings.contains(meaningIndex) { return .saved }
        guard meaningIndex == nil, case .readyLookup(let card) = presentation.state,
              let query = presentation.lookup, Self.savedSense(of: card, in: query) != nil
        else { return .notSaved }
        // Sin una oración nueva no hay ejemplo que añadir.
        return query.context == nil || card.kind == .sentence ? .saved : .alreadySaved
    }

    static let saveFailed = "No se pudo guardar en Para estudiar. Inténtalo otra vez."

    func save(_ presentation: CardPresentation, meaningIndex: Int?) {
        guard case .readyLookup(let card) = presentation.state, let query = presentation.lookup,
              saveState(for: presentation, meaningIndex: meaningIndex) != .saved else { return }
        let existing = meaningIndex == nil ? Self.savedSense(of: card, in: query) : nil
        if setupError == Self.saveFailed { setupError = nil }
        // Antes de escribir: dos pulsaciones seguidas no guardan dos veces.
        presentation.savedMeanings.insert(meaningIndex)
        Task {
            do {
                if let existing, try await study.addExample(to: existing.id, from: card, query: query) { return }
                _ = try await study.save(card, query: query, meaningIndex: meaningIndex)
            } catch {
                Log.pipeline.error("no se pudo guardar la consulta: \(error.localizedDescription)")
                presentation.savedMeanings.remove(meaningIndex)
                setupError = Self.saveFailed
            }
        }
    }

    /// La guardada que Claude reconoció. Con una oración pueden viajar como
    /// parecidas las palabras que contiene: solo cuenta si es ella misma.
    private static func savedSense(of card: LookupCard, in query: LookupQuery) -> SavedSense? {
        guard let sense = card.matchedSense(in: query) else { return nil }
        guard card.kind == .sentence else { return sense }
        return StudyText.normal(sense.lemma) == StudyText.normal(card.unit) ? sense : nil
    }

    /// Una palabra o un trozo pulsado en la tarjeta de una oración, que pasa a
    /// ser su contexto.
    func lookUp(_ text: String, inside presentation: CardPresentation) {
        lookUp(text, context: presentation.lookup?.selection, appName: presentation.lookup?.appName)
    }

    /// 🔊 de una consulta: la lee con la voz de inglés elegida, sin abrir
    /// «Escuchar». El modo Voz no la oye.
    func say(_ text: String) {
        lookupSpeaker?.stop()
        let speaker = Speaker(language: "en", voiceID: voiceIDs["en"])
        lookupSpeaker = speaker
        microphoneGate.set(closed: true, by: .lookup)
        speaker.onSilence = { [microphoneGate] in microphoneGate.set(closed: false, by: .lookup) }
        speaker.say(text)
        // Si el sintetizador nunca avisa del final, el micrófono no se queda
        // cerrado para siempre.
        Task { [weak self, weak speaker] in
            try? await Task.sleep(for: .seconds(5 + Double(text.count) * 0.15))
            guard let self, let speaker, self.lookupSpeaker === speaker else { return }
            speaker.stop()
        }
    }

    private func notify(_ notice: LookupNotice) {
        lookupNotice = notice
        showPanel()
    }

    /// ✕ del aviso. Sin nada más que leer, el panel se cierra.
    func dismissLookupNotice() {
        lookupNotice = nil
        hidePanelIfEmpty()
    }

    private func sendLookup(_ presentation: CardPresentation, apiKey: String) {
        guard let query = presentation.lookup else { return }
        presentation.state = .pending
        let explainer = makeSelectionExplainer?(apiKey) ?? makeExplainer(apiKey: apiKey)
        Task {
            do {
                let card = try await explainer.explainSelection(query)
                Log.pipeline.info("consulta: \(card.kind.rawValue)")
                presentation.state = .readyLookup(card)
            } catch let error as ExplainerError {
                Log.pipeline.error("consulta fallida: \(error.readableMessage)")
                presentation.state = .failed(error)
            } catch {
                presentation.state = .failed(.network(error.localizedDescription))
            }
        }
    }

    func openAccessibilitySettings() {
        guard let url = URL(string:
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: - Captura de pantalla

    /// La clave se comprueba antes de abrir la cruz: seleccionar una región
    /// para luego enterarse de que falta la clave es trabajo tirado.
    func captureScreen() {
        guard !isSelectingRegion else { return }
        guard canStart(.capture) else { return }
        guard let apiKey = KeychainStore.shared.apiKey else {
            setupError = ExplainerError.missingAPIKey.readableMessage
            showPanel()
            return
        }
        isSelectingRegion = true
        captureError = nil

        Task {
            defer { isSelectingRegion = false }

            let png: Data?
            do {
                png = try await grabRegion()
            } catch ScreenCapturer.Failure.noPermission {
                setup.screenRecordingWasDenied()
                blockedMode = .capture
                showPanel()
                return
            } catch {
                Log.pipeline.error("no se pudo capturar la pantalla: \(error)")
                captureError = "No se pudo capturar la pantalla."
                showPanel()
                return
            }
            // Esc: ni tarjeta, ni coste, ni mensaje.
            guard let png else { return }

            let prepared: ImageDownscaler.Prepared
            do {
                prepared = try ImageDownscaler.prepare(png)
            } catch ImageDownscaler.Failure.tooLarge {
                captureError = "La región es demasiado grande. Selecciona menos."
                showPanel()
                return
            } catch {
                captureError = "No se pudo leer la captura."
                showPanel()
                return
            }

            let presentation = CardPresentation(capture: Capture(
                imageData: prepared.data, mediaType: prepared.mediaType, capturedAt: Date()))
            present(presentation)
            sendCapture(presentation, apiKey: apiKey)
        }
    }

    /// `PARLA_CAPTURE_FILE` salta la selección y usa ese archivo: así se prueba
    /// el flujo entero desde la terminal, sin ratón y sin permiso de pantalla.
    /// La ruta tiene que estar dentro del contenedor del sandbox.
    private func grabRegion() async throws -> Data? {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["PARLA_CAPTURE_FILE"] {
            return try Data(contentsOf: URL(fileURLWithPath: path))
        }
        #endif
        return try await capturer.captureRegion()
    }

    /// Pone una captura o una consulta nueva en el panel: llega abierta y
    /// pliega las demás.
    func present(_ presentation: CardPresentation) {
        for card in cards where card.folds { card.isExpanded = false }
        review.fold()
        presentation.isExpanded = true
        cards.append(presentation)
        trimCards()
        showPanel()
    }

    /// ✕ de una tarjeta: sale del panel, no del historial. Sin nada que leer,
    /// el panel se cierra, como al descartar la cola.
    func dismissCard(_ presentation: CardPresentation) {
        cards.removeAll { $0.id == presentation.id }
        hidePanelIfEmpty()
    }

    private func hidePanelIfEmpty() {
        if !isListening, cards.isEmpty, pending.isEmpty, !review.isOpen { hidePanel() }
    }

    // MARK: - Repaso

    /// Desde el menú: el panel con la primera pregunta a la vista.
    func startReview() {
        review.open()
        showPanel()
    }

    /// ✕ del repaso. Si no había nada más que leer, el panel se cierra.
    func dismissReview() {
        review.dismissForToday()
        guard lookupNotice == nil, runtimeNotices.isEmpty, panelIssues.isEmpty, batchSummary.isEmpty else { return }
        hidePanelIfEmpty()
    }

    /// «¿No era eso?»: la misma imagen, con el caso que el usuario eligió.
    func reclassify(_ presentation: CardPresentation, as kind: CaptureKind) {
        guard let apiKey = KeychainStore.shared.apiKey else { return }
        presentation.forcedKind = kind
        sendCapture(presentation, apiKey: apiKey)
    }

    /// `nil` vuelve a la automática.
    func setVoiceID(_ id: String?, for language: String) {
        voiceIDs[language] = id
    }

    /// Las voces de `language` que se pueden usar, para los selectores.
    func voiceOptions(for language: String) -> [Speaker.VoiceOption] {
        _ = voicesVersion
        return VoiceCatalog.voices(for: language, among: VoiceCatalog.current())
    }

    /// «Probar»: una frase corta con la voz elegida para `language`.
    func previewVoice(language: String) {
        previewSpeaker?.stop()
        let speaker = Speaker(language: language, voiceID: voiceIDs[language])
        previewSpeaker = speaker
        speaker.say(language == "es"
                    ? "Hola, así sueno cuando leo tus subtítulos."
                    : "Hi! This is how I sound when I read your captures.")
    }

    /// Abre la ventana «Escuchar» con `text` y empieza a leerlo desde el
    /// principio. El idioma lo decide quien la abre.
    func listen(to text: String, language: String) {
        guard !text.allSatisfy(\.isWhitespace) else { return }
        listening.load(text: text, language: language, voiceID: voiceIDs[language])
        windows.showListening()
        listening.play(from: 0)
    }

    /// 🔊 de una captura: abre «Escuchar» con su inglés, con una voz del Mac,
    /// sin red. No corta lo que estén leyendo los subtítulos.
    func hear(_ card: CaptureCard) {
        let text = card.spokenText
        listen(to: text, language: ListeningLanguage.language(
            origin: "screen", kind: card.kind.rawValue, text: text,
            hasVoices: VoiceCatalog.hasVoices))
    }

    /// «Escuchar» en el historial: vale para cualquier fila, porque la voz y
    /// los subtítulos también tienen un lado en inglés.
    func hear(_ card: StoredCard) {
        let text = card.plainEnglishText
        listen(to: text, language: ListeningLanguage.language(
            origin: card.origin, kind: card.kind, text: text,
            hasVoices: VoiceCatalog.hasVoices))
    }

    private func sendCapture(_ presentation: CardPresentation, apiKey: String) {
        guard let capture = presentation.capture else { return }
        presentation.state = .pending
        let explainer = makeExplainer(apiKey: apiKey)
        let forced = presentation.forcedKind
        Task {
            do {
                let card = try await explainer.explainCapture(capture, forcing: forced)
                // Solo el caso: el texto de la pantalla no va al log del sistema,
                // que se guarda fuera del contenedor y acaba en los sysdiagnose.
                Log.pipeline.info("captura: \(card.kind.rawValue)")
                presentation.state = .readyCapture(card)
                await store.save(capture: capture, card: card)
            } catch let error as ExplainerError {
                Log.pipeline.error("captura fallida: \(error.readableMessage)")
                presentation.state = .failed(error)
            } catch {
                presentation.state = .failed(.network(error.localizedDescription))
            }
        }
    }

    // MARK: - Lectura en vivo

    /// La lectura en vivo tiene su propio panel y sus propias vistas.
    let live = LiveReadingController()

    var liveSession: LiveSession? { live.session }

    /// ⌃⌥L: enciende (con lo recordado, o con el flujo) o termina.
    func toggleLiveReading() {
        if live.session != nil {
            live.stop()
            return
        }
        beginLiveReading(fresh: false)
    }

    /// «Elegir otro recuadro…»: termina la sesión, si la hay, y pregunta todo
    /// otra vez en vez de arrancar con lo recordado.
    func chooseLiveRegion() {
        live.stop()
        beginLiveReading(fresh: true)
    }

    private func beginLiveReading(fresh: Bool) {
        guard canStart(.live) else { return }
        guard CGPreflightScreenCaptureAccess() else {
            setup.screenRecordingWasDenied()
            blockedMode = .live
            showPanel()
            return
        }
        guard let apiKey = KeychainStore.shared.apiKey else {
            setupError = ExplainerError.missingAPIKey.readableMessage
            showPanel()
            return
        }
        Task { await live.begin(apiKey: apiKey, fresh: fresh) }
    }

    /// ⌃⌥R: lee el recuadro ya, también en «Cuando yo diga».
    func readLiveNow() {
        guard let session = live.session else { return }
        Task { await session.readNow() }
    }

    var isPanelOpen: Bool { panel != nil }

    private func showPanel() {
        // Cada vez, no solo al abrirlo: el panel puede quedarse abierto de un
        // día para otro.
        Task { await review.refresh() }
        guard panel == nil else { return }
        let panel = FloatingPanel { PanelView(state: self) }
        panel.orderFrontRegardless()
        self.panel = panel
    }
}
