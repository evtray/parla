import AVFoundation
import Observation
import ParlaCore
import Synchronization

/// El reproductor de la ventana de escucha: lee desde una oración hasta el
/// final, una selección o una oración en bucle, con la palabra que suena.
///
/// Aparte de `Speaker`, que sigue leyendo los subtítulos con su cola. Igual que
/// él, genera el audio dentro de Parla (`write` y un `AVAudioEngine` propio):
/// ScreenCaptureKit excluye el audio de Parla, así que los subtítulos no lo oyen.
@MainActor
@Observable
final class ListeningPlayer {

    enum Status: Equatable { case idle, playing, paused, finished }

    private(set) var script = ListeningScript(text: "")
    private(set) var language = "en"
    private(set) var status: Status = .idle
    private(set) var currentWord: NSRange?
    /// Vueltas empezadas de la unidad actual (1 en la primera). Para 🔁 y los tests.
    private(set) var passes = 0

    /// La selección de la vista; `nil` es sin selección. La vista la escribe y la refleja.
    var selection: NSRange?

    /// 🔁: repite la selección, o la oración que suena.
    var isRepeating = false {
        didSet {
            guard !isStopping, isRepeating != oldValue else { return }
            // Sonando hasta el final: bucle de la oración actual desde su principio.
            // Con una selección, la pasada que suena ya cuenta. Apagarlo deja
            // acabar la pasada: lo decide `passFinished`.
            if isRepeating, status == .playing, case .toEnd = unit { loopCurrentSentence() }
        }
    }

    /// Se persiste.
    var speed: ListeningSpeed {
        didSet {
            preferences.listeningSpeed = speed
            if speed != oldValue { renderingChanged() }
        }
    }

    /// La voz elegida; `nil` o una que ya no está es la automática.
    var voiceID: String? {
        didSet { if voiceID != oldValue { renderingChanged() } }
    }

    /// 0 en los tests y con `PARLA_LISTEN_MUTED`.
    var outputVolume: Float = 1 {
        didSet { engine.mainMixerNode.outputVolume = outputVolume }
    }

    /// Si el motor de audio está en marcha. Parado en pausa y al terminar:
    /// uno en marcha no deja que el Mac entre en reposo.
    var isEngineRunning: Bool { engine.isRunning }

    /// `true` al empezar a sonar, `false` al dejar de sonar. Solo cuando cambia.
    @ObservationIgnored var onAudibleChange: (@MainActor (Bool) -> Void)?

    /// Lo que se sintetiza de una vez.
    private enum Unit: Equatable {
        /// De una posición al final del texto, en una sola utterance para que
        /// la prosodia fluya entre oraciones.
        case toEnd(from: Int)
        case selection(NSRange)
        case sentenceLoop(Int)
    }

    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let player = AVAudioPlayerNode()
    @ObservationIgnored private var connectedFormat: AVAudioFormat?
    /// Avisa cuando acaba la síntesis entera, no solo un trozo.
    @ObservationIgnored private var synthesisDelegate: SynthesisDelegate?
    /// Lo que se está sintetizando: su fin llega por el delegado.
    @ObservationIgnored private var currentUtterance: AVSpeechUtterance?
    /// Los trozos de la síntesis actual, compartidos con los callbacks.
    @ObservationIgnored private var currentChunks: ChunkCounter?
    /// Los buffers vacíos (fin de trozo) que ya pasaron por `receive`.
    @ObservationIgnored private var chunksReceived = 0
    /// Cuántos trozos tuvo la síntesis, cuando el delegado dice que terminó.
    @ObservationIgnored private var chunksExpected: Int?

