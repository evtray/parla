# Consultar lo seleccionado — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ⌃⌥E toma lo seleccionado en cualquier app, busca la oración de alrededor y abre en el panel una tarjeta que lo explica (palabra en su contexto, verbo, patrón u oración) con un botón para guardarlo en «Para estudiar».

**Architecture:** La lectura de la selección vive en la app (`App/Lookup/`): Accesibilidad primero, ⌘C simulado con el portapapeles devuelto después, y la oración buscada en la pantalla con Vision cuando la app no da contexto. Lo que no toca el sistema vive en Core y se prueba sin Xcode: la oración alrededor de un rango o de unas líneas leídas, el filtro de la selección, el prompt, el esquema JSON y la tarjeta. La tarjeta nueva comparte panel y plegado con las capturas; lo guardado va a dos modelos SwiftData compatibles con CloudKit y a una sección nueva de Estudio.

**Tech Stack:** Swift 6, SwiftUI, AppKit, ApplicationServices (AXUIElement, CGEvent), ScreenCaptureKit, Vision, NaturalLanguage, SwiftData, Swift Testing, KeyboardShortcuts, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-10-consultar-seleccion-design.md`

## Global Constraints

- macOS 26.4 o posterior; la app sigue con App Sandbox (`App/Parla.entitlements`), salvo que la comprobación de la Tarea 2 obligue al plan B.
- Comentarios, textos de la interfaz, nombres de tests y mensajes de commit en español, como el resto del proyecto.
- El panel nunca toma el foco (`FloatingPanel.canBecomeKey == false`): nada de esta función puede cambiarlo.
- El portapapeles del usuario queda como estaba después de cada consulta, con todos sus tipos.
- El texto seleccionado y la oración no van al log del sistema (como el texto de las capturas, `AppState.sendCapture`); en el log, solo el camino usado y longitudes.
- El atajo por defecto es ⌃⌥E y se declara con `initial:` (como `.captureScreen`), cambiable en Ajustes.
- Los modelos SwiftData nuevos son compatibles con CloudKit: sin `@Attribute(.unique)`, todos los atributos con valor por defecto, relaciones opcionales con inversa.
- Glosas en español; nota de patrón de 40 palabras como mucho; aviso de 25 como mucho; selección de 600 caracteres como mucho (spec 4.3 y 4.6).
- Core: `make test`. App: `make test-app`; un test suelto de la app: `xcodebuild -project Parla.xcodeproj -scheme Parla -destination 'platform=macOS' test "-only-testing:ParlaTests/<nombre>()"` (con los paréntesis, y `make generate` antes si hay archivos nuevos). Un test suelto de Core: `cd Core && swift test --filter <nombre>`.
- Pruebas visuales: el truco de `ImageRenderer` que imprime el PNG en base64 (memoria `render-swiftui-to-png`), en un test desechable que no se commitea.

## Review Focus

1. **Un portapapeles con contenido que no es texto** (una imagen o un archivo copiados) tiene que quedar idéntico después del camino ⌘C, también cuando la app ignora el ⌘C y no llega nada. → test en la Tarea 1.
2. **La selección que sale dos veces en la pantalla, la que cae partida entre dos líneas leídas, y el puntero lejos** (selección hecha con el teclado): gana la aparición más cercana al puntero; si no aparece, no hay contexto, nunca una oración de otra parte. → tests en la Tarea 2.
3. **Pulsar ⌃⌥E dos veces seguidas**, o mientras otra lectura está en curso: una sola lectura a la vez, sin dos ⌘C cruzados que dejen el portapapeles cambiado. → test en la Tarea 4.
4. **Selecciones raras**: solo espacios, un carácter, código, español mezclado («the deadline es mañana»), español claro de tres palabras o más. Vacía y español claro no llaman a la API; lo demás sí y Claude decide (`skip`). → tests en la Tarea 3.
5. **Respuestas de Claude incoherentes**: `inTranslation` que no está en la traducción, `savedSense` fuera de rango, `word` sin `meaning`, verbo sin sus cinco formas. Sin cuelgues: no se resalta, se guarda como nueva, se enseña lo que haya. → tests en las Tareas 3 y 6.

---

### Tarea 1: Leer la selección (Accesibilidad y ⌘C) y enseñarla en una sonda

**Files:**
- Create: `App/Lookup/SelectionReader.swift`, `App/Lookup/AccessibilitySelection.swift`, `App/Lookup/PasteboardCopy.swift`
- Create: `Core/Sources/ParlaCore/SentenceContext.swift`
- Modify: `App/Shortcuts.swift`, `App/ParlaApp.swift`, `App/AppState.swift`, `App/UI/PanelView.swift`
- Test: `AppTests/SelectionReaderTests.swift`, `AppTests/PasteboardCopyTests.swift`, `Core/Tests/ParlaCoreTests/SentenceContextTests.swift`

**Interfaces:**
- Produces:
  - `struct SelectedText: Equatable, Sendable { var text: String; var context: String?; var appName: String?; var path: SelectionPath }`, con `enum SelectionPath: String, Sendable { case accessibility, copy }`.
  - `enum SelectionOutcome: Equatable, Sendable { case text(SelectedText), nothing, noPermission }`.
  - `struct SelectionReader: Sendable` con los cierres `isTrusted: @Sendable () -> Bool`, `askForTrust: @Sendable () -> Void`, `accessibility: @Sendable () async -> SelectedText?`, `copy: @Sendable () async -> SelectedText?`, `screenContext: @Sendable (String) async -> String?`, `func read() async -> SelectionOutcome` y `static let live`.
  - `protocol PasteboardAccess: AnyObject { var changeCount: Int { get }; func snapshot() -> [[String: Data]]; func restore(_ items: [[String: Data]]); func string() -> String? }` (las claves son `NSPasteboard.PasteboardType.rawValue`) y `enum PasteboardCopy { static func copySelection(from pasteboard: any PasteboardAccess, sendCopy: () -> Void, timeout: Duration = .milliseconds(350)) async -> String? }`.
  - Core: `public enum SentenceContext { public static let maxLength = 300; public static func sentence(in text: String, around range: Range<String.Index>) -> String? }`.
  - `KeyboardShortcuts.Name.lookUpSelection` (⌃⌥E) y `AppState.lookUpSelection()`.

- [ ] **Step 1: Tests de Core que fallan** en `SentenceContextTests.swift`:
  - `laOracionQueContieneLaSeleccion`: en «We got your email. We will get back to you soon. Thanks!» con el rango de «get back», devuelve «We will get back to you soon.».
  - `sinMasTextoQueLaSeleccionNoHayContexto`: texto «went» con su rango entero → `nil`.
  - `unaOracionLargaSeRecortaAlrededorDeLaSeleccion`: un texto de 900 caracteres sin puntos con la selección en el medio → resultado de `maxLength` caracteres o menos, que contiene la selección y no empieza ni acaba a mitad de palabra.
- [ ] **Step 2:** `cd Core && swift test --filter SentenceContextTests` → falla: `SentenceContext` no existe.
- [ ] **Step 3:** Implementar `SentenceContext.sentence(in:around:)` con `NLTokenizer(unit: .sentence)` e idioma inglés; recorte por espacios cuando pasa de `maxLength`.
- [ ] **Step 4:** El mismo filtro pasa.
- [ ] **Step 5: Tests de la app que fallan.** En `PasteboardCopyTests.swift`, con un `FakePasteboard` que guarda ítems y cuenta cambios:
  - `devuelveLoCopiadoYRestauraElPortapapeles`: había un PNG (`"public.png"`) y un texto; `sendCopy` escribe «went» → devuelve «went» y el falso vuelve a tener exactamente el PNG y el texto de antes.
  - `siNoLlegaNadaDevuelveNilYNoTocaElPortapapeles`: `sendCopy` no hace nada → `nil`, mismos ítems, y la espera no pasa de `timeout` más un margen.
  En `SelectionReaderTests.swift`, con cierres de prueba:
  - `sinPermisoLoPideYNoLee`: `isTrusted` falso → `.noPermission`, `askForTrust` llamado una vez, `accessibility` y `copy` no llamados.
  - `siAccesibilidadDaTextoNoCopia`: `accessibility` da texto con contexto → `.text` con ese contexto, `copy` y `screenContext` no llamados.
  - `sinTextoPorAccesibilidadCopia`: `accessibility` → `nil`, `copy` → «went» → `.text` con `path == .copy`.
  - `sinContextoLoBuscaEnLaPantalla`: texto sin contexto y `screenContext` devuelve una oración → el resultado la lleva.
  - `sinNadaSeleccionadoEsNothing`: los dos caminos devuelven `nil` o solo espacios → `.nothing`.
- [ ] **Step 6:** `make generate` y correr los dos archivos → fallan: los tipos no existen.
- [ ] **Step 7: Implementar.**
  - `SelectionReader.read()` en el orden de los tests.
  - `PasteboardCopy`: foto, `sendCopy()`, sondeo de `changeCount` cada 20 ms hasta `timeout`, lectura, y `restore` si `changeCount` cambió. `NSPasteboard` se adapta a `PasteboardAccess` con una extensión.
  - `AccessibilitySelection.read() -> SelectedText?`: app de delante con `NSWorkspace.shared.frontmostApplication`; `AXManualAccessibility = true` en el elemento de la app (sin comprobar el error); elemento con foco; `kAXSelectedTextAttribute`; si hay `kAXValueAttribute` y `kAXSelectedTextRangeAttribute`, contexto con `SentenceContext.sentence(in:around:)`; si no, `AXSelectedTextMarkerRange` → `AXParagraphTextMarkerRangeForTextMarker` del inicio → `AXStringForTextMarkerRange`, y la oración dentro de ese párrafo. Cualquier error de AX es «sin contexto» o «sin texto», nunca un fallo.
  - ⌘C: dos `CGEvent` de teclado (tecla `kVK_ANSI_C`, `flags = .maskCommand`) a `.cghidEventTap`.
  - `SelectionReader.live`: `isTrusted` = `AXIsProcessTrusted()`, `askForTrust` = `AXIsProcessTrustedWithOptions` con el aviso; `screenContext` devuelve `nil` hasta la Tarea 2.
  - Atajo `.lookUpSelection` con `initial: .init(.e, modifiers: [.control, .option])` y `onKeyUp` en `ParlaApp`.
  - **Sonda provisional:** `AppState.lookUpSelection()` lee y deja en `var selectionProbe: String?` una línea como «Orca · copia · 4 letras · contexto: no», que `PanelView` enseña en gris con su ✕. Sin texto seleccionado, «No veo texto seleccionado». Sin permiso, el texto y un botón que abre `x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility`. La Tarea 4 sustituye la sonda por la tarjeta.
- [ ] **Step 8:** Los tests nuevos pasan; luego `make test` y `make test-app` enteros en verde.
- [ ] **Step 9: Commit:** `feat: ⌃⌥E lee lo seleccionado por Accesibilidad o copiándolo`.

### Tarea 2: La oración en la pantalla, y comprobación con Edwin

**Files:**
- Modify: `Core/Sources/ParlaCore/TextReader.swift`, `Core/Sources/ParlaCore/SentenceContext.swift`, `App/Lookup/SelectionReader.swift`
- Create: `App/Lookup/ScreenContextReader.swift`
- Test: `Core/Tests/ParlaCoreTests/SentenceContextTests.swift`, `AppTests/ScreenContextReaderTests.swift`

**Interfaces:**
- Consumes: `SentenceContext.sentence(in:around:)` y `SelectionReader` (Tarea 1); `ScreenCapturer.live.grab(_:)` devuelve el PNG de un rectángulo global de AppKit sin las ventanas de Parla.
- Produces:
  - Core: `public struct ReadLine: Sendable, Equatable { public let text: String; public let box: CGRect }` (caja normalizada de Vision, origen abajo a la izquierda); `TextReader.lines(_ image: CGImage) async throws -> [ReadLine]` (`read(_:)` pasa a usarla); `SentenceContext.sentence(containing selection: String, in lines: [ReadLine], near pointer: CGPoint) -> String?`, con `pointer` en el mismo espacio normalizado.
  - App: `enum ScreenContextReader { static let size = CGSize(width: 900, height: 260); static func region(around pointer: CGPoint, in screen: CGRect) -> CGRect; static func normalized(_ pointer: CGPoint, in region: CGRect) -> CGPoint; static func context(for selection: String) async -> String? }`.

- [ ] **Step 1: Tests de Core que fallan**, con líneas hechas a mano (altura 0,05, margen izquierdo 0,1):
  - `laSeleccionEnUnaLineaDaSuOracion`: tres líneas de un párrafo de terminal en que la oración ocupa dos de ellas → la oración entera, unida con espacios.
  - `laSeleccionPartidaEntreDosLineasSeEncuentra`: «get back» con «get» al final de una línea y «back» al principio de la siguiente → la oración.
  - `dosAparicionesGanaLaMasCercanaAlPuntero`: «issue» en un párrafo de arriba y en otro de abajo, puntero abajo → la oración de abajo.
  - `unHuecoGrandeSeparaParrafos`: un hueco vertical de tres alturas de línea no se cruza al unir líneas.
  - `siNoApareceNoHayContexto` → `nil`.
  - `sinDistinguirMayusculasNiEspacios`: selección «Get  back» contra «get back».
- [ ] **Step 2:** `cd Core && swift test --filter SentenceContextTests` → fallan los nuevos.
- [ ] **Step 3: Implementar.**
  - `TextReader.lines`: el `RecognizeTextRequest` de `read`, sin unir.
  - `sentence(containing:in:near:)`: normalizar (minúsculas, espacios colapsados); buscar en cada línea y en cada par de líneas consecutivas unidas; entre las apariciones, la de centro más cercano al puntero; ampliar el bloque arriba y abajo mientras el hueco vertical entre líneas sea menor que 1,5 alturas de línea y el margen izquierdo no difiera en más de 0,03; unir y llamar a `sentence(in:around:)`.
- [ ] **Step 4:** Pasan.
- [ ] **Step 5: Tests de la app que fallan** en `ScreenContextReaderTests.swift`:
  - `elRecuadroSeCentraEnElPuntero` y `elRecuadroNoSaleDeLaPantalla` (puntero en una esquina → recuadro dentro de `screen` y del tamaño `size`, o menor si la pantalla es menor).
  - `elPunteroSeNormalizaDentroDelRecuadro`: puntero en el centro → (0,5, 0,5).
- [ ] **Step 6:** Fallan. **Step 7:** implementar; `context(for:)` devuelve `nil` sin `CGPreflightScreenCaptureAccess()`, captura con `ScreenCapturer.live.grab`, decodifica con `CGImageSourceCreateWithData`, lee con `TextReader.lines` y llama a Core. `SelectionReader.live.screenContext` pasa a usarla, y la sonda dice «contexto: pantalla» cuando sale de ahí.
- [ ] **Step 8:** `make test` y `make test-app` en verde.
- [ ] **Step 9: Commit:** `feat: la consulta busca en la pantalla la oración de lo seleccionado`.
- [ ] **Step 10: Comprobación con Edwin (parada obligatoria).** `make install` sin sandbox de la terminal y comprobar la fecha del binario (memoria `make-install-sandbox`). Pedirle que dé el permiso de Accesibilidad y que, en **Orca, la app de Claude, Chrome y Safari**, seleccione una palabra dentro de una oración, pulse ⌃⌥E y diga qué dice la sonda. Anotar en el ledger, por app, el camino y si hubo contexto. Después, regla de la spec 4.1: si funciona Accesibilidad, se queda; si solo funciona la copia, se copia siempre; si no funciona ninguna, plan B: `copy` lee el portapapeles tal cual (Edwin copia antes del atajo), sin enviar ⌘C ni restaurar. Cada decisión va al ledger como `Ruling:`.

### Tarea 3: La consulta en Core (filtro, tarjeta, prompt, petición)

**Files:**
- Create: `Core/Sources/ParlaCore/Lookup.swift`, `Core/Sources/ParlaCore/LookupGate.swift`, `Core/Sources/ParlaCore/LookupSystemPrompt.swift`
- Modify: `Core/Sources/ParlaCore/ClaudeRequestBuilder.swift`, `Core/Sources/ParlaCore/ClaudeExplainer.swift`
- Test: `Core/Tests/ParlaCoreTests/LookupGateTests.swift`, `LookupCardTests.swift`, `LookupRequestTests.swift`, `LookupExplainerTests.swift`

**Interfaces:**
- Produces:
  - `public struct SavedSense: Sendable, Equatable { public let id: UUID; public let lemma: String; public let meaning: String }`.
  - `public struct LookupQuery: Sendable, Equatable, Identifiable { id: UUID; selection: String; context: String?; appName: String?; askedAt: Date; savedSenses: [SavedSense] }`, con `init` que da valores por defecto a `id`, `askedAt` y `savedSenses`.
  - `public enum LookupKind: String, Sendable, Codable, CaseIterable { case word, verb, pattern, sentence, skip }`.
  - `public struct LookupVerb: Sendable, Codable, Equatable, Hashable { base, spanish, tense, spanishTense: String; forms: [String]; irregular: Bool }`, `public struct LookupPart: Sendable, Codable, Equatable, Hashable { english, spanish: String }`, `public struct LookupPattern: Sendable, Codable, Equatable { formula, note: String }`.
  - `public struct LookupCard: Sendable, Codable, Equatable { kind: LookupKind; unit, lemma, meaning: String; meanings: [String]; sentenceTranslation, inTranslation: String; verbs: [LookupVerb]; pattern: LookupPattern; parts: [LookupPart]; warning, level: String; savedSense: Int }`. Lo ausente va como `""`, `[]` o `savedSense == -1`: el esquema estricto exige todos los campos. `public var translationHighlight: Range<String.Index>?` (rango de `inTranslation` dentro de `sentenceTranslation`, sin distinguir mayúsculas ni tildes; `nil` si alguno está vacío o no aparece). `public func matchedSense(in query: LookupQuery) -> SavedSense?` (`nil` fuera de rango).
  - `public enum LookupGate { public static let maxCharacters = 600; public enum Verdict: Equatable { case ok(String), empty, tooLong, spanish }; public static func check(_ selection: String) -> Verdict }`.
  - `public enum LookupSystemPrompt { public static let text: String }`.
  - `ClaudeRequestBuilder.makeLookupRequest(for query: LookupQuery, apiKey: String) throws -> URLRequest` y `static func lookupContent(_ query: LookupQuery) -> String`.
  - `public protocol SelectionExplainer: Sendable { func explainSelection(_ query: LookupQuery) async throws -> LookupCard }`, implementado por `ClaudeExplainer`.

- [ ] **Step 1: Tests que fallan.**
  - `LookupGateTests`: `soloEspaciosEsVacio`; `seRecortanLosEspaciosDeAlrededor` (`.ok("went")`); `masDe600LetrasEsDemasiado`; `espanolClaroNoSeManda` («Quedamos mañana a las diez» → `.spanish`); `unaPalabraSueltaSiempreVa` («actual», «once» → `.ok`); `elEspanolMezcladoVa` («the deadline es mañana» → `.ok`). El español se detecta con `NLLanguageRecognizer` limitado a inglés y español, solo a partir de tres palabras y con probabilidad de español de 0,8 o más.
  - `LookupCardTests`: decodificar un JSON de cada caso (`word` con contexto, `word` sin contexto con tres `meanings`, `verb` con cinco formas, `pattern`, `sentence` con `parts` y dos verbos, `skip`); `seResaltaElTrozoDeLaTraduccion` («Te responderemos pronto.» / «te responderemos»); `sinTildesNiMayusculasTambienSeResalta`; `siElTrozoNoEstaNoSeResalta` → `nil`; `unSentidoGuardadoFueraDeRangoEsNinguno` (`savedSense` 5 con dos candidatas → `nil`; −1 → `nil`).
  - `LookupRequestTests`: el `system` es `LookupSystemPrompt.text`; el esquema exige todas las claves de `LookupCard` con `additionalProperties: false` y el `enum` de `kind` en el orden de `LookupKind`; `lookupContent` lleva la selección, la oración o la línea «Sin oración: no se ve el contexto.», y las guardadas numeradas desde 0 (`0. go — ir`), o nada si no hay.
  - Prompt (en `LookupRequestTests`): `elPromptPideLaAcepcionDelContexto`, `elPromptPrefiereElBloqueALaPalabra`, `elPromptLimitaLaNotaA40Palabras`, `elPromptPideLosTiemposEnEspanol`, `elPromptExplicaSavedSense`; cada uno busca su frase clave en el texto.
  - `LookupExplainerTests`, con `FakeStreamer` y `sseLines(forJSON:)` (ver `CaptureExplainerTests.swift`): devuelve la tarjeta; un 429 es `.rateLimited`; un JSON cortado es `.malformedResponse`; sin clave, `.missingAPIKey`.
- [ ] **Step 2:** `make test` → fallan por tipos que no existen.
- [ ] **Step 3: Implementar.**
  - Los tipos, con `CodingKeys` en el orden del esquema.
  - El esquema en `ClaudeRequestBuilder`, junto a `captureSchema`.
  - `makeLookupRequest` con `payload(system: LookupSystemPrompt.text, content: Self.lookupContent(query), schema: lookupSchema, maxTokens: lookupMaxTokens)`, con `lookupMaxTokens = 1500`.
  - El prompt, en español, como `CaptureSystemPrompt`. Dice:
    - El caso (`word`, `verb`, `pattern`, `sentence`, `skip` para código o texto sin lenguaje).
    - Si la selección es parte de un bloque mayor, `unit` es el bloque.
    - `lemma` es la forma base.
    - `meaning` es la glosa en español de 1 a 6 palabras de la acepción de esta oración; sin oración, `meaning` vacío y hasta 3 `meanings`.
    - `inTranslation` se copia literal de `sentenceTranslation`.
    - Tiempos con su nombre en español y su equivalente.
    - Las cinco formas en orden base, -s, pasado, participio, -ing.
    - Nota de 40 palabras como mucho con regla, ejemplo de la oración y contraste con el español.
    - Aviso de 25 como mucho.
    - `level` del MCER.
    - `savedSense` es el número de la guardada con la misma acepción, o −1.
    - Un ejemplo por caso.
- [ ] **Step 4:** `make test` entero en verde.
- [ ] **Step 5: Commit:** `feat: la consulta tiene su prompt, su esquema y su tarjeta en Core`.

### Tarea 4: La consulta en el panel (estado, envío, plegado)

**Files:**
- Modify: `App/CardPresentation.swift`, `App/AppState.swift`, `App/UI/PanelView.swift`, `App/DebugHooks.swift`
- Test: `AppTests/CaptureFoldingTests.swift`, `AppTests/LookupFlowTests.swift`

**Interfaces:**
- Consumes: `SelectionReader`, `SelectionOutcome` (Tarea 1); `LookupGate`, `LookupQuery`, `LookupCard`, `SelectionExplainer` (Tarea 3).
- Produces:
  - `CardOrigin.lookup(LookupQuery)`, `CardState.readyLookup(LookupCard)`, `CardPresentation.init(lookup:state:)`, `var lookup: LookupQuery?`, `var folds: Bool` (captura o consulta), y `foldedPreview` para consultas: `unit — meaning`, la selección mientras espera, «No hay nada que explicar aquí.» en `skip`.
  - `AppState.present(_ presentation: CardPresentation)`, que sustituye a `present(capture:)`: abre la nueva y pliega todas las que pliegan.
  - `enum LookupNotice: Equatable { case noPermission, nothingSelected, tooLong, spanish }`, `var lookupNotice: LookupNotice?`, que sustituye a `selectionProbe`.
  - `AppState.lookUpSelection()` (⌃⌥E), `AppState.lookUp(_ text: String, context: String?, appName: String?)` (la tarjeta y el gancho), y `retry` para consultas.
  - `AppState` recibe `selectionReader: SelectionReader = .live` y una fábrica de `SelectionExplainer` inyectables, para los tests.

- [ ] **Step 1: Tests que fallan.**
  - En `CaptureFoldingTests`: `capturasYConsultasSePlieganJuntas` (una consulta nueva pliega la captura abierta, y al revés); `elTopeDeDiezCuentaCapturasYConsultas` (`mostRecent` con 7 capturas y 6 consultas → 10 plegables).
  - En `LookupFlowTests`, con un lector y un explicador falsos:
    - `unaSeleccionLlegaComoTarjetaAbierta`: el estado pasa de `.pending` a `.readyLookup`.
    - `sinPermisoAvisaYNoLlamaALaAPI`.
    - `sinSeleccionAvisa`.
    - `elEspanolAvisaYNoLlamaALaAPI`.
    - `dosAtajosSeguidosLeenUnaSolaVez`: dos `lookUpSelection()` sin esperar → el lector se llama una vez.
    - `unFalloDejaReintentar`.
    - `lookUpDesdeLaTarjetaNoLeeLaSeleccion`.
- [ ] **Step 2:** `make generate`; los dos archivos fallan.
- [ ] **Step 3: Implementar.**
  - `lookUpSelection()` comprueba la clave como `captureScreen()`.
  - Una bandera impide dos lecturas a la vez.
  - El veredicto `LookupGate` se traduce a `lookupNotice`.
  - `lookUp(...)` crea la tarjeta, la presenta y la envía con `sendLookup` (como `sendCapture`, registrando en el log solo el caso). Una consulta no va al Historial: `sendLookup` no llama a `CardStore`.
  - Los usos de `present(capture:)` (en `captureScreen()` y en `CaptureFoldingTests`) pasan a `present(_:)`.
  - `mostRecent` usa `folds` para el tope de 10.
  - `PanelView` pone `LookupCardView` en las consultas; hasta la Tarea 5, un `Text` con `foldedPreview`.
  - Los avisos de `lookupNotice` van en el panel como `captureError`, y el de permiso lleva su botón.
  - Gancho de Debug `PARLA_LOOKUP_TEXT` (y `PARLA_LOOKUP_CONTEXT`) en `DebugHooks.install` → `lookUp`.
  - Se quitan la sonda y `selectionProbe`.
- [ ] **Step 4:** `make test-app` entero en verde.
- [ ] **Step 5: Commit:** `feat: la consulta sale en el panel y se pliega con las capturas`.

### Tarea 5: La tarjeta de consulta

**Files:**
- Create: `App/UI/LookupCardView.swift`, `App/UI/FoldingCardHeader.swift`
- Modify: `App/UI/CaptureCardView.swift`, `App/UI/PanelView.swift`, `App/AppState.swift`
- Test: `AppTests/LookupCardTextTests.swift`

**Interfaces:**
- Consumes: `CardPresentation` con `.readyLookup` (Tarea 4); `LookupCard.translationHighlight` (Tarea 3); `ExpressionHighlight.ranges(of:in:)`; `FlowLayout`; `HeaderButton`; `Theme.accent`.
- Produces:
  - `struct FoldingCardHeader<Controls: View>: View` (chevrón, título, hora o vista previa plegada, controles solo abierta, ✕; toda la franja izquierda pliega), sacada de `CaptureCardView`, que pasa a usarla con el selector y 🔊 como controles.
  - `struct LookupCardView: View { let presentation: CardPresentation; let saveState: LookupSaveState; let onSave: (Int?) -> Void; let onLookUp: (String) -> Void; let onHear: (String) -> Void; let onRetry: () -> Void; let onDismiss: () -> Void }`.
  - `enum LookupSaveState: Equatable { case notSaved, saved, alreadySaved }`. `onSave(nil)` guarda la glosa principal, y `onSave(i)` la acepción `i` de `meanings`.
  - `enum LookupCardText` con las funciones puras que la vista usa:
    - `static func tense(_ verb: LookupVerb) -> String` («Pasado simple → «fue / iba»»).
    - `static func forms(_ verb: LookupVerb) -> String` (las formas unidas con « · »).
    - `static func words(in sentence: String) -> [String]` (las palabras pulsables, sin la puntuación de alrededor).
  - `AppState.say(_ text: String)`: lee la unidad con la voz inglesa elegida, sin abrir Escuchar.

- [ ] **Step 1: Tests que fallan** (`LookupCardTextTests`):
  - `elTiempoLlevaSuEquivalente`.
  - `lasFormasVanSeparadasPorPuntos`.
  - `sinCincoFormasSeEnsenanLasQueHay`: dos formas → dos.
  - `lasPalabrasPulsablesSinPuntuacion`: «I'll look into it, tomorrow.» → «I'll», «look», «into», «it», «tomorrow».
- [ ] **Step 2:** Fallan. **Step 3:** Implementar la vista según la spec 4.4.
  - **Cabecera:** el título «📖 Consulta»; plegada, `foldedPreview`.
  - **Pendiente:** la selección y un indicador.
  - **Fallo:** el mensaje y Reintentar.
  - **`skip`:** su frase.
  - **word, verb y pattern:** la unidad en serif, el nivel en una etiqueta y la glosa en `Theme.accent`.
    - Con contexto, la oración con la unidad subrayada y la traducción con `translationHighlight` resaltado.
    - Sin contexto, las `meanings` con su Guardar y la línea «Para el significado exacto, selecciona la oración entera».
    - Debajo, los verbos, el patrón, el aviso con ⚠ y el botón según `saveState` («Guardar», «Guardada», «Ya guardada · añadir este ejemplo»).
  - **sentence:**
    - Las palabras como botones en un `FlowLayout`.
    - Los `parts` como filas pulsables, cada una con `onLookUp`.
    - Los verbos y como mucho la nota del patrón.
  - 🔊 llama a `onHear(unit)`.
  - El `saveState` lo da `AppState` (en la Tarea 6); hasta entonces, `.notSaved`, y `onSave` no hace nada.
- [ ] **Step 4:** Los tests pasan.
- [ ] **Step 5: Revisión visual.** Un test desechable que pinta a 320 pt, en modo oscuro, una tarjeta de cada caso, una sin contexto, una pendiente y una plegada. Además, la cabecera de una captura abierta, para comprobar que sigue igual tras la extracción. Mirar los PNG y borrar el test.
- [ ] **Step 6:** `make test-app` entero en verde.
- [ ] **Step 7: Commit:** `feat: la tarjeta de consulta explica palabra, verbo, patrón u oración`.

### Tarea 6: Guardar, sin duplicar

**Files:**
- Create: `App/Store/StudyItem.swift`, `App/Store/StudyStore.swift`
- Modify: `App/Store/Persistence.swift`, `App/AppState.swift`, `App/CardPresentation.swift`
- Test: `AppTests/StudyStoreTests.swift`, `AppTests/LookupFlowTests.swift`

**Interfaces:**
- Consumes: `LookupCard`, `LookupQuery`, `SavedSense`, `LookupVerb`, `LookupPart` (Tarea 3); `LookupSaveState` y `onSave` (Tarea 5).
- Produces:
  - `@Model final class StudyItem`:
    - Atributos de texto: `id: UUID`, `unit`, `lemma`, `kind`, `meaning`, `level`, `warning`, `patternFormula`, `patternNote` (cadenas, `""` por defecto).
    - `verbs: [LookupVerb]` y `parts: [LookupPart]`.
    - `searchForms: [String]`: la unidad, la forma base y las formas de los verbos, en minúsculas.
    - `createdAt: Date`.
    - `@Relationship(deleteRule: .cascade, inverse: \StudyExample.item) var examples: [StudyExample]? = []`.
  - `@Model final class StudyExample { var sentence = ""; var translation = ""; var appName = ""; var addedAt = Date.now; var item: StudyItem? }`.
  - `@ModelActor actor StudyStore`:
    - `func candidates(for selection: String) -> [SavedSense]` (las guardadas cuyo `searchForms` contiene la selección en minúsculas, o cuya forma base está contenida en ella; como mucho 20, las más recientes primero).
    - `func save(_ card: LookupCard, query: LookupQuery, meaningIndex: Int?) -> UUID`.
    - `func addExample(to id: UUID, from card: LookupCard, query: LookupQuery)`.
    - `func delete(_ id: UUID)`.
  - `CardPresentation.savedItemID: UUID?`, `AppState.saveState(for:) -> LookupSaveState`, `AppState.save(_ presentation: CardPresentation, meaningIndex: Int?)`.

- [ ] **Step 1: Tests que fallan** (`StudyStoreTests`, contenedor en memoria con `Persistence.makeContainer`, como `NotebookStoreTests`):
  - `guardarCreaElItemConSuEjemplo`: la oración y la traducción van al primer ejemplo, y los verbos y las partes se guardan.
  - `unaOracionSeGuardaConSuTraduccionComoGlosa`: en `sentence`, `unit` es la oración y `meaning` es `sentenceTranslation`.
  - `sinContextoGuardaLaAcepcionElegidaSinEjemplo`: con `meaningIndex: 1` → `meaning == meanings[1]` y ningún ejemplo.
  - `lasFormasDelVerboEncuentranLaGuardada`: guardada «go» con sus formas → `candidates(for: "went")` la trae.
  - `elBloqueEncuentraSuFormaBase`: guardada «get back to» → `candidates(for: "get back to you")` la trae.
  - `anadirEjemploNoCreaOtroItem`.
  - `borrarSeLlevaLosEjemplos`.
  En `LookupFlowTests`:
  - `laConsultaMandaLasGuardadasParecidas`: la `LookupQuery` enviada lleva las `candidates`.
  - `unSentidoYaGuardadoOfreceAnadirEjemplo`: `savedSense` válido → `.alreadySaved`, y `save` añade un ejemplo en vez de crear un ítem.
  - `unSentidoFueraDeRangoSeGuardaComoNuevo`.
  - `guardarDosVecesNoDuplica`: el segundo `save` sobre la misma tarjeta no crea otro ítem.
- [ ] **Step 2:** Fallan. **Step 3: Implementar.**
  - Añadir los dos modelos a `Persistence.makeContainer`.
  - `sendLookup` pide las candidatas antes de construir la `LookupQuery`.
  - `save` decide entre ítem nuevo y ejemplo con `matchedSense(in:)` y apunta `savedItemID`.
  - El panel pasa `saveState` y `onSave` a la tarjeta.
- [ ] **Step 4:** `make test-app` entero en verde, incluidos `StoredCardMigrationTests` y `PersistenceHostTests`: abrir una base existente con los modelos nuevos no puede fallar.
- [ ] **Step 5: Commit:** `feat: guardar una consulta en Para estudiar sin duplicarla`.

### Tarea 7: «Para estudiar» en Estudio, el atajo en Ajustes y el README

**Files:**
- Create: `App/Studio/StudySection.swift`
- Modify: `App/Studio/StudioRouter.swift`, `App/Studio/StudioView.swift`, `App/Studio/SettingsSection.swift`, `README.md`
- Test: `AppTests/StudioRouterTests.swift`, `AppTests/StudySectionTests.swift`

**Interfaces:**
- Consumes: `StudyItem`, `StudyExample`, `StudyStore` (Tarea 6); `AppState.say(_:)` (Tarea 5); `ExpressionHighlight.ranges(of:in:)`.
- Produces:
  - `StudioSection.study`: título «Para estudiar» y símbolo `bookmark`, entre Historial y Cuadernos.
  - `struct StudySection: View`, con `@Query` de `StudyItem` por `createdAt` descendente.
  - `enum StudyRowText { static func highlighted(_ item: StudyItem) -> AttributedString }`: la oración del primer ejemplo con la unidad subrayada; sin ejemplo, la unidad sola.

- [ ] **Step 1: Tests que fallan.**
  - `laSeccionParaEstudiarVaEntreHistorialYCuadernos` (orden de `allCases`).
  - `laFilaSubrayaLaUnidadEnSuOracion`.
  - `sinEjemploLaFilaEsLaUnidad`.
- [ ] **Step 2:** Fallan. **Step 3: Implementar.**
  - **Lista:** cada fila lleva la unidad en serif, la glosa, la oración resaltada, el nivel y cuántos ejemplos tiene si son más de uno. El menú contextual tiene Escuchar (`say`) y Borrar (`StudyStore.delete`). Sin ítems, «Todavía no has guardado nada. Selecciona una palabra en cualquier app y pulsa ⌃⌥E.».
  - **Ajustes:** el grabador «Consultar la selección:» para `.lookUpSelection`, junto a los demás.
  - **README:** una sección «Consultar lo seleccionado» en Uso, con el atajo, de dónde sale la oración, los cuatro casos, Guardar y Para estudiar, y el permiso de Accesibilidad. Además, la línea de privacidad en «Cómo funciona»: qué se manda y que el recuadro de la pantalla no sale del Mac.
- [ ] **Step 4:** `make test` y `make test-app` enteros en verde.
- [ ] **Step 5: Commit:** `feat: la lista Para estudiar en Estudio y el atajo en Ajustes`.
- [ ] **Step 6: Comprobación final con Edwin.** `make install` sin sandbox de la terminal y comprobar la fecha del binario. Pedirle que consulte, en Orca, una palabra con varios significados, un verbo irregular y una oración, que pulse una palabra dentro de la tarjeta de la oración, que guarde dos veces la misma acepción y que lo vea en Para estudiar. Anotar lo que diga en el ledger.
