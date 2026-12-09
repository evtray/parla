# Práctica de escucha — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 🔊 abre una ventana «Escuchar» donde se elige qué oír (clic, selección),
se repite (🔁), se salta por oraciones, se cambia la velocidad y la voz, con la
palabra que suena resaltada; y Ajustes permite elegir la voz de cada idioma.

**Architecture:** La lógica pura vive en ParlaCore: oraciones y navegación
(`ListeningScript`), palabras con su posición en el audio (`ListeningTimeline`)
y pasos de velocidad (`ListeningSpeed`). La app pone encima un reproductor
(`ListeningPlayer`, con `AVSpeechSynthesizer.write` y su propio
`AVAudioEngine`, como `Speaker`), un catálogo de voces (`VoiceCatalog`), una
vista de texto AppKit (`ListeningTextView`) dentro de una ventana de
`WindowCoordinator`, y una puerta (`MicrophoneGate`) que silencia el micrófono
del modo Voz mientras suena la ventana.

**Tech Stack:** Swift 6 (concurrencia estricta), SwiftUI + AppKit,
AVFoundation (`AVSpeechSynthesizer`, `AVAudioEngine`), NaturalLanguage
(`NLTokenizer`), Synchronization (`Mutex`), Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-08-practica-de-escucha-design.md`

## Antes de empezar

En el árbol de trabajo hay cambios sin confirmar de otro trabajo: el plegado de
capturas en el panel (`App/AppState.swift`, `App/UI/CaptureCardView.swift`,
`App/UI/PanelView.swift`, `App/CardPresentation.swift`,
`App/CaptureKind+UI.swift`, `AppTests/CardOrderingTests.swift`,
`AppTests/CaptureFoldingTests.swift`, `README.md`). Este plan toca
`AppState.swift` y `README.md`. **Pregunta a Edwin** qué hacer con esos cambios
(confirmarlos él antes) y no empieces hasta que el árbol esté limpio. Después:
`git switch -c feat/practica-de-escucha`.

## Global Constraints

- macOS 26 (`platforms: [.macOS(.v26)]`), Swift 6 con concurrencia estricta.
  Las clases de la app son `@MainActor`.
- Los callbacks de `AVSpeechSynthesizer.write` y de
  `AVAudioPlayerNode.scheduleBuffer` son cierres `@Sendable` explícitos que
  saltan al hilo principal con `Task { @MainActor in … }`, como en
  `App/Speaker.swift`. Si heredan `@MainActor`, la app aborta.
- La voz se genera **dentro de Parla** con `write` y un `AVAudioEngine`
  propio. Nunca `speak()`: ScreenCaptureKit excluye el audio de Parla, y así
  los subtítulos no se oyen a sí mismos.
- ParlaCore no tiene dependencias, la comparte la app de iPhone y no puede
  importar AppKit.
- Comentarios, nombres de tests y textos de la interfaz en español; nombres de
  tipos y métodos en inglés, como en el resto del código.
- Tests con Swift Testing (`import Testing`, `@Test func nombreEnEspañol()`).
  Core: `make test`. App: `make test-app`, que lanza Parla como anfitriona.
- Un archivo nuevo en `App/` o `AppTests/` necesita `make generate` (XcodeGen).
  `make build` y `make test-app` ya lo hacen.
- `git add` siempre con rutas explícitas, nunca `-A` ni `.`. Mensajes de commit
  como en el historial (`feat: …`, `test: …`, `docs: …`, en español), terminados
  en `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Pasos de velocidad: 0.5×, 0.75×, 1×, 1.25×, 1.5×, 2×. Umbral de ⏮: 1,5 s.
  Espera de un clic: 250 ms. Pausa entre vueltas de 🔁: 0,5 s.
- Para probar la app desde la terminal, ver `README.md` (variables
  `PARLA_*`): lanzarla con `PARLA_STDERR_LOG=1 PARLA_API_KEY=sk-prueba`. No se
  puede clicar ni enviar teclas con `osascript`, ni hacer capturas de pantalla.
  Lo visual y lo que suena lo confirma Edwin.

## Review Focus

1. **Texto con emojis o acentos:** los rangos de oración y de palabra
   (UTF-16) cuadran con `NSTextView` y el resaltado no se desfasa. Tests en las
   tareas 2 y 3.
2. **Abrir otro texto mientras suena uno** (🔊 en otra tarjeta): el anterior
   calla en el acto y no queda ninguna palabra suya resaltada. Test en la
   tarea 8.
3. **Cambiar la velocidad o la voz en pausa:** sigue en pausa, y al reanudar
   suena a la nueva velocidad desde la palabra donde se quedó. Test en la
   tarea 8.
4. **Cerrar la ventana mientras suena:** deja de sonar, 🔁 se apaga y el
   micrófono vuelve a llegar al transcriptor. Tests en las tareas 8 y 9.
5. **Texto largo** (una página): empieza a sonar enseguida, sin esperar a
   sintetizarlo todo. Test en la tarea 8.

---

### Task 1: Comprobar las voces de Siri dentro de Parla

**Files:**
- Modify: `App/DebugHooks.swift` (nuevo hook `PARLA_PROBE_VOICES`)
- Modify: `App/Speaker.swift:80` (el log da el identificador)
- Modify: `README.md` (sección de variables de entorno)
- Modify: `docs/superpowers/specs/2026-12-08-practica-de-escucha-design.md` (§1, con el resultado)

**Interfaces:**
- Produces: nada que usen otras tareas. Es una comprobación.

- [ ] **Step 1: Hook `PARLA_PROBE_VOICES=1` en `DebugHooks.install()`**

Para cada voz de `AVSpeechSynthesisVoice.speechVoices()` con idioma `en*` o
`es*` y (`quality.rawValue >= 2` o identificador con prefijo
`com.apple.siri.`), escribe con `Log.audio.info` una línea
`sonda de voces: <identificador> creable=<AVSpeechSynthesisVoice(identifier:) != nil> frames=<n>`,
donde `n` son los frames que da `write` de «Hello.» (o «Hola.») con esa voz,
esperando el buffer vacío con un tope de 10 s.

- [ ] **Step 2: `Speaker` escribe en el log el identificador**

`Log.audio.info("voz para «\(language)»: \(voice?.identifier ?? "ninguna")")`.

- [ ] **Step 3: Compilar y lanzar con el hook**

Run: `make build`, y luego lanzar
`PARLA_STDERR_LOG=1 PARLA_API_KEY=sk-prueba PARLA_PROBE_VOICES=1 <BUILT_PRODUCTS_DIR>/Parla.app/Contents/MacOS/Parla`
con stderr a un archivo del scratchpad. Hay que esperar ~20 s y cerrarla con
`pkill -f 'Parla.app/Contents/MacOS/Parla'`. `BUILT_PRODUCTS_DIR` se obtiene
como en el objetivo `run` del `Makefile`.
Expected: una línea `sonda de voces:` por cada voz, incluidas
`com.apple.siri.natural.Carmen` y `com.apple.siri.natural.Nora`.

- [ ] **Step 4: Anotar el resultado en el spec**