    @ObservationIgnored private var unit: Unit?
    @ObservationIgnored private var timeline = ListeningTimeline(start: 0)
    /// Cambia al saltar, parar o volver a sintetizar: descarta lo que llegue de antes.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var pendingBuffers = 0
    @ObservationIgnored private var synthesisDone = false
    /// Los buffers de una unidad que se puede repetir: cada vuelta los vuelve
    /// a programar sin sintetizar otra vez.
    @ObservationIgnored private var cachedBuffers: [AVAudioPCMBuffer] = []
    @ObservationIgnored private var bytesPerFrame = 4
    @ObservationIgnored private var sampleRate: Double = 22_050
    /// Dónde va el audio de la pasada, en bytes, como las marcas.
    @ObservationIgnored private var heardBytes = 0
    /// La última palabra que sonó, aunque ya no esté resaltada: de ahí parten ⏮ y ⏭.
    @ObservationIgnored private var lastHeardLocation: Int?
    @ObservationIgnored private var positionTask: Task<Void, Never>?
    @ObservationIgnored private var gapTask: Task<Void, Never>?
    /// En pausa durante el medio segundo entre dos vueltas.
    @ObservationIgnored private var pausedInGap = false
    /// La velocidad o la voz cambiaron en pausa: al reanudar se sintetiza de nuevo.
    @ObservationIgnored private var needsResynthesis = false
    @ObservationIgnored private var isStopping = false

    init(preferences: Preferences = .shared) {
        self.preferences = preferences
        speed = preferences.listeningSpeed
        engine.attach(player)
        let delegate = SynthesisDelegate { [weak self] utterance in
            Task { @MainActor in self?.synthesisFinished(utterance) }
        }
        synthesisDelegate = delegate
        synthesizer.delegate = delegate
    }

    /// Otro texto: calla el anterior en el acto. 🔁 sigue como estaba: solo se
    /// apaga al cerrar la ventana.
    func load(text: String, language: String, voiceID: String?) {
        halt()
        setStatus(.idle)
        unit = nil
        currentWord = nil
        lastHeardLocation = nil
        passes = 0
        selection = nil
        script = ListeningScript(text: text)
        self.language = language
        self.voiceID = voiceID
    }

    /// Clic: desde el principio de la oración, o esa oración en bucle con 🔁.
    func play(from location: Int) {
        selection = nil
        guard let index = script.sentenceIndex(containing: location) else { return }
        if isRepeating {
            start(.sentenceLoop(index))
        } else {
            start(.toEnd(from: script.sentences[index].location))
        }
    }

    /// Suena solo `range`; en bucle con 🔁.
    func playSelection(_ range: NSRange) {
        let clamped = NSIntersectionRange(range, NSRange(location: 0, length: script.length))
        // Un espacio o un signo suelto (doble clic entre dos palabras) no suena:
        // con 🔁 daría vueltas en silencio con el micrófono cerrado.
        guard (script.text as NSString).substring(with: clamped)
            .rangeOfCharacter(from: .alphanumerics) != nil
        else { return }
        selection = clamped
        start(.selection(clamped))
    }

    func togglePlayPause() {
        switch status {
        case .playing:
            if gapTask != nil {
                gapTask?.cancel()
                gapTask = nil
                pausedInGap = true
            }
            player.pause()
            // Un motor en marcha, aunque calle, no deja que el Mac entre en reposo.
            engine.pause()
            stopTrackingPosition()
            setStatus(.paused)
        case .paused:
            resume()
        case .idle, .finished:
            if let selection { playSelection(selection) } else { play(from: 0) }
        }
    }

    /// ⏮: repite la oración si lleva un rato, si no va a la anterior.
    func previous() {
        if let selection {
            jump(to: script.previousStart(selection: selection))
            return
        }
        let index = currentSentence ?? 0
        jump(to: script.previousStart(currentSentence: index, elapsed: elapsed(inSentence: index)))
    }

    /// ⏭: la oración siguiente. En la última no hace nada.
    func next() {
        let target = selection.map { script.nextStart(selection: $0) }
            ?? script.nextStart(currentSentence: currentSentence ?? 0)
        guard let target else { return }
        jump(to: target)
    }

    /// Cerrar la ventana: calla en el acto y apaga 🔁.
    func stop() {
        halt()
        if engine.isRunning { engine.stop() }
        unit = nil
        currentWord = nil
        isStopping = true
        isRepeating = false
        isStopping = false
        setStatus(.idle)
        Log.audio.info("escucha: parada")
    }

    // MARK: - Unidades

