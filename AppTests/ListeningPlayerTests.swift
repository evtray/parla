import Foundation
import Testing
@testable import Parla

/// Con voz de verdad y el volumen a cero: los tiempos son los de la síntesis
/// real. En serie, para que dos reproductores no se pisen.
@MainActor
@Suite(.serialized)
struct ListeningPlayerTests {

    private let text = "One cat sat. Two dogs ran. Three birds flew."

    /// Con preferencias propias: cambiar la velocidad en un test no toca la
    /// guardada de verdad.
    private func makePlayer(text: String? = nil) -> ListeningPlayer {
        let defaults = UserDefaults(suiteName: "ListeningPlayerTests-\(UUID().uuidString)")!
        let player = ListeningPlayer(preferences: Preferences(defaults: defaults))
        player.outputVolume = 0
        let voice = VoiceCatalog.resolve(savedID: nil, language: "en", among: VoiceCatalog.installed())
        player.load(text: text ?? self.text, language: "en", voiceID: voice?.identifier)
        return player
    }

    /// Consulta cada 50 ms hasta que se cumple o se acaba el tiempo.
    private func waitUntil(timeout: Duration, _ condition: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return condition()
    }

    /// Las palabras que se resaltan, en orden, hasta que se cumple `done`.
    private func wordsHeard(by player: ListeningPlayer, timeout: Duration,
                            until done: () -> Bool) async -> [NSRange] {
        var words: [NSRange] = []
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline, !done() {
            if let word = player.currentWord, word != words.last { words.append(word) }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return words
    }

    private func sentence(of word: NSRange?, in player: ListeningPlayer) -> Int? {
        word.flatMap { player.script.sentenceIndex(containing: $0.location) }
    }

    @Test func leeElTextoHastaElFinalPasandoPorCadaOracion() async {
        let player = makePlayer()
        defer { player.stop() }
        player.play(from: 0)
        let words = await wordsHeard(by: player, timeout: .seconds(20)) { player.status == .finished }
        var visited: [Int] = []
        for index in words.compactMap({ sentence(of: $0, in: player) }) where index != visited.last {
            visited.append(index)
        }
        #expect(visited == [0, 1, 2])
        #expect(player.status == .finished)
        #expect(player.currentWord == nil)
    }

    @Test func siguienteSaltaALaOracionSiguiente() async {
        let player = makePlayer()
        defer { player.stop() }
        player.play(from: 0)
        #expect(await waitUntil(timeout: .seconds(5)) { sentence(of: player.currentWord, in: player) == 0 })
        player.next()
        try? await Task.sleep(for: .milliseconds(400))
        #expect(sentence(of: player.currentWord, in: player) == 1)
    }

    @Test func unaSeleccionSuenaSolaYTermina() async {
        let player = makePlayer()
        defer { player.stop() }
        let selection = NSRange(location: 13, length: 13)   // «Two dogs ran.»
        player.playSelection(selection)
        let words = await wordsHeard(by: player, timeout: .seconds(10)) { player.status == .finished }
        #expect(!words.isEmpty)
        #expect(words.allSatisfy { $0.location >= 13 && NSMaxRange($0) <= 26 })
        #expect(player.status == .finished)
        #expect(player.selection == selection)
    }

    @Test func conRepetirLaSeleccionDaMasDeUnaVuelta() async {
        let player = makePlayer()
        defer { player.stop() }
        player.isRepeating = true
        player.playSelection(NSRange(location: 13, length: 3))   // «Two»
        #expect(await waitUntil(timeout: .seconds(10)) { player.passes >= 2 })
        #expect(player.status == .playing)
    }

    @Test func pausarDejaDeAvanzarYReanudarSigue() async {
        let player = makePlayer()
        defer { player.stop() }
        player.play(from: 0)
        #expect(await waitUntil(timeout: .seconds(5)) { player.currentWord != nil })
        player.togglePlayPause()
        let word = player.currentWord
        try? await Task.sleep(for: .milliseconds(500))
        #expect(player.status == .paused)
        #expect(player.currentWord == word)
        player.togglePlayPause()
        #expect(await waitUntil(timeout: .seconds(5)) { player.currentWord != word })
    }

    @Test func avisaCuandoEmpiezaYCuandoDejaDeSonar() async {
        let player = makePlayer()
        defer { player.stop() }
        var changes: [Bool] = []
        player.onAudibleChange = { changes.append($0) }
        player.play(from: 0)
        #expect(changes == [true])
        #expect(await waitUntil(timeout: .seconds(5)) { player.currentWord != nil })
        player.togglePlayPause()
        #expect(changes == [true, false])
        player.togglePlayPause()
        player.stop()
        #expect(changes == [true, false, true, false])
    }

    @Test func abrirOtroTextoCallaElAnteriorEnElActo() async {
        let long = (1...10).map { "Sentence number \($0) is right here." }.joined(separator: " ")
        let player = makePlayer(text: long)
        defer { player.stop() }
        player.play(from: 0)
        #expect(await waitUntil(timeout: .seconds(5)) { player.currentWord != nil })
        player.load(text: "Hi there.", language: "en", voiceID: player.voiceID)
        player.play(from: 0)
        let words = await wordsHeard(by: player, timeout: .seconds(1)) { false }
        #expect(words.allSatisfy { NSMaxRange($0) <= 9 })
    }

    @Test func cambiarLaVelocidadEnPausaNoReanuda() async {
        let player = makePlayer()
        defer { player.stop() }
        player.play(from: 0)
        #expect(await waitUntil(timeout: .seconds(10)) { sentence(of: player.currentWord, in: player) == 1 })
        player.togglePlayPause()
        let word = player.currentWord
        player.speed = .x150
        try? await Task.sleep(for: .milliseconds(500))
        #expect(player.status == .paused)
        player.togglePlayPause()
        #expect(await waitUntil(timeout: .seconds(5)) { player.currentWord != nil })
        #expect((player.currentWord?.location ?? -1) >= (word?.location ?? .max))
    }

    @Test func pararCallaYApagaRepetir() async {
        let player = makePlayer()
        defer { player.stop() }
        var changes: [Bool] = []
        player.onAudibleChange = { changes.append($0) }
        player.isRepeating = true
        player.play(from: 0)
        #expect(await waitUntil(timeout: .seconds(5)) { player.currentWord != nil })
        player.stop()
        #expect(player.status == .idle)
        #expect(!player.isRepeating)
        #expect(player.currentWord == nil)
        #expect(changes.last == false)
    }

    @Test func unTextoLargoEmpiezaASonarEnseguida() async {
        let player = makePlayer(text: "Hi.")
        defer { player.stop() }
        // La primera vez que se usa una voz tarda ~2 s: se calienta antes.
        player.play(from: 0)
        #expect(await waitUntil(timeout: .seconds(10)) { player.status == .finished })
        let page = (1...60).map { "This is sentence \($0) of a long page about quarterly results." }
            .joined(separator: " ")
        player.load(text: page, language: "en", voiceID: player.voiceID)
        player.play(from: 0)
        #expect(await waitUntil(timeout: .milliseconds(1500)) { player.currentWord != nil })
    }
}