En §1, cambia «Dentro de Parla aún no se sabe…» por lo que salió: si las de
Siri se pueden crear en Parla y si dan audio. Documenta `PARLA_PROBE_VOICES`
en `README.md`, junto a `PARLA_PROBE_AUDIO`.

- [ ] **Step 5: Commit**

```bash
git add App/DebugHooks.swift App/Speaker.swift README.md docs/superpowers/specs/2026-12-08-practica-de-escucha-design.md
git commit -m "test: sonda de voces para saber si Parla puede usar las de Siri"
```

---

### Task 2: `ListeningScript` — oraciones y navegación (ParlaCore)

**Files:**
- Create: `Core/Sources/ParlaCore/ListeningScript.swift`
- Test: `Core/Tests/ParlaCoreTests/ListeningScriptTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public struct ListeningScript: Sendable, Equatable {
      public static let restartThreshold: TimeInterval   // 1.5
      public let text: String
      /// Rangos UTF-16 de cada oración, en orden. Incluyen el espacio que las
      /// sigue, como los da NLTokenizer; las que son solo espacio no cuentan.
      public let sentences: [NSRange]
      public var length: Int                           // (text as NSString).length
      public init(text: String)
      public func sentenceIndex(containing location: Int) -> Int?
      public func previousStart(currentSentence: Int, elapsed: TimeInterval?) -> Int
      public func previousStart(selection: NSRange) -> Int
      public func nextStart(currentSentence: Int) -> Int?
      public func nextStart(selection: NSRange) -> Int?
  }
  ```
  Los `…Start` devuelven la posición UTF-16 donde empieza la oración destino.

- [ ] **Step 1: Write the failing tests**

```swift
import Foundation
import Testing
@testable import ParlaCore

@Test func partirEnOracionesDaRangosUTF16() {
    #expect(ListeningScript(text: "Hello there. How are you?").sentences
            == [NSRange(location: 0, length: 13), NSRange(location: 13, length: 12)])
}
@Test func unaLineaSinPuntoEsSuPropiaOracion() {
    #expect(ListeningScript(text: "Quarterly report\nRevenue grew by 12%. Costs rose.").sentences
            == [NSRange(location: 0, length: 17), NSRange(location: 17, length: 21),
                NSRange(location: 38, length: 11)])
}
@Test func lasLineasEnBlancoNoSonOraciones() {
    #expect(ListeningScript(text: "First paragraph.\n\nSecond one here.").sentences
            == [NSRange(location: 0, length: 17), NSRange(location: 18, length: 16)])
}
@Test func losEmojisCuentanComoDosUnidadesUTF16() {
    #expect(ListeningScript(text: "I love it 😀. Yes.").sentences
            == [NSRange(location: 0, length: 14), NSRange(location: 14, length: 4)])
}
@Test func unTextoSoloDeEspaciosNoTieneOraciones() {
    let script = ListeningScript(text: "  \n ")
    #expect(script.sentences.isEmpty)
    #expect(script.sentenceIndex(containing: 0) == nil)
}
@Test func unClicEnElEspacioEntreOracionesEsDeLaAnterior() {
    let script = ListeningScript(text: "Hello there. How are you?")
    #expect(script.sentenceIndex(containing: 12) == 0)
    #expect(script.sentenceIndex(containing: 13) == 1)
}
@Test func unClicMasAllaDelFinalEsLaUltimaOracion() {
    #expect(ListeningScript(text: "Hello there. How are you?").sentenceIndex(containing: 99) == 1)
}
// "One. " (0,5) · "Two. " (5,5) · "Three." (10,6)
@Test func atrasTrasElUmbralRepiteLaOracionActual() {
    let script = ListeningScript(text: "One. Two. Three.")
    #expect(script.previousStart(currentSentence: 1, elapsed: 2.0) == 5)
    #expect(script.previousStart(currentSentence: 1, elapsed: nil) == 5)
}
@Test func atrasAntesDelUmbralVaALaAnterior() {
    #expect(ListeningScript(text: "One. Two. Three.").previousStart(currentSentence: 1, elapsed: 0.5) == 0)
}
@Test func atrasEnLaPrimeraOracionSeQuedaEnElla() {
    #expect(ListeningScript(text: "One. Two. Three.").previousStart(currentSentence: 0, elapsed: 0.2) == 0)
}
@Test func adelanteVaALaSiguienteYEnLaUltimaNoHaceNada() {
    let script = ListeningScript(text: "One. Two. Three.")
    #expect(script.nextStart(currentSentence: 0) == 5)
    #expect(script.nextStart(currentSentence: 2) == nil)
}
@Test func atrasConSeleccionVaAlPrincipioDeSuOracion() {
    #expect(ListeningScript(text: "One. Two. Three.")
            .previousStart(selection: NSRange(location: 6, length: 2)) == 5)
}
@Test func adelanteConSeleccionVaTrasLaOracionDondeTermina() {
    let script = ListeningScript(text: "One. Two. Three.")
    // Empieza en la oración 0 y termina en la 1 (índice 6): la siguiente es la 2.
    #expect(script.nextStart(selection: NSRange(location: 2, length: 5)) == 10)
    #expect(script.nextStart(selection: NSRange(location: 11, length: 3)) == nil)
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `make test`
Expected: FAIL, porque `ListeningScript` no existe.

- [ ] **Step 3: Implement `ListeningScript` in `Core/Sources/ParlaCore/ListeningScript.swift`**

`NLTokenizer(unit: .sentence)` sobre todo el texto, `NSRange(range, in: text)`
por cada token, y quita los que solo tienen espacio o saltos de línea.
`sentenceIndex(containing:)` da la última oración con `location <=` la
posición: 0 si va antes de la primera y `nil` si no hay oraciones.
`elapsed == nil` cuenta como pasado el umbral. Con selección, la oración donde
termina es la que contiene `NSMaxRange(selection) - 1`.

- [ ] **Step 4: Run test to verify it passes**

Run: `make test`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add Core/Sources/ParlaCore/ListeningScript.swift Core/Tests/ParlaCoreTests/ListeningScriptTests.swift
git commit -m "feat: oraciones y navegación de la ventana de escucha"
```

---

### Task 3: `ListeningTimeline` — qué palabra suena (ParlaCore)

**Files:**
- Create: `Core/Sources/ParlaCore/ListeningTimeline.swift`
- Test: `Core/Tests/ParlaCoreTests/ListeningTimelineTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public struct ListeningTimeline: Sendable, Equatable {
      public struct Word: Sendable, Equatable {
          public let range: NSRange      // en el texto completo
          public let byteOffset: Int     // AVSpeechSynthesisMarker.byteSampleOffset
      }
      /// Dónde empieza, en el texto completo, la subcadena que se sintetizó.
      public let start: Int
      public private(set) var words: [Word]          // ordenadas por byteOffset
      public init(start: Int)
      /// `range` es relativo a la subcadena, como `AVSpeechSynthesisMarker.textRange`.
      public mutating func addWord(range: NSRange, byteOffset: Int)
      public func word(atByteOffset offset: Int) -> NSRange?
      public func byteOffset(ofFirstWordFrom location: Int) -> Int?
  }
  ```
  `byteSampleOffset` va en **bytes** del formato de los buffers. Con las voces
  de Apple, los buffers son Float32 mono a 22 050 Hz, así que son 4 bytes por
  frame. Quien la use multiplica los frames del reproductor por
  `buffer.format.streamDescription.pointee.mBytesPerFrame`.