    private func jump(to location: Int) {
        selection = nil
        guard let index = script.sentenceIndex(containing: location) else { return }
        if isRepeating {
            start(.sentenceLoop(index))
        } else {
            start(.toEnd(from: script.sentences[index].location))
        }
    }

    private func loopCurrentSentence() {
        guard let index = currentSentence else { return }
        start(.sentenceLoop(index))
    }

    /// La oración que suena, o la última que sonó.
    private var currentSentence: Int? {
        if case .sentenceLoop(let index) = unit { return index }
        let location = currentWord?.location ?? lastHeardLocation ?? unit.map { range(of: $0).location }
        return location.flatMap { script.sentenceIndex(containing: $0) }
    }

    private func range(of unit: Unit) -> NSRange {
        switch unit {
        case .toEnd(let from):
            NSRange(location: from, length: max(0, script.length - from))
        case .selection(let range):
            range
        case .sentenceLoop(let index):
            script.sentences[index]
        }
    }

    /// Si la unidad vuelve a empezar al acabar una pasada.
    private func loops(_ unit: Unit) -> Bool {
        switch unit {
        case .toEnd: false
        case .selection, .sentenceLoop: isRepeating
        }
    }

    /// Segundos desde la primera palabra de la oración. Recién empezada (aún no
    /// suena su primera palabra) es 0, para que ⏮⏮ seguidos vayan a la
    /// anterior; sin nada sonando, `nil`.
    private func elapsed(inSentence index: Int) -> TimeInterval? {
        guard status == .playing || status == .paused else { return nil }
        guard let first = timeline.byteOffset(ofFirstWordFrom: script.sentences[index].location),
              first <= heardBytes
        else { return 0 }
        return Double(heardBytes - first) / (Double(bytesPerFrame) * sampleRate)
    }

    // MARK: - Síntesis y reproducción

    private func start(_ unit: Unit) {
        halt()
        self.unit = unit
        passes = 1
        currentWord = nil
        // ⏮ y ⏭ seguidos parten de la unidad nueva, no de la última palabra que sonó.
        lastHeardLocation = nil
        let range = range(of: unit)
        timeline = ListeningTimeline(start: range.location)
        let utterance = AVSpeechUtterance(string: (script.text as NSString).substring(with: range))
        utterance.voice = resolvedVoice()
        utterance.rate = speed.utteranceRate
        Log.audio.info("escucha: empieza en \(range.location), \(range.length) caracteres, "
            + "\(self.speed.label), voz \(utterance.voice?.identifier ?? "ninguna")")
        setStatus(.playing)
        trackPosition()

        let current = generation
        let chunks = ChunkCounter()
        currentChunks = chunks
        currentUtterance = utterance
        // @Sendable explícitos: el sintetizador llama desde su propio hilo, y un
        // cierre que heredara @MainActor abortaría al comprobar el executor. Los
        // dos callbacks corren en serie en ese hilo: el contador de trozos pasa
        // cada marca a bytes desde el principio antes de saltar al principal.
        synthesizer.write(utterance, toBufferCallback: { @Sendable [weak self] buffer in
            guard let pcm = buffer as? AVAudioPCMBuffer else { return }
            let bytes = Int(pcm.frameLength) * Int(pcm.format.streamDescription.pointee.mBytesPerFrame)
            chunks.state.withLock { $0.receive(bytes: bytes) }
            let chunk = AudioChunk(buffer: pcm)
            Task { @MainActor in self?.receive(chunk, generation: current) }
        }, toMarkerCallback: { @Sendable [weak self] markers in
            let words = chunks.state.withLock { chunks in
                markers.filter { $0.mark == .word }
                    .map { ($0.textRange, chunks.absolute($0.byteSampleOffset)) }
            }
            guard !words.isEmpty else { return }
            Task { @MainActor in self?.receive(words, generation: current) }
        })
    }

    private func resolvedVoice() -> AVSpeechSynthesisVoice? {
        VoiceCatalog.resolve(savedID: voiceID, language: language, among: VoiceCatalog.current())
            .flatMap { AVSpeechSynthesisVoice(identifier: $0.identifier) }
    }