- [ ] **Step 1: Write the failing tests**

Marcas reales de Samantha para «I look forward to hearing from you.»:
`(0, «I»)`, `(11440, «look»)`, `(29920, «forward»)`.

```swift
@Test func lasPalabrasSeTrasladanAlTextoCompleto() {
    var timeline = ListeningTimeline(start: 20)
    timeline.addWord(range: NSRange(location: 2, length: 4), byteOffset: 11440)
    #expect(timeline.words == [.init(range: NSRange(location: 22, length: 4), byteOffset: 11440)])
}
@Test func laPalabraQueSuenaEsLaUltimaQueEmpezo() {
    var timeline = ListeningTimeline(start: 0)
    timeline.addWord(range: NSRange(location: 0, length: 1), byteOffset: 0)
    timeline.addWord(range: NSRange(location: 2, length: 4), byteOffset: 11440)
    timeline.addWord(range: NSRange(location: 7, length: 7), byteOffset: 29920)
    #expect(timeline.word(atByteOffset: 0) == NSRange(location: 0, length: 1))
    #expect(timeline.word(atByteOffset: 20000) == NSRange(location: 2, length: 4))
    #expect(timeline.word(atByteOffset: 29920) == NSRange(location: 7, length: 7))
    #expect(timeline.word(atByteOffset: 999_999) == NSRange(location: 7, length: 7))
}
@Test func antesDeLaPrimeraPalabraNoSuenaNinguna() {
    var timeline = ListeningTimeline(start: 0)
    timeline.addWord(range: NSRange(location: 0, length: 3), byteOffset: 4000)
    #expect(timeline.word(atByteOffset: 100) == nil)
}
@Test func lasMarcasQueLleganDesordenadasSeOrdenan() {
    var timeline = ListeningTimeline(start: 0)
    timeline.addWord(range: NSRange(location: 7, length: 7), byteOffset: 29920)
    timeline.addWord(range: NSRange(location: 2, length: 4), byteOffset: 11440)
    #expect(timeline.word(atByteOffset: 20000) == NSRange(location: 2, length: 4))
}
@Test func laPrimeraPalabraDesdeUnaPosicion() {
    var timeline = ListeningTimeline(start: 0)
    timeline.addWord(range: NSRange(location: 2, length: 4), byteOffset: 11440)
    timeline.addWord(range: NSRange(location: 7, length: 7), byteOffset: 29920)
    #expect(timeline.byteOffset(ofFirstWordFrom: 5) == 29920)
    #expect(timeline.byteOffset(ofFirstWordFrom: 100) == nil)
}
@Test func unaPalabraTrasUnEmojiConservaSuRangoUTF16() {
    // «I love it 😀. Yes.»: sintetizado desde la oración 2 (posición 14).
    var timeline = ListeningTimeline(start: 14)
    timeline.addWord(range: NSRange(location: 0, length: 3), byteOffset: 0)
    #expect(timeline.word(atByteOffset: 10) == NSRange(location: 14, length: 3))
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `make test`
Expected: FAIL, porque `ListeningTimeline` no existe.

- [ ] **Step 3: Implement `ListeningTimeline` in `Core/Sources/ParlaCore/ListeningTimeline.swift`**

Inserción ordenada por `byteOffset` y búsqueda binaria en `word(atByteOffset:)`.

- [ ] **Step 4: Run test to verify it passes**

Run: `make test`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add Core/Sources/ParlaCore/ListeningTimeline.swift Core/Tests/ParlaCoreTests/ListeningTimelineTests.swift
git commit -m "feat: qué palabra suena según la posición del audio"
```

---

### Task 4: `ListeningSpeed` — pasos de velocidad calibrados

**Files:**
- Create: `Core/Sources/ParlaCore/ListeningSpeed.swift`
- Test: `Core/Tests/ParlaCoreTests/ListeningSpeedTests.swift`
- Test: `AppTests/ListeningSpeedCalibrationTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public enum ListeningSpeed: Double, CaseIterable, Sendable, Identifiable {
      case x050 = 0.5, x075 = 0.75, x100 = 1, x125 = 1.25, x150 = 1.5, x200 = 2
      public var id: Double { rawValue }
      public var label: String          // "0.5×" "0.75×" "1×" "1.25×" "1.5×" "2×"
      public var utteranceRate: Float   // para AVSpeechUtterance.rate
  }
  ```

La escala de `rate` no es lineal. La medí con Zoe y Ava (Premium): 0 → 0,56×,
0,2 → 0,73×, 0,5 → 1×, 0,55 → 1,29×, 0,58 → 1,48×, 0,65 → 1,88× y 0,7 → 2,19×.
Ni con 0 se llega a 0,5×: el paso más lento se queda en ~0,56×. Valores de
partida: `0.0, 0.22, 0.5, 0.54, 0.585, 0.67`.

- [ ] **Step 1: Write the failing tests**

Core (`ListeningSpeedTests.swift`):

```swift
@Test func losPasosDeVelocidadYSusEtiquetas() {
    #expect(ListeningSpeed.allCases.map(\.label) == ["0.5×", "0.75×", "1×", "1.25×", "1.5×", "2×"])
}
@Test func aVelocidadNormalUsaElRitmoPorDefectoDeApple() {
    #expect(ListeningSpeed.x100.utteranceRate == 0.5)   // AVSpeechUtteranceDefaultSpeechRate
}
@Test func cadaPasoEsMasRapidoQueElAnterior() {
    let rates = ListeningSpeed.allCases.map(\.utteranceRate)
    #expect(rates == rates.sorted() && Set(rates).count == rates.count)
}
```

App (`ListeningSpeedCalibrationTests.swift`): sintetiza con `write` (sin
reproducir) «I look forward to hearing from you. See you soon at the office
tomorrow, and bring the report.» con
`AVSpeechSynthesisVoice(identifier: "com.apple.voice.compact.en-US.Samantha")`
(o `AVSpeechSynthesisVoice(language: "en-US")` si no está) a cada
`utteranceRate`, y suma los frames.

```swift
@Test func cadaPasoSuenaAproximadamenteALaVelocidadQueDice() async {
    let normal = Double(await frames(at: ListeningSpeed.x100.utteranceRate))
    for speed in ListeningSpeed.allCases {
        let measured = normal / Double(await frames(at: speed.utteranceRate))
        #expect(abs(measured / speed.rawValue - 1) <= 0.15, "\(speed.label) suena a \(measured)×")
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `make test` y `make test-app`
Expected: FAIL, porque `ListeningSpeed` no existe.

- [ ] **Step 3: Implement `ListeningSpeed` in `Core/Sources/ParlaCore/ListeningSpeed.swift`**

Con los valores de partida. Si la calibración falla en algún paso, ajusta ese
valor y nada más.

- [ ] **Step 4: Run tests to verify they pass**

Run: `make test` y `make test-app`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add Core/Sources/ParlaCore/ListeningSpeed.swift Core/Tests/ParlaCoreTests/ListeningSpeedTests.swift AppTests/ListeningSpeedCalibrationTests.swift
git commit -m "feat: pasos de velocidad de la escucha, calibrados con voces reales"
```