    /// El delegado avisa del final de la síntesis entera. Para entonces ya
    /// salieron todos los buffers vacíos de sus trozos: cuántos fueron dice
    /// cuándo ha pasado el último por `receive`.
    private func synthesisFinished(_ utterance: ObjectIdentifier) {
        guard let currentUtterance, ObjectIdentifier(currentUtterance) == utterance,
              let currentChunks
        else { return }
        chunksExpected = currentChunks.state.withLock { $0.finishedChunks }
        markSynthesisDoneIfComplete()
    }

    private func markSynthesisDoneIfComplete() {
        guard let chunksExpected, chunksReceived >= chunksExpected else { return }
        synthesisDone = true
        finishPassIfDone()
    }

    private func receive(_ words: [(NSRange, Int)], generation: Int) {
        guard generation == self.generation else { return }
        for (range, offset) in words { timeline.addWord(range: range, byteOffset: offset) }
    }

    private func receive(_ chunk: AudioChunk, generation: Int) {
        guard generation == self.generation, let unit else { return }
        let buffer = chunk.buffer
        // Un buffer vacío cierra un trozo; el final de todo lo dice el delegado.
        guard buffer.frameLength > 0 else {
            chunksReceived += 1
            markSynthesisDoneIfComplete()
            return
        }
        // Una selección o una oración se pueden repetir (🔁 puede encenderse a
        // mitad de la pasada); hasta el final, no.
        if case .toEnd = unit {} else { cachedBuffers.append(buffer) }
        guard prepareEngine(for: buffer.format) else { return }
        schedule(buffer, generation: generation)
        if status == .playing { startPlayer() }
    }

    /// `play()` con el motor en marcha: en pausa y al terminar se detiene, y un
    /// cambio de salida (unos AirPods que abren el micro) también lo para.
    private func startPlayer() {
        guard let connectedFormat, prepareEngine(for: connectedFormat) else { return }
        if !player.isPlaying { player.play() }
    }