---

### Task 5: `VoiceCatalog` y `Speaker` con voz elegida

**Files:**
- Create: `App/Listening/VoiceCatalog.swift`
- Modify: `App/Speaker.swift`
- Test: `AppTests/VoiceCatalogTests.swift`
- Test: `AppTests/SpeakerTests.swift` (uno nuevo)

**Interfaces:**
- Produces:
  ```swift
  // En Speaker.VoiceOption, dos campos nuevos al final (los tests de hoy siguen compilando):
  var name = ""
  /// `AVSpeechSynthesisVoice(identifier:)` la puede crear en este proceso.
  var isUsable = true

  extension Speaker {
      /// La regla de acento que hoy vive dentro de bestVoice: es-* sin es-ES, en-US.
      nonisolated static func prefersAccent(_ voice: VoiceOption, language: String) -> Bool
  }

  enum VoiceCatalog {
      nonisolated static func installed() -> [Speaker.VoiceOption]
      nonisolated static func voices(for language: String, among: [Speaker.VoiceOption]) -> [Speaker.VoiceOption]
      nonisolated static func resolve(savedID: String?, language: String,
                                      among: [Speaker.VoiceOption]) -> Speaker.VoiceOption?
      nonisolated static func label(for voice: Speaker.VoiceOption) -> String
      nonisolated static func hasVoices(for language: String) -> Bool
  }

  // Speaker
  init(language: String = "es", voiceID: String? = nil)
  func setVoice(identifier: String?)   // vale desde la siguiente frase
  ```

- [ ] **Step 1: Write the failing tests**

```swift
private func option(_ id: String, _ language: String, _ quality: Int, name: String = "",
                    novelty: Bool = false, usable: Bool = true) -> Speaker.VoiceOption {
    Speaker.VoiceOption(identifier: id, language: language, quality: quality,
                        isNovelty: novelty, name: name, isUsable: usable)
}
private let ava = option("com.apple.voice.premium.en-US.Ava", "en-US", 3, name: "Ava (Premium)")
private let zoe = option("com.apple.voice.premium.en-US.Zoe", "en-US", 3, name: "Zoe (Premium)")
private let daniel = option("com.apple.voice.enhanced.en-GB.Daniel", "en-GB", 2, name: "Daniel (Enhanced)")
private let samantha = option("com.apple.voice.compact.en-US.Samantha", "en-US", 1, name: "Samantha")
private let karen = option("com.apple.voice.compact.en-AU.Karen", "en-AU", 1, name: "Karen")
private let nora = option("com.apple.siri.natural.Nora", "en-US", 2, name: "Voice 4", usable: false)
private let bells = option("com.apple.speech.synthesis.voice.Bells", "en-US", 1, name: "Bells", novelty: true)

@Test func elCatalogoQuitaLasDeBromaYLasQueNoSePuedenCrear() {
    let ids = VoiceCatalog.voices(for: "en", among: [samantha, nora, bells]).map(\.identifier)
    #expect(ids == [samantha.identifier])
}
@Test func elCatalogoOrdenaPorCalidadLuegoAcentoLuegoNombre() {
    let ids = VoiceCatalog.voices(for: "en", among: [samantha, karen, daniel, zoe, ava]).map(\.identifier)
    #expect(ids == [ava, zoe, daniel, samantha, karen].map(\.identifier))
}
@Test func laVozGuardadaGanaALaAutomatica() {
    #expect(VoiceCatalog.resolve(savedID: zoe.identifier, language: "en", among: [ava, zoe])?.identifier
            == zoe.identifier)
}
@Test func unaVozGuardadaQueYaNoEstaCaeALaAutomatica() {
    #expect(VoiceCatalog.resolve(savedID: "com.apple.voice.premium.en-US.Borrada", language: "en",
                                 among: [ava, zoe])?.identifier == ava.identifier)
}
@Test func unaVozGuardadaQueNoSePuedeCrearCaeALaAutomatica() {
    #expect(VoiceCatalog.resolve(savedID: nora.identifier, language: "en", among: [nora, samantha])?.identifier
            == samantha.identifier)
}
@Test func unaVozGuardadaDeOtroIdiomaNoSeUsa() {
    let paulina = option("com.apple.voice.compact.es-MX.Paulina", "es-MX", 1, name: "Paulina")
    #expect(VoiceCatalog.resolve(savedID: paulina.identifier, language: "en", among: [paulina, ava])?.identifier
            == ava.identifier)
}
@Test func laEtiquetaLlevaNombreYPais() {
    #expect(VoiceCatalog.label(for: zoe) == "Zoe (Premium) — Estados Unidos")
}
@Test func lasDeSiriLoDicenEnLaEtiqueta() {
    var usableNora = nora; usableNora.isUsable = true
    #expect(VoiceCatalog.label(for: usableNora) == "Voice 4 (Siri) — Estados Unidos")
}
```

En `SpeakerTests.swift`:

```swift
@Test func nuncaEligeUnaVozQueNoSePuedeCrear() {
    let chosen = Speaker.bestVoice(among: [
        Speaker.VoiceOption(identifier: "com.apple.siri.natural.Carmen", language: "es-MX",
                            quality: 2, isUsable: false),
        voice("es-MX", 1, "com.apple.voice.compact.es-MX.Paulina"),
    ])
    #expect(chosen?.identifier == "com.apple.voice.compact.es-MX.Paulina")
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `make test-app`
Expected: FAIL, porque `VoiceCatalog` y los campos nuevos no existen.

- [ ] **Step 3: Implement**

- `bestVoice` filtra `isUsable` y usa `prefersAccent`.
- `voices(for:among:)` filtra por prefijo de idioma, `isUsable` y `!isNovelty`,
  y ordena por calidad (de mayor a menor), luego `prefersAccent` y luego `name`.
- `resolve` usa la guardada si está entre `voices(for:among:)`; si no,
  `bestVoice`.
- `label`: `name`, más « (Siri)» si el identificador empieza por
  `com.apple.siri.`, más « — » y el país de la región de `language`
  (`Locale(identifier: "es").localizedString(forRegionCode:)`).
- `installed()` mapea `speechVoices()` y calcula `isUsable` intentando crear
  cada voz. `hasVoices(for:)` es `!voices(for:among: installed()).isEmpty`.
- `Speaker.init` resuelve con `VoiceCatalog.resolve(savedID: voiceID, …)`.
  `setVoice(identifier:)` vuelve a resolver y escribe la voz en el log.

- [ ] **Step 4: Run tests to verify they pass**

Run: `make test-app`
Expected: PASS, también los de `SpeakerTests` que ya había.

- [ ] **Step 5: Commit**

```bash
git add App/Listening/VoiceCatalog.swift App/Speaker.swift AppTests/VoiceCatalogTests.swift AppTests/SpeakerTests.swift
git commit -m "feat: catálogo de voces que se pueden usar y voz elegida en Speaker"
```

---

### Task 6: Preferencias de voz y velocidad, y Ajustes › Voz

**Files:**
- Modify: `App/Preferences.swift`
- Modify: `App/AppState.swift` (`voiceIDs`, `setVoiceID`, `voiceOptions`, `previewVoice`, el `Speaker` de los subtítulos)
- Modify: `App/Studio/SettingsSection.swift`
- Test: `AppTests/PreferencesTests.swift`

**Interfaces:**
- Consumes: `VoiceCatalog`, `Speaker.init(language:voiceID:)`, `Speaker.setVoice(identifier:)` (tarea 5); `ListeningSpeed` (tarea 4).
- Produces:
  ```swift
  // Preferences
  var voiceIDs: [String: String]      // clave "voiceIDs"; por defecto [:]
  var listeningSpeed: ListeningSpeed  // clave "listeningSpeed" (rawValue Double); por defecto .x100

  // AppState
  var voiceIDs: [String: String]      // se persiste; didSet: subtitleSpeaker?.setVoice(identifier: voiceIDs["es"])
  func setVoiceID(_ id: String?, for language: String)
  func voiceOptions(for language: String) -> [Speaker.VoiceOption]   // VoiceCatalog.installed() una vez por arranque
  func previewVoice(language: String)
  ```

- [ ] **Step 1: Write the failing tests** (en `PreferencesTests.swift`, con `withScratchDefaults`)

```swift
@Test func laVozElegidaPorIdiomaSobreviveAReabrirLaApp() {
    withScratchDefaults { defaults in
        Preferences(defaults: defaults).voiceIDs = ["en": "com.apple.voice.premium.en-US.Zoe"]
        #expect(Preferences(defaults: defaults).voiceIDs == ["en": "com.apple.voice.premium.en-US.Zoe"])
    }
}
@Test func sinVozGuardadaEsAutomatica() {
    withScratchDefaults { #expect(Preferences(defaults: $0).voiceIDs.isEmpty) }
}
@Test func laVelocidadDeEscuchaEmpiezaEn1x() {
    withScratchDefaults { #expect(Preferences(defaults: $0).listeningSpeed == .x100) }
}
@Test func laVelocidadElegidaSobreviveAReabrirLaApp() {
    withScratchDefaults { defaults in
        Preferences(defaults: defaults).listeningSpeed = .x075
        #expect(Preferences(defaults: defaults).listeningSpeed == .x075)
    }
}
@Test func unaVelocidadGuardadaQueNoExisteCaeA1x() {
    withScratchDefaults { defaults in
        defaults.set(3.0, forKey: "listeningSpeed")
        #expect(Preferences(defaults: defaults).listeningSpeed == .x100)
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `make test-app`
Expected: FAIL

- [ ] **Step 3: Implement the preferences and the `AppState` API above**

- `startSubtitles` crea `Speaker(language: "es", voiceID: voiceIDs["es"])`.
- `previewVoice(language:)` lee con un `Speaker` propio (`previewSpeaker`),
  callando antes el anterior. En inglés lee «Hi! This is how I sound when I
  read your captures.» y en español «Hola, así sueno cuando leo tus
  subtítulos.».

- [ ] **Step 4: Sección «Voz» en `SettingsSection`, antes de «Subtítulos»**

- Picker «Inglés» y picker «Español (subtítulos)». Cada uno con
  `Text("Automática").tag(String?.none)` y luego
  `VoiceCatalog.label(for:)` de cada voz de `state.voiceOptions(for:)`, con
  `tag(Optional(identifier))`. Cada picker lleva un botón «Probar» al lado.
- Pasa a esta sección el texto que hoy está en «Subtítulos» sobre dónde
  descargar voces. Cámbialo a: «Las voces premium y mejoradas suenan más
  naturales. Se descargan gratis en Ajustes del Sistema › Accesibilidad ›
  Contenido leído.». Añade un botón «Abrir Contenido leído» que abra ese panel.
  Prueba la URL con `open` hasta dar con una que lleve a Contenido leído, o al
  menos a Accesibilidad (por ejemplo
  `x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent`).

- [ ] **Step 5: Run tests and build**

Run: `make test-app`
Expected: PASS. Que Edwin abra Ajustes, elija Zoe en «Inglés» y pulse
«Probar»: tiene que oír a Zoe.

- [ ] **Step 6: Commit**

```bash
git add App/Preferences.swift App/AppState.swift App/Studio/SettingsSection.swift AppTests/PreferencesTests.swift
git commit -m "feat: elegir la voz de inglés y de español en Ajustes"
```

---

### Task 7: `MicrophoneGate` — el modo Voz no oye a la ventana

**Files:**
- Create: `App/Audio/MicrophoneGate.swift`
- Modify: `App/Audio/AudioSource.swift` (`AudioConversion.silence`)
- Modify: `App/Audio/AudioCapture.swift` (`init(preferredInputUID:gate:)` y el tap)
- Test: `AppTests/MicrophoneGateTests.swift`

**Interfaces:**
- Produces:
  ```swift
  /// Si el audio del micrófono llega al transcriptor. La cierra la ventana de
  /// escucha mientras suena: por altavoces, el micro oiría la voz.
  final class MicrophoneGate: Sendable {
      var isClosed: Bool { get }                 // empieza en false
      func set(closed: Bool)
  }
  enum AudioConversion {
      nonisolated static func silence(_ buffer: AVAudioPCMBuffer)   // pone a cero, no cambia frameLength
  }
  // AudioCapture
  init(preferredInputUID: String? = nil, gate: MicrophoneGate? = nil)
  ```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func laPuertaEmpiezaAbierta() { #expect(!MicrophoneGate().isClosed) }
@Test func laPuertaSeCierraYSeAbre() {
    let gate = MicrophoneGate()
    gate.set(closed: true);  #expect(gate.isClosed)
    gate.set(closed: false); #expect(!gate.isClosed)
}
@Test func elSilencioDejaLasMuestrasACeroSinCambiarLaLongitud() throws {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024))
    buffer.frameLength = 1024
    for i in 0..<1024 { buffer.floatChannelData![0][i] = 0.5 }
    AudioConversion.silence(buffer)
    #expect(buffer.frameLength == 1024)
    #expect((0..<1024).allSatisfy { buffer.floatChannelData![0][$0] == 0 })
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `make test-app`
Expected: FAIL

- [ ] **Step 3: Implement**

- `MicrophoneGate` con `Mutex<Bool>` de `Synchronization`.
- `silence` pone a cero los canales float, int16 o int32 que tenga el buffer.
- En el tap de `AudioCapture`, si `gate?.isClosed == true`, el buffer
  convertido se silencia antes del `yield`. Se cambia por silencio en vez de
  descartarlo para que la línea de tiempo del transcriptor siga continua. El
  nivel RMS no cambia.

- [ ] **Step 4: Run tests to verify they pass**

Run: `make test-app`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add App/Audio/MicrophoneGate.swift App/Audio/AudioSource.swift App/Audio/AudioCapture.swift AppTests/MicrophoneGateTests.swift
git commit -m "feat: puerta para silenciar el micrófono mientras suena la escucha"
```

---

### Task 8: `ListeningPlayer` — el reproductor

**Files:**
- Create: `App/Listening/ListeningPlayer.swift`
- Test: `AppTests/ListeningPlayerTests.swift`

**Interfaces:**
- Consumes: `ListeningScript`, `ListeningTimeline`, `ListeningSpeed` (tareas 2–4); `VoiceCatalog.resolve` (tarea 5); `Preferences.listeningSpeed` (tarea 6); `AudioChunk` (`App/Audio/AudioCapture.swift`).
- Produces:
  ```swift
  @MainActor @Observable
  final class ListeningPlayer {
      enum Status: Equatable { case idle, playing, paused, finished }
      private(set) var script: ListeningScript
      private(set) var language: String
      private(set) var status: Status
      private(set) var currentWord: NSRange?
      /// Vueltas empezadas de la unidad actual (1 en la primera). Para 🔁 y los tests.
      private(set) var passes: Int
      /// La selección de la vista; `nil` es sin selección. La vista la escribe y la refleja.
      var selection: NSRange?
      var isRepeating: Bool
      var speed: ListeningSpeed          // se persiste en Preferences.listeningSpeed
      var voiceID: String?
      var outputVolume: Float            // 0 en los tests y con PARLA_LISTEN_MUTED
      @ObservationIgnored var onAudibleChange: (@MainActor (Bool) -> Void)?

      init(preferences: Preferences = .shared)
      func load(text: String, language: String, voiceID: String?)
      func play(from location: Int)      // clic
      func playSelection(_ range: NSRange)
      func togglePlayPause()
      func previous()
      func next()
      func stop()                        // cerrar la ventana
  }
  ```

**Reglas** (§4.2 del spec). La «unidad» es el rango que se sintetiza:
*hasta el final* (de una posición al final del texto), *selección* u
*oración en bucle*.

| Evento | Qué hace |
|---|---|
| `load` | `stop()`, nuevo `script`, `selection = nil`, `status = .idle`. |
| `play(from:)` | Quita la selección. Con 🔁: bucle de la oración que contiene la posición. Sin 🔁: hasta el final desde el principio de esa oración. |
| `playSelection` | `selection = range`. Suena solo ese rango; en bucle si hay 🔁. |
| Fin de una pasada | Si es bucle (selección o oración con 🔁): 0,5 s de pausa, `passes += 1` y otra vez los mismos buffers, sin sintetizar. Oración a la que se le quitó 🔁: hasta el final desde la oración siguiente (o `.finished` si era la última). Hasta el final: `.finished`. Selección sin 🔁: `.finished`, y la selección se queda. |
| 🔁 encendido | Sonando hasta el final: bucle de la oración actual desde su principio. Sonando una selección: esa pasada ya cuenta como bucle. En pausa o parado: solo queda marcado. |
| 🔁 apagado | Termina la pasada actual y sigue según «Fin de una pasada». |
| `togglePlayPause` | `.playing` → pausa. `.paused` → reanuda (si cambió la velocidad o la voz, sintetiza de nuevo desde `currentWord`). `.idle`/`.finished` → `playSelection(selection)` si hay selección; si no, `play(from: 0)`. |
| `previous` | Con selección: la quita y va a `script.previousStart(selection:)`. Sin selección: `script.previousStart(currentSentence:elapsed:)`, donde `elapsed` son los segundos desde la primera palabra de la oración actual (`timeline.byteOffset(ofFirstWordFrom:)`), o `nil` si no está. Con 🔁, en bucle de la oración destino. |
| `next` | Igual, con `nextStart`. Si da `nil`, no hace nada. |
| `speed`/`voiceID` cambian | Sonando: hasta el final desde `currentWord`, o el bucle desde su principio. En pausa: sigue en pausa y se sintetiza de nuevo al reanudar. |
| `stop` | Calla en el acto, `status = .idle`, `currentWord = nil`, `isRepeating = false` (sin disparar su regla) y `onAudibleChange(false)`. |

`onAudibleChange(true)` al pasar a `.playing`, y `false` al salir de
`.playing`. Solo se llama cuando cambia.

- [ ] **Step 1: Write the failing tests**

Suite `@MainActor @Suite(.serialized)`. Cada test crea su `ListeningPlayer`
con `outputVolume = 0` y una voz inglesa de `VoiceCatalog.resolve(savedID:
nil, language: "en", among: VoiceCatalog.installed())`. Helper
`waitUntil(timeout: Duration, _ condition: () -> Bool) async -> Bool`, que
consulta cada 50 ms. Texto común:
`let text = "One cat sat. Two dogs ran. Three birds flew."`.

```swift
@Test func leeElTextoHastaElFinalPasandoPorCadaOracion() async
//   play(from: 0); recoge sentenceIndex(containing:) de cada currentWord hasta .finished (tope 20 s)
//   #expect(visited == [0, 1, 2]) y #expect(player.currentWord == nil)
@Test func siguienteSaltaALaOracionSiguiente() async
//   play(from: 0); espera currentWord en la oración 0; next(); espera 400 ms
//   #expect(script.sentenceIndex(containing: currentWord!.location) == 1)
@Test func unaSeleccionSuenaSolaYTermina() async
//   playSelection(NSRange(location: 13, length: 13)) («Two dogs ran.»); hasta .finished
//   #expect(cada currentWord observado está dentro de 13..<26) y #expect(player.selection != nil)
@Test func conRepetirLaSeleccionDaMasDeUnaVuelta() async
//   isRepeating = true; playSelection(NSRange(location: 13, length: 3))
//   #expect(await waitUntil(timeout: .seconds(10)) { player.passes >= 2 })
//   #expect(player.status == .playing)
@Test func pausarDejaDeAvanzarYReanudarSigue() async
//   play(from: 0); espera currentWord; togglePlayPause(); w = currentWord; espera 500 ms
//   #expect(status == .paused && currentWord == w)
//   togglePlayPause(); #expect(await waitUntil(timeout: .seconds(5)) { currentWord != w })
@Test func avisaCuandoEmpiezaYCuandoDejaDeSonar() async
//   recoge onAudibleChange; play → [true]; pausa → [true, false]; reanuda y stop() → [true, false, true, false]
@Test func abrirOtroTextoCallaElAnteriorEnElActo() async            // Review Focus 2
//   play(from: 0) de un texto de 10 oraciones; espera currentWord; load(text: "Hi there.", …); play(from: 0)
//   durante 1 s, cada currentWord observado cumple NSMaxRange(word) <= 9
@Test func cambiarLaVelocidadEnPausaNoReanuda() async               // Review Focus 3
//   play; espera la oración 1; pausa; w = currentWord; speed = .x150; espera 500 ms
//   #expect(status == .paused)
//   togglePlayPause(); espera currentWord != nil; #expect(currentWord!.location >= w!.location)
@Test func pararCallaYApagaRepetir() async                          // Review Focus 4
//   isRepeating = true; play(from: 0); espera currentWord; stop()
//   #expect(status == .idle && !isRepeating && currentWord == nil); el último onAudibleChange es false
@Test func unTextoLargoEmpiezaASonarEnseguida() async               // Review Focus 5
//   calienta la voz: load("Hi.") y play hasta .finished
//   load(60 oraciones); play(from: 0)
//   #expect(await waitUntil(timeout: .milliseconds(1500)) { player.currentWord != nil })
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `make test-app`
Expected: FAIL, porque `ListeningPlayer` no existe.

- [ ] **Step 3: Implement `ListeningPlayer` in `App/Listening/ListeningPlayer.swift`**

- Síntesis y reproducción como en `Speaker`: `write(_:toBufferCallback:toMarkerCallback:)`,
  `AVAudioEngine` propio con `AVAudioPlayerNode`, contador `generation` para
  descartar lo viejo y los buffers programados según llegan.
  `engine.mainMixerNode.outputVolume = outputVolume`.
- La utterance es la subcadena de la unidad, con
  `rate = speed.utteranceRate` y la voz `VoiceCatalog.resolve(savedID: voiceID, language: language, …)`.
- Callback de marcas: dentro del cierre `@Sendable`, se queda solo con las
  marcas `.word` como pares `(NSRange, Int)`, que son `Sendable`, y salta al
  hilo principal para `timeline.addWord`.
- Los buffers de una unidad que puede repetirse se guardan. Cada vuelta hace
  `player.stop()`, vuelve a programar y `play()`, así que `sampleTime` empieza
  en 0 en cada pasada.
- Posición: mientras `.playing`, una `Task` cada 50 ms lee
  `player.playerTime(forNodeTime: player.lastRenderTime)?.sampleTime`, lo
  multiplica por `mBytesPerFrame` del formato de los buffers y actualiza
  `currentWord = timeline.word(atByteOffset:)`.
- Fin de pasada: síntesis terminada (buffer vacío) y todos los buffers
  reproducidos, como `finishIfDone()` en `Speaker`.
- Log: `Log.audio.info("escucha: …")` al empezar una unidad (posición y
  longitud, sin el texto), al terminar y al parar.

- [ ] **Step 4: Run tests to verify they pass**

Run: `make test-app`
Expected: PASS. Si algún test de tiempos falla de vez en cuando, súbele el
tope, pero no el de 1,5 s del texto largo.

- [ ] **Step 5: Commit**

```bash
git add App/Listening/ListeningPlayer.swift AppTests/ListeningPlayerTests.swift
git commit -m "feat: reproductor de la escucha con saltos, repetición y velocidad"
```

---

### Task 9: La ventana «Escuchar»

**Files:**
- Create: `App/Listening/ListeningTextView.swift`
- Create: `App/Listening/ListeningView.swift`
- Modify: `App/Windows/WindowCoordinator.swift`
- Modify: `App/AppState.swift` (`listening`, `microphoneGate`, `listen(to:language:)`)
- Modify: `App/DebugHooks.swift` (`PARLA_LISTEN_TEXT`, `PARLA_LISTEN_MUTED`)
- Test: `AppTests/ListeningWindowTests.swift`

**Interfaces:**
- Consumes: `ListeningPlayer` (tarea 8), `VoiceCatalog` y `AppState.setVoiceID`/`voiceOptions` (tareas 5–6), `MicrophoneGate` (tarea 7).
- Produces:
  ```swift
  // WindowCoordinator: parámetros nuevos con valor por defecto, para que WelcomeFlowTests siga compilando
  init(preferences:studioContent:welcomeContent:
       listeningContent: @escaping @MainActor () -> AnyView = { AnyView(EmptyView()) },
       onListeningClose: @escaping @MainActor () -> Void = {})
  func showListening()
  private(set) var listening: NSWindow?

  // AppState
  let listening: ListeningPlayer
  let microphoneGate: MicrophoneGate
  func listen(to text: String, language: String)   // texto vacío: nada
  ```

- [ ] **Step 1: Write the failing tests**

```swift
@MainActor @Test func abrirLaEscuchaDosVecesUsaLaMismaVentana() {
    let windows = WindowCoordinator(studioContent: { _ in AnyView(EmptyView()) },
                                    welcomeContent: { AnyView(EmptyView()) })
    windows.showListening()
    let first = windows.listening
    windows.showListening()
    #expect(first != nil && windows.listening === first)
    #expect(first?.title == "Escuchar")
    first?.close()
}
@MainActor @Test func cerrarLaEscuchaAvisaUnaVez() {
    var closes = 0
    let windows = WindowCoordinator(studioContent: { _ in AnyView(EmptyView()) },
                                    welcomeContent: { AnyView(EmptyView()) },
                                    onListeningClose: { closes += 1 })
    windows.showListening()
    windows.listening?.close()
    #expect(closes == 1)
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `make test-app`
Expected: FAIL

- [ ] **Step 3: `WindowCoordinator`**

`makeListeningWindow()` como `makeStudioWindow()`: título «Escuchar»,
`isReleasedWhenClosed = false`, 560×420, `setFrameAutosaveName("Escuchar")` y
`delegate = self`. `windowWillClose` llama a `onListeningClose()` cuando la
ventana es `listening`. `showListening()` la reutiliza y la trae al frente con
`bringToFront`.

- [ ] **Step 4: `ListeningTextView` (`NSViewRepresentable`)**

- `NSScrollView` con una subclase de `NSTextView` con TextKit 1
  (`NSTextStorage` → `NSLayoutManager` → `NSTextContainer`), no editable y
  seleccionable.
- Fuente serif de 18 pt: `NSFont.systemFont(ofSize: 18)` con
  `fontDescriptor.withDesign(.serif)`. Es lo mismo que `Theme.english` en
  AppKit.
- Entradas: `text`, `currentWord: NSRange?` y `selection: NSRange?`.
- Callbacks: `onClick(Int)`, `onSelect(NSRange)` y
  `onCommand(ListeningCommand)`, con
  `enum ListeningCommand { case playPause, previous, next }`.
- Ratón: `super.mouseDown(with:)` vuelve al soltar el botón. Entonces:
  - si `selectedRange().length > 0`, llama a `onSelect`;
  - si es un clic simple (`clickCount == 1`), programa `onClick` a 250 ms.
  Cualquier `mouseDown` nuevo cancela lo programado.
- Teclas en `keyDown`: espacio (keyCode 49) es `.playPause`, ← (123) es
  `.previous` y → (124) es `.next`. Las demás van a `super`.
- Resaltado: un atributo temporal `.backgroundColor` de
  `layoutManager.addTemporaryAttribute` sobre `currentWord`, con el acento
  (`NSColor(named: "AccentColor")`) a 35 % de opacidad. Al moverse, se quita el
  anterior. Si la palabra queda fuera de `visibleRect`, se llama a
  `scrollRangeToVisible`.
- Si `selection` pasa a `nil` y la vista tiene una selección, la quita.
- La vista de texto es la primera en responder al mostrarse la ventana.

- [ ] **Step 5: `ListeningView` (SwiftUI)**

El texto arriba y una barra abajo:

| Control | Icono o forma | Acción |
|---|---|---|
| ⏮ | `backward.fill` | `previous()` |
| ⏯ | `play.fill` / `pause.fill` | `togglePlayPause()` |
| ⏭ | `forward.fill` | `next()` |
| 🔁 | `repeat`, teñido con `Theme.accent` cuando está encendido | alterna `isRepeating` |
| Velocidad | Menú con las etiquetas de `ListeningSpeed`, con la actual de título | cambia `speed` |
| Voz | Menú con «Automática» y `VoiceCatalog.label(for:)` de `state.voiceOptions(for: player.language)` | `state.setVoiceID(_:for: player.language)` |

Cada botón lleva su `.help` y `.accessibilityLabel` en español: «Oración
anterior», «Reproducir» / «Pausa», «Oración siguiente», «Repetir»,
«Velocidad» y «Voz».

- [ ] **Step 6: `AppState`**

- `listening.onAudibleChange = { [microphoneGate] in microphoneGate.set(closed: $0) }`.
- `windows` recibe `listeningContent` (`ListeningView(state: self)`) y
  `onListeningClose` (`listening.stop()`).
- El `didSet` de `voiceIDs` también hace `listening.voiceID = voiceIDs[listening.language]`.
- `listen(to:language:)` hace `listening.load(text:language:voiceID: voiceIDs[language])`,
  luego `windows.showListening()` y luego `listening.play(from: 0)`.
- El modo Voz crea `AudioCapture(preferredInputUID: inputDeviceUID, gate: microphoneGate)`.

- [ ] **Step 7: Hooks de depuración**

- `PARLA_LISTEN_TEXT="…"`: al arrancar, `state.listen(to:language: "en")`.
- `PARLA_LISTEN_MUTED=1`: `state.listening.outputVolume = 0`.

Documéntalos en `README.md`, en la sección de variables.

- [ ] **Step 8: Run tests and check in the real app**

Run: `make test-app` → PASS. Luego `make build` y lanza
`PARLA_STDERR_LOG=1 PARLA_API_KEY=sk-prueba PARLA_LISTEN_MUTED=1 PARLA_LISTEN_TEXT="Revenue grew by 12% this quarter. However, operating costs rose faster than expected."`.
Expected: en stderr salen las líneas `escucha:` (empieza y termina), y
`CGWindowListCopyWindowInfo` muestra una ventana «Escuchar» de Parla. Lo
visual lo confirma Edwin.

- [ ] **Step 9: Commit**

```bash
git add App/Listening/ListeningTextView.swift App/Listening/ListeningView.swift App/Windows/WindowCoordinator.swift App/AppState.swift App/DebugHooks.swift README.md AppTests/ListeningWindowTests.swift
git commit -m "feat: ventana Escuchar con texto seleccionable, resaltado y controles"
```

---

### Task 10: Entradas — 🔊 del panel e historial

**Files:**
- Create: `App/Listening/ListeningLanguage.swift`
- Modify: `App/AppState.swift` (`hear(_:)` de las dos clases de tarjeta; fuera `captureSpeaker`)
- Modify: `App/Studio/HistorySection.swift`, `App/Studio/StudioView.swift`
- Modify: `README.md` (uso)
- Test: `AppTests/ListeningLanguageTests.swift`

**Interfaces:**
- Consumes: `AppState.listen(to:language:)` (tarea 9), `VoiceCatalog.hasVoices(for:)` (tarea 5), `Speaker.language(of:)`, `StoredCard.plainEnglishText`, `CaptureCard.spokenText`.
- Produces:
  ```swift
  enum ListeningLanguage {
      /// El lado en inglés es inglés. Solo una captura de «entender» se detecta,
      /// y si su idioma no tiene voces, se lee en inglés.
      nonisolated static func language(origin: String, kind: String?, text: String,
                                       hasVoices: (String) -> Bool) -> String
  }
  // AppState
  func hear(_ card: CaptureCard)
  func hear(_ card: StoredCard)
  // HistorySection
  let onHear: (StoredCard) -> Void
  ```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func elLadoEnInglesSeLeeEnIngles() {
    #expect(ListeningLanguage.language(origin: "voice", kind: nil, text: "Pronto.", hasVoices: { _ in true }) == "en")
    #expect(ListeningLanguage.language(origin: "system", kind: nil, text: "Taxi!", hasVoices: { _ in true }) == "en")
    #expect(ListeningLanguage.language(origin: "screen", kind: "translate", text: "Bravo!", hasVoices: { _ in true }) == "en")
}
@Test func unaCapturaDeEntenderDetectaSuIdioma() {
    #expect(ListeningLanguage.language(origin: "screen", kind: "understand",
                                       text: "Je suis désolée, je ne pourrai pas venir ce soir.",
                                       hasVoices: { _ in true }) == "fr")
}
@Test func sinVocesParaElIdiomaDetectadoSeLeeEnIngles() {
    #expect(ListeningLanguage.language(origin: "screen", kind: "understand",
                                       text: "Je suis désolée, je ne pourrai pas venir ce soir.",
                                       hasVoices: { $0 == "en" }) == "en")
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `make test-app`
Expected: FAIL

- [ ] **Step 3: Implement**

- `ListeningLanguage.language(...)`.
- `hear(_ card: CaptureCard)` hace `listen(to: card.spokenText, language: ListeningLanguage.language(origin: "screen", kind: card.kind.rawValue, text: card.spokenText, hasVoices: VoiceCatalog.hasVoices))`.
- `hear(_ card: StoredCard)` hace lo mismo con `card.plainEnglishText`,
  `card.origin` y `card.kind`.
- Quita `captureSpeaker`.
- `HistorySection` recibe `onHear`: `StudioView` le pasa `{ state.hear($0) }`.
  En el menú contextual va «Escuchar» encima de «Copiar el inglés».

- [ ] **Step 4: README**

En «Uso», una sección «Escuchar»:
- 🔊 abre la ventana;
- un clic empieza a leer desde esa oración;
- seleccionar lee solo la selección;
- ⏮/⏭ y ←/→ van por oraciones, espacio pausa;
- 🔁 repite;
- velocidad de 0.5× a 2×;
- la voz se elige en Ajustes › Voz;
- también se abre desde el historial (clic derecho › Escuchar).

- [ ] **Step 5: Run everything**

Run: `make test` y `make test-app`
Expected: PASS

- [ ] **Step 6: Prueba con Edwin delante**

Con `make install` (fuera del sandbox de Bash, ver la memoria sobre
`make install`; comprueba la fecha de `/Applications/Parla.app/Contents/MacOS/Parla`),
pídele a Edwin que compruebe:
1. Una captura larga → 🔊: suena con Zoe y la palabra resaltada va con el audio.
2. Clic en una oración: empieza ahí. Doble clic en una palabra: suena solo
   esa palabra, sin oír antes el principio de la oración.
3. ⏭, ⏮ (dos veces seguidas), espacio, ← y →.
4. Seleccionar una frase con 🔁: se repite con una pausa corta entre vueltas.
5. Cambiar la velocidad y la voz mientras suena, y en pausa.
6. Historial › clic derecho › Escuchar en una fila de voz y en una de subtítulos.
7. Modo Voz encendido, por altavoces, con 🔁: no salen tarjetas nuevas.
8. Subtítulos con la voz de español elegida.

- [ ] **Step 7: Commit**

```bash
git add App/Listening/ListeningLanguage.swift App/AppState.swift App/Studio/HistorySection.swift App/Studio/StudioView.swift README.md AppTests/ListeningLanguageTests.swift
git commit -m "feat: Escuchar abre la ventana desde el panel y el historial"
```