    private func prepareEngine(for format: AVAudioFormat) -> Bool {
        if connectedFormat != format {
            engine.connect(player, to: engine.mainMixerNode, format: format)
            connectedFormat = format
            bytesPerFrame = Int(format.streamDescription.pointee.mBytesPerFrame)
            sampleRate = format.sampleRate
        }
        engine.mainMixerNode.outputVolume = outputVolume
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                Log.audio.error("escucha: no se pudo reproducir: \(error.localizedDescription)")
                return false
            }
        }
        return true
    }

    private func schedule(_ buffer: AVAudioPCMBuffer, generation: Int) {
        pendingBuffers += 1
        // Al oírse y no al consumirse: si no, el final de cada vuelta se cortaría.
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { @Sendable [weak self] _ in
            Task { @MainActor in self?.played(generation: generation) }
        }
    }

    private func played(generation: Int) {
        guard generation == self.generation else { return }
        pendingBuffers -= 1
        finishPassIfDone()
    }

    private func finishPassIfDone() {
        guard synthesisDone, pendingBuffers == 0 else { return }
        passFinished()
    }

    /// Fin de una pasada: otra vuelta tras medio segundo, seguir, o acabar.
    private func passFinished() {
        guard let unit else { return }
        player.stop()
        currentWord = nil
        if loops(unit) {
            let current = generation
            gapTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled, let self, current == self.generation else { return }
                self.gapTask = nil
                self.afterGap()
            }
            return
        }
        // Una oración a la que se le quitó 🔁 sigue hasta el final desde la siguiente.
        if case .sentenceLoop(let index) = unit, let next = script.nextStart(currentSentence: index) {
            start(.toEnd(from: next))
            return
        }
        finish()
    }

    /// Tras la pausa entre vueltas: otra vuelta, o, si se apagó 🔁, lo que toque.
    private func afterGap() {
        guard let unit else { return }
        guard loops(unit) else {
            passFinished()
            return
        }
        passes += 1
        player.stop()
        pendingBuffers = 0
        heardBytes = 0
        let current = generation
        for buffer in cachedBuffers { schedule(buffer, generation: current) }
        if pendingBuffers == 0 {
            finishPassIfDone()
            return
        }
        startPlayer()
    }

    private func finish() {
        halt()
        engine.pause()
        currentWord = nil
        setStatus(.finished)
        Log.audio.info("escucha: terminó")
    }

    private func resume() {
        if needsResynthesis {
            needsResynthesis = false
            pausedInGap = false
            restartForRenderingChange()
            return
        }
        setStatus(.playing)
        trackPosition()
        if pausedInGap {
            pausedInGap = false
            afterGap()
            return
        }
        // 🔁 encendido en pausa: al reanudar, bucle de la oración actual.
        if isRepeating, case .toEnd = unit {
            loopCurrentSentence()
            return
        }
        startPlayer()
    }

    /// Velocidad o voz nuevas: sonando, se sintetiza de nuevo; en pausa, al reanudar.
    private func renderingChanged() {
        switch status {
        case .playing: restartForRenderingChange()
        case .paused: needsResynthesis = true
        case .idle, .finished: break
        }
    }

    /// Hasta el final desde la palabra donde iba, o el bucle desde su principio.
    private func restartForRenderingChange() {
        guard let unit else { return }
        if case .toEnd(let from) = unit {
            start(.toEnd(from: currentWord?.location ?? lastHeardLocation ?? from))
        } else {
            start(unit)
        }
    }

    /// Calla y olvida lo pendiente, sin tocar el estado que ve la vista.
    private func halt() {
        generation += 1
        gapTask?.cancel()
        gapTask = nil
        stopTrackingPosition()
        synthesizer.stopSpeaking(at: .immediate)
        player.stop()
        pendingBuffers = 0
        synthesisDone = false
        currentUtterance = nil
        currentChunks = nil
        chunksReceived = 0
        chunksExpected = nil
        cachedBuffers = []
        heardBytes = 0
        pausedInGap = false
        needsResynthesis = false
    }

    private func setStatus(_ new: Status) {
        let wasAudible = status == .playing
        status = new
        let isAudible = new == .playing
        if wasAudible != isAudible { onAudibleChange?(isAudible) }
    }

    // MARK: - Posición

    /// Cada 50 ms, qué palabra suena según la posición del reproductor.
    private func trackPosition() {
        positionTask?.cancel()
        positionTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                self?.updatePosition()
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private func stopTrackingPosition() {
        positionTask?.cancel()
        positionTask = nil
    }

    private func updatePosition() {
        guard status == .playing, gapTask == nil, player.isPlaying,
              let nodeTime = player.lastRenderTime,
              let playerTime = player.playerTime(forNodeTime: nodeTime),
              playerTime.sampleTime >= 0
        else { return }
        heardBytes = Self.heardFrame(sampleTime: playerTime.sampleTime,
                                     latency: player.outputPresentationLatency,
                                     sampleRate: sampleRate) * bytesPerFrame
        let word = timeline.word(atByteOffset: heardBytes)
        if word != currentWord { currentWord = word }
        if let word { lastHeardLocation = word.location }
    }

    /// El frame que se oye: el que se genera menos lo que tarda en llegar al
    /// altavoz (por Bluetooth, ~0,2 s). Sin esto el resaltado va por delante.
    nonisolated static func heardFrame(sampleTime: AVAudioFramePosition, latency: TimeInterval,
                                       sampleRate: Double) -> Int {
        max(0, Int(sampleTime) - Int((latency * sampleRate).rounded()))
    }
}

/// Los trozos de una síntesis, compartidos entre los dos callbacks de `write`,
/// que corren en el hilo del sintetizador.
private final class ChunkCounter: Sendable {
    let state = Mutex(SynthesisChunks())
}

/// El fin de la síntesis entera. Puede llegar en cualquier hilo: solo pasa el
/// identificador de la utterance, que es `Sendable`.
private final class SynthesisDelegate: NSObject, AVSpeechSynthesizerDelegate, Sendable {
    private let onFinish: @Sendable (ObjectIdentifier) -> Void

    init(onFinish: @escaping @Sendable (ObjectIdentifier) -> Void) {
        self.onFinish = onFinish
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        onFinish(ObjectIdentifier(utterance))
    }
}
