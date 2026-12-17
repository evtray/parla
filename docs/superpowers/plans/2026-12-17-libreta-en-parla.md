# La libreta en Parla — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La libreta de Tilde (escribir en español, Claude marca con pista, arreglar, ver el porqué) funciona dentro de Parla, abierta desde una casilla del menú emergente o con ⌃⌥⌘T.

**Architecture:** La lógica pura de Tilde (`~/Work/Free/language/Core/Sources/TildeCore`) se copia a `ParlaCore` con sus tests, adaptada a los modelos de Parla y sin gasto. En la app, un dueño `Libreta` (como `ListeningPlayer` o `WindowCoordinator`) reúne la ventana, el modelo de la nota, el almacén y el diccionario; `AppState` lo crea y el menú emergente, el atajo y Estudio hablan con él. Los datos van al contenedor único de Parla, listos para CloudKit.

**Tech Stack:** Swift 6 (concurrencia estricta), SwiftUI + AppKit (NSTextView TextKit 1), SwiftData, Swift Testing, XcodeGen, KeyboardShortcuts, API de Anthropic sin *streaming*.

**Spec:** `docs/superpowers/specs/2026-12-17-libreta-en-parla-design.md`, que se apoya en `docs/superpowers/specs/2026-12-16-tilde-libreta-design.md` (comportamiento de la libreta).

**Código de origen:** Tilde en `~/Work/Free/language` (rama `main`, HEAD `b209a09`). «Copiar de Tilde» en este plan significa: copiar el archivo, cambiar `import TildeCore` por `import ParlaCore` y hacer solo los cambios que el paso dice.

## Global Constraints

- macOS 26.4; Swift 6 con concurrencia estricta; sandbox sin permisos nuevos.
- Rama `feat/libreta`, worktree `.claude/worktrees/libreta`. No se tocan `feat/sync-icloud` ni otras ramas. Nada se sube.
- La única excepción fuera de Parla: los cuatro colores de las marcas en `~/Work/Free/tema`, en un commit propio allí.
- El texto de la libreta nunca va a `Log` ni a stderr; solo a la base.
- Modelos de SwiftData listos para CloudKit: todo atributo con valor por defecto, sin `@Attribute(.unique)`, relaciones a muchos opcionales y con inversa (aquí no hay: el error apunta a su nota por `noteID`).
- Clave: `KeychainStore.shared.apiKey` de Parla. Modelo: `Preferences.shared.model`, leído al pulsar «Revisar».
- Sin tope ni registro de gasto.
- Textos de la interfaz en español, como el resto de Parla; estilo de Parla (`Color.theme`, `.box()`, `.primary`, `.outline`, `IconButton`).
- Comandos: `make test` (Core; hoy 209 tests) y `make test-app` (app). Ambos en verde al cerrar cada tarea.

## Review Focus

1. **Una base de Parla que ya existe** abre con los modelos nuevos y conserva sus tarjetas y cuadernos. Prueba en la Tarea 3.
2. **Los modelos de Parla que Tilde no tenía** (Opus 5, Fable 5.1) dan una petición válida: con `fallbacks` y su cabecera; Haiku, sin ellos. Prueba en la Tarea 2.
3. **Esc y los atajos de edición** solo actúan donde deben: Esc solo en la ventana de la libreta (no en la selección de Captura ni en Estudio); ⌘C/⌘V/⌘A/⌘Z llegan al campo de la clave de Ajustes y al editor de cuadernos sin pegar dos veces. Comprobación a mano en la Tarea 7; la regla de Esc, en la Tarea 5.
4. **«Borrar las notas de la libreta»** no toca tarjetas ni cuadernos. Prueba en la Tarea 3.
5. **Sin clave**, «Revisar» no se cuelga ni manda nada: dice que falta la clave y ofrece abrir Ajustes. Prueba en la Tarea 4.

---

### Tarea 1: Los cuatro colores de las marcas

**Files:**
- Modify: `~/Work/Free/tema/tema.json` (array `fichas`, al final)
- Modify: `~/Work/Free/tema/pruebas/test_valores.py` (`NOMBRES` y el nombre `test_lee_las_18_fichas_en_orden` → `_22_`)
- Regenerate: `~/Work/Free/tema/salida/`, `~/Work/Free/tema/galeria/` con `python3 tema.py construir`
- Modify: `Core/Sources/ParlaCore/ThemeTokens.swift`
- Test: `Core/Tests/ParlaCoreTests/ThemeTokensTests.swift`

**Interfaces:**
- Produces: `ThemeToken.marcaDesliz`, `.marcaOrtografia`, `.marcaPuntuacion`, `.marcaRedaccion`.

Valores (comprobados: todos llegan a AA contra `fondo` y `tarjeta` en los dos modos):

| nombre | css | oscuro | claro | uso |
|---|---|---|---|---|
| marcaDesliz | marca-desliz | #FFA94D | #B54708 | Libreta: desliz de teclado |
| marcaOrtografia | marca-ortografia | #FF6B6B | #D92D20 | Libreta: ortografía |
| marcaPuntuacion | marca-puntuacion | #6CB4FF | #1D64D8 | Libreta: puntuación |
| marcaRedaccion | marca-redaccion | #C49BFF | #7A3FC9 | Libreta: redacción |

- [ ] **Paso 1: Test que falla en Parla**

En `ThemeTokensTests.swift`:

```swift
@Test(arguments: [ThemeToken.marcaDesliz, .marcaOrtografia, .marcaPuntuacion, .marcaRedaccion])
func lasMarcasSeLeenEnLasSuperficies(_ token: ThemeToken) {
    for mode in [ColorMode.dark, .light] {
        for fondo in [ThemeToken.fondo, .tarjeta] {
            #expect(ThemeContrast.ratio(token.hex(mode), fondo.hex(mode)) >= 4.5, "\(token) \(mode) \(fondo)")
        }
    }
}

@Test func lasCuatroMarcasSonDistintas() {
    let marcas: [ThemeToken] = [.marcaDesliz, .marcaOrtografia, .marcaPuntuacion, .marcaRedaccion]
    for mode in [ColorMode.dark, .light] {
        #expect(Set(marcas.map { $0.hex(mode) }).count == 4)
    }
}
```

- [ ] **Paso 2:** `make test` → FAIL: `type 'ThemeToken' has no member 'marcaDesliz'`.
- [ ] **Paso 3:** Añadir las cuatro fichas a `tema.json` (tabla de arriba, mismo formato que las demás), actualizar `NOMBRES` en `pruebas/test_valores.py`, `python3 tema.py construir`.
- [ ] **Paso 4:** En `~/Work/Free/tema`: `python3 tema.py revisar` → sin problemas; `python3 -m unittest discover -s pruebas -t .` → OK (hoy 77 tests).
- [ ] **Paso 5:** Añadir los cuatro casos a `ThemeToken` con los valores de la tabla.
- [ ] **Paso 6:** `make test` → PASS con 211 tests (209 + 2), incluido `lasFichasSonLasDelTema` (compara con `../tema/tema.json`).
- [ ] **Paso 7: Commits (dos repos)**

```bash
git -C ~/Work/Free/tema add -A && git -C ~/Work/Free/tema commit -m "feat: cuatro colores para las marcas de la libreta de Parla"
git add Core && git commit -m "feat: los colores de las marcas de la libreta"
```

---

### Tarea 2: La lógica de la libreta en ParlaCore

**Files:**
- Create (copiar de Tilde `Core/Sources/TildeCore/`): `Core/Sources/ParlaCore/Libreta/` con `Redactor.swift`, `Review.swift`, `ReviewRequest.swift`, `Reviewer.swift`, `NoteSession.swift`, `LiveChecker.swift`, `Suggestion.swift`, `WordRange.swift`, `PadPlacement.swift`, y `Lexicon.swift` **solo con el protocolo** `Lexicon` (sin `SystemLexicon` ni `import AppKit`).
- Create (copiar de Tilde `Core/Tests/TildeCoreTests/`): `Core/Tests/ParlaCoreTests/Libreta/` con todos los tests salvo `SystemLexiconTests.swift` (va a la Tarea 4).

**Interfaces:**
- Produces (lo que usan las tareas siguientes, firmas de Tilde salvo lo marcado):
  - `ReviewRequestBuilder(model: String, maxTokens: Int = 8000)` — **cambia**: el id del modelo (`ClaudeModel.rawValue`) en vez de `ReviewModel`. `supportsServerFallback` = `!model.hasPrefix("claude-haiku")`. `makeRequest(text:apiKey:) throws -> URLRequest`.
  - `protocol HTTPClient: Sendable`, `URLSessionClient` — sin cambios.
  - `Reviewer(client: any HTTPClient = URLSessionClient(), model: String, apiKey: String)` — **cambia** el tipo de `model`; `review(_ text: String) async throws -> [ReviewedError]` — **cambia**: ya no devuelve uso.
  - `NoteSession`, `NoteError`, `Redactor`, `Redacted`, `ErrorCategory`, `Topic`, `ReviewedError`, `ReviewError`, `LiveChecker`, `Suggestion`, `WordRange`, `PadPlacement`, `protocol Lexicon`, `InformalSeed` — sin cambios.
- Se quitan: `ReviewModel`, `Usage`, `makeModelsRequest`, `KeyCheck` y `APIKeyValidator` de Tilde (Parla ya tiene los suyos en `APIKeyValidator.swift`).

- [ ] **Paso 1: Copiar los tests** y adaptarlos a las firmas nuevas:
  - `ReviewRequestTests`: `.opus55` → `"claude-opus-5-5"`, `.haiku55` → `"claude-haiku-5-5"`; borrar `costeConCache`. Añadir:

```swift
@Test(arguments: ["claude-opus-5", "claude-fable-5-1", "claude-sonnet-5-5"])
func losDemasModelosLlevanFallback(_ model: String) throws {
    let request = try ReviewRequestBuilder(model: model).makeRequest(text: "a", apiKey: "k")
    let body = try #require(request.httpBody)
    let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    #expect(json["model"] as? String == model)
    #expect(json["fallbacks"] as? String == "default")
    #expect(request.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
}
```

  - `ReviewerTests`: `model: .opus55` → `model: "claude-opus-5-5"`; `leeErroresYUso` pasa a `leeErrores` y deja de comprobar `usage`; el resultado es el array de errores.
  - Si un nombre de test o de ayuda choca con uno de `ParlaCoreTests` (todo el módulo comparte espacio de nombres), se le pone delante `libreta`.

- [ ] **Paso 2:** `make test` → FAIL: no compila (faltan `NoteSession`, `ReviewRequestBuilder`…).
- [ ] **Paso 3:** Copiar las fuentes y hacer los cambios de **Interfaces**. `public` donde Tilde lo tenía.
- [ ] **Paso 4:** `make test` → PASS con **276 tests**: 211 tras la Tarea 1, más los 64 de Tilde que vienen (68 − 3 de `SystemLexicon` − `costeConCache`), más `losDemasModelosLlevanFallback` (con argumentos cuenta como uno). Los 30 de `NoteSessionTests` tienen que estar.
- [ ] **Paso 5: Commit** `git add Core && git commit -m "feat: la lógica de la libreta de Tilde en ParlaCore"`

---

### Tarea 3: Datos de la libreta

**Files:**
- Create: `App/Libreta/LibretaModels.swift` — `NoteRecord`, `ErrorRecord`, `DictionaryWord` (copiar de Tilde `App/Store/Models.swift`, **sin** `SpendRecord`).
- Create: `App/Libreta/NoteStore.swift` (copiar de Tilde `App/Store/NoteStore.swift`).
- Modify: `App/Store/Persistence.swift` (`makeContainer` registra los tres modelos nuevos).
- Test: `AppTests/NoteStoreTests.swift`, `AppTests/StoredCardMigrationTests.swift`.

**Interfaces:**
- Consumes: `NoteSession`, `NoteError` (Tarea 2).
- Produces:
  - `@MainActor final class NoteStore { init(container: ModelContainer = Persistence.container) }` con `save(_ session: NoteSession, copied: Bool)`, `purgeOldText(now: Date)`, `deleteAll()`, `dictionary() -> Set<String>`, `addToDictionary(_:)`, `removeFromDictionary(_:)`, `static let textRetentionDays = 30`, `static func wordCount(_:) -> Int`.
  - Se quitan de Tilde: `recordSpend`, `spentThisMonth`, `reviewsToday`.
- Cambios en los modelos para CloudKit: cada atributo con valor por defecto (`UUID()`, `""`, `0`, `false`, `Date.distantPast`, `nil` para `text`); sin `@Attribute(.unique)`. Como `DictionaryWord.word` ya no es único, `addToDictionary` no inserta si ya existe (comparando sin distinguir mayúsculas, como Tilde).

- [ ] **Paso 1: Tests que fallan.** En `NoteStoreTests.swift`, con `ModelContainer` en memoria (`Persistence.makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))`):
  - `guardaLaNotaYSusErrores`: una `NoteSession` con texto y un error aplicado → 1 `NoteRecord` con `words` y `copied` correctos, 1 `ErrorRecord` con su `noteID`.
  - `volverAGuardarActualizaYQuitaLosErroresViejos`: guardar, quitar un error de la sesión, guardar → sigue 1 nota, los errores que ya no están se borran.
  - `elTextoSeBorraALos30Dias`: nota de hace 31 días → `text == nil`, sus errores siguen; nota de hace 29 → `text` intacto.
  - `elDiccionarioNoRepite`: `addToDictionary("Xela")` dos veces, y `"xela"` → `dictionary().count == 1`.
  - `borrarLaLibretaNoTocaLoDemas`: insertar una `StoredCard` y un `Notebook`, guardar una nota y una palabra, `deleteAll()` → 0 notas, 0 errores, 0 palabras; 1 tarjeta y 1 cuaderno.

  En `StoredCardMigrationTests.swift`, `unaBaseSinLibretaAbreConLosModelosNuevos`: como `unaBaseSinCuadernosAbreConLosModelosNuevos`, abre en disco una base con solo los modelos de hoy de Parla (`StoredCard`, `StoredVocab`, `Notebook`, `NotebookLine`, `StoredExpression`) y una tarjeta; la reabre con `Persistence.makeContainer` → la tarjeta sigue y se puede insertar un `NoteRecord`.

- [ ] **Paso 2:** `make test-app` → FAIL: no compila.
- [ ] **Paso 3:** Copiar y adaptar los modelos y el almacén; registrar los modelos en `Persistence.makeContainer`.
- [ ] **Paso 4:** `make test-app` → PASS.
- [ ] **Paso 5: Commit** `git add App AppTests && git commit -m "feat: notas, errores y diccionario de la libreta en la base de Parla"`

---

### Tarea 4: El dueño de la libreta, la nota y el texto

**Files:**
- Create: `App/Libreta/Libreta.swift` (dueño, nuevo).
- Create: `App/Libreta/PadModel.swift` (copiar de Tilde `App/Pad/PadModel.swift`).
- Create: `App/Libreta/PadTextView.swift` (copiar de Tilde `App/Pad/PadTextView.swift`).
- Create: `App/Libreta/SystemLexicon.swift` (la clase `SystemLexicon` de Tilde `Core/Sources/TildeCore/Lexicon.swift`).
- Create: `App/EditCommands.swift` (copiar de Tilde `App/EditCommands.swift`).
- Modify: `App/Preferences.swift` (clave `libretaInformal`).
- Modify: `App/AppState.swift` (crea `libreta`, llama `EditCommands.install()`).
- Test: `AppTests/SystemLexiconTests.swift` (los 3 de Tilde), `AppTests/PadModelTests.swift`, `AppTests/PreferencesTests.swift`.

**Interfaces:**
- Consumes: Tareas 2 y 3.
- Produces:
  - `extension Preferences { var libretaInformal: [String] }` — por defecto `InformalSeed.words`; se guarda con `nonmutating set`, como los demás.
  - `@MainActor @Observable final class Libreta`:
    - `init(store: NoteStore = NoteStore(), preferences: Preferences = .shared, apiKey: @escaping @MainActor () -> String? = { KeychainStore.shared.apiKey }, client: any HTTPClient = URLSessionClient(), openStudio: @escaping @MainActor (StudioSection) -> Void)`
    - `let apiKey: @MainActor () -> String?`, `let client: any HTTPClient` (los de `init`, para `PadModel`).
    - `let pad: PadModel`, `let lexicon: any Lexicon` (`SystemLexicon()`), `private(set) var dictionary: Set<String>`, `var acceptedInformal: [String]` (lee y guarda `preferences.libretaInformal`).
    - `var model: String { preferences.model.rawValue }` — se lee en cada revisión.
    - `func addToDictionary(_:)`, `func removeFromDictionary(_:)`, `func deleteAll()` (llama `pad.newNote()` primero, luego `store.deleteAll()`).
    - `func purgeIfDue(now: Date = .now)` — como mucho una vez al día; se llama en `init` y al abrir la ventana (Tarea 5). Sustituye al reloj de 60 s de Tilde.
  - `PadModel(libreta: Libreta)` — en Tilde era `init(app: AppState)`. Cambios: `app.` → `libreta.`; fuera `overBudget`, el `guard` del tope y `recordSpend`; el `Reviewer` se crea con `libreta.client`, `libreta.model` y la clave de `libreta.apiKey()`. Sin clave: `status = .failed("Falta la clave de Claude. Ponla en Ajustes.")` y no se manda nada.
  - `EditCommands.install()` — igual que en Tilde.
- En `PadView` (Tarea 5) desaparece todo lo de `overBudget`.

- [ ] **Paso 1: Tests que fallan.**
  - `SystemLexiconTests.swift`: los 3 de Tilde, con `import ParlaCore` y `@testable import Parla`.
  - `PreferencesTests`: `libretaInformalEmpiezaConLaSemillaYSeGuarda` — en un `UserDefaults(suiteName:)` propio, vale `InformalSeed.words`; tras asignar `["vos"]`, una `Preferences` nueva sobre el mismo almacén lee `["vos"]`.
  - `PadModelTests.swift`, con un `FakeClient: HTTPClient` que devuelve una respuesta fija de la API (el JSON de `ReviewerTests` de Tilde) y una `Libreta` con `NoteStore` en memoria:
    - `sinClaveNoMandaNadaYLoDice`: `apiKey: { nil }` → tras `await pad.review()`, `status == .failed(...)` con «clave» en el mensaje y el `FakeClient` sin peticiones.
    - `revisarMarcaYGuarda`: con clave, texto con un error que la respuesta marca → `session.errors.count == 1`, estado pendiente, y el almacén tiene 1 nota.
    - `elModeloEsElDeParla`: `preferences.model = .sonnet55` → el cuerpo de la petición que vio `FakeClient` lleva `"model": "claude-sonnet-5-5"`.
- [ ] **Paso 2:** `make test-app` → FAIL: no compila.
- [ ] **Paso 3:** Implementar según **Interfaces**. Para que `PadModel` y `PadTextView` compilen ya, `PadEditor` y la vista de texto se copian tal cual; `ErrorCategory.color` pasa a devolver `NSColor.theme(.marcaDesliz)` etc. (Tarea 1).
- [ ] **Paso 4:** `make test-app` → PASS. `make test` → PASS.
- [ ] **Paso 5:** `grep -rn "Log\.\|print(\|NSLog" App/Libreta` → nada que lleve texto de la nota.
- [ ] **Paso 6: Commit** `git add App AppTests && git commit -m "feat: la nota de la libreta en Parla, con la clave y el modelo de Parla"`

---

### Tarea 5: La ventana, la casilla y el atajo

**Files:**
- Create: `App/Libreta/PadView.swift` (copiar de Tilde `App/Pad/PadView.swift`, con el estilo de Parla).
- Create: `App/Libreta/PadWindow.swift` (copiar de Tilde `App/Pad/PadWindow.swift`).
- Create: `App/Libreta/StatusAnchor.swift` (nuevo).
- Modify: `App/Shortcuts.swift`, `App/ParlaApp.swift`, `App/MenuBar/ModeTile.swift`, `App/MenuBar/MenuBarPopover.swift`, `App/Libreta/Libreta.swift`.
- Test: `AppTests/ModeTileTests.swift`, `AppTests/PadWindowTests.swift`.

**Interfaces:**
- Consumes: `Libreta`, `PadModel` (Tarea 4), `PadPlacement` (Tarea 2).
- Produces:
  - `KeyboardShortcuts.Name.toggleLibreta = Self("toggleLibreta", initial: .init(.t, modifiers: [.control, .option, .command]))`.
  - `enum StatusAnchor { @MainActor static func current() -> (icon: NSRect, screen: NSRect)? }` — el marco de la ventana del ítem de estado de Parla (la de `NSApp.windows` cuya clase contiene `"StatusBarWindow"`) y el `visibleFrame` de su pantalla; `nil` si no está o no se ve (`occlusionState` sin `.visible`).
  - `PadWindow(model:openSettings:openHistory:)` con `isVisible`, `show(anchor:)`, `toggle(anchor:)`, `hide()` — como en Tilde; `show` llama además `libreta.purgeIfDue()` a través de un cierre `onShow`.
  - `PadWindow.shouldCloseOnEscape(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, isPadWindow: Bool, hasSheet: Bool, hasMarkedText: Bool) -> Bool` — `static`, la regla del monitor de Esc sacada para probarla.
  - En `Libreta`: `private(set) var isOpen: Bool`, `func open()`, `func toggle()`, `func close()` — usan `StatusAnchor.current()`; `isOpen` se actualiza al abrir y al esconder (✕, Esc, atajo, casilla).
  - `struct LibretaTileModel: Equatable { let isOpen: Bool; let shortcut: String? }` con `title` = «Libreta», `symbol` = `"square.and.pencil"`, `caption` = «Abierta» si `isOpen`, si no `shortcut ?? "Sin atajo"`.
  - `TileButton(title:symbol:caption:isActive:action:)` — el cuerpo de hoy de `ModeTile`, sacado para que lo usen `ModeTile` y la casilla de la libreta. `ModeTile` queda como envoltorio.
- [ ] **Paso 1: Tests que fallan.**
  - `ModeTileTests`: `laCasillaDeLaLibretaEnseñaElAtajoOAbierta` — `LibretaTileModel(isOpen: false, shortcut: "⌃⌥⌘T").caption == "⌃⌥⌘T"`; `(isOpen: false, shortcut: nil).caption == "Sin atajo"`; `(isOpen: true, shortcut: "⌃⌥⌘T").caption == "Abierta"`; `title == "Libreta"`.
  - `PadWindowTests`: `escCierraSoloLaLibretaSinDialogoNiTildeAMedias` — `true` con (53, [], true, false, false); `false` si cambia cualquiera: keyCode 12, modifiers `.command`, `isPadWindow: false`, `hasSheet: true`, `hasMarkedText: true`.
- [ ] **Paso 2:** `make test-app` → FAIL: no compila.
- [ ] **Paso 3:** Implementar:
  - Menú emergente: una fila a lo ancho bajo la rejilla 2×2 con `TileButton` del `LibretaTileModel` (`isActive: libreta.isOpen`: encendida mientras está abierta); al pulsarla, `dismiss()` y `state.libreta.toggle()`.
  - `ParlaApp.init`: `KeyboardShortcuts.onKeyUp(for: .toggleLibreta) { Task { @MainActor in state.libreta.toggle() } }`.
  - `PadView`: quitar `overBudget`; colores y botones de Parla (`.primary` para «Revisar», `.outline` para el resto); el botón «Historial» abre Estudio en la sección Libreta (Tarea 6; hasta entonces `openStudio(.history)`).
  - `PadWindow`: como en Tilde (flotante, `hidesOnDeactivate = false`, autosave «Libreta», monitor de Esc que usa `shouldCloseOnEscape`).
- [ ] **Paso 4:** `make test-app` → PASS. `make build` sin avisos nuevos.
- [ ] **Paso 5: Commit** `git add App AppTests && git commit -m "feat: la libreta se abre desde el menú emergente y con ⌃⌥⌘T, bajo el icono"`

---

### Tarea 6: Estudio — la sección Libreta y sus ajustes

**Files:**
- Modify: `App/Studio/StudioRouter.swift`, `App/Studio/StudioSidebar.swift`, `App/Studio/StudioView.swift`, `App/Studio/SettingsSection.swift`.
- Create: `App/Studio/LibretaSection.swift` (copiar de Tilde `App/Studio/HistorySection.swift`, con el estilo de Parla).
- Create: `App/Studio/LibretaSettings.swift` (diccionario de Tilde `App/Studio/DictionarySection.swift` + lista de informal + borrar).
- Test: `AppTests/StudioRouterTests.swift`.

**Interfaces:**
- Consumes: `Libreta` (Tareas 4–5), `NoteRecord`, `ErrorRecord` (Tarea 3).
- Produces:
  - `StudioSection.libreta` (título «Libreta», símbolo `"square.and.pencil"`) y `StudioDestination.libreta`; `router.open(.libreta)` elige `.libreta`.
  - El botón «Historial» de la libreta abre `.libreta`.
- [ ] **Paso 1: Test que falla.** En `StudioRouterTests`: `abrirLaLibretaLaElige` — `router.open(.libreta)` → `router.destination == .libreta`; `abrirAjustesDesdeLaLibretaSaleDeElla` — tras `.libreta`, `open(.settings)` → `.settings`.
- [ ] **Paso 2:** `make test-app` → FAIL.
- [ ] **Paso 3:** Implementar:
  - Barra lateral: una fila «Libreta» tras la sección de cuadernos (dentro del área que se desplaza), con el mismo `SidebarRow`.
  - `LibretaSection`: las notas por día, cada una con sus errores (fragmento → corrección, categoría con su color, estado), como el historial de Tilde.
  - Ajustes: grupo «Libreta» con el diccionario (lista con «Quitar»), la lista de informal aceptado (añadir y quitar) y «Borrar las notas de la libreta» con confirmación (`libreta.deleteAll()`). En el grupo «Atajo», `KeyboardShortcuts.Recorder("Abrir la libreta:", name: .toggleLibreta)`.
- [ ] **Paso 4:** `make test-app` → PASS.
- [ ] **Paso 5: Commit** `git add App AppTests && git commit -m "feat: la libreta en Estudio: notas, diccionario e informal"`

---

### Tarea 7: Bienvenida, README, instalar y probar a mano

**Files:**
- Modify: `App/Welcome/WelcomeView.swift` (una línea de atajo «Libreta» tras los modos, con `LibretaTileModel`).
- Modify: `README.md` (sección «### La libreta» tras «Subtítulos de lo que suena»; tabla «Cómo funciona» con una fila «Revisión de la libreta | API de Anthropic, solo al pulsar «Revisar», con datos sensibles tapados»; cuenta de tests actualizada).

- [ ] **Paso 1:** Bienvenida y README.
- [ ] **Paso 2:** `make test` y `make test-app` → PASS; anotar las cuentas en el README.
- [ ] **Paso 3:** `make install`.
- [ ] **Paso 4: Commit** `git add App README.md && git commit -m "docs: la libreta en la bienvenida y en el README"`
- [ ] **Paso 5: Pruebas a mano con Edwin** (pocas y exactas):
  1. Icono de Parla → casilla «Libreta» → la libreta sale bajo el icono, con el cursor listo; la casilla dice «Abierta».
  2. Escribir `tu tambien vienes a la reunion?`, ⌘↩ → indicador, luego marcas con colores; arreglar una → «Lo tengo»; «Corrígelo ya» arregla el resto; ⌘Z lo deshace de una vez.
  3. Clic en otra app → la libreta sigue encima. Esc → se cierra. ⌃⌥⌘T → vuelve con el texto.
  4. ⌘⇧C copia; pegar en otra app.
  5. Ajustes: ⌘V en el campo de la clave pega una sola vez; Estudio › Libreta enseña la nota.
  6. ⌃⌥C (Captura) y Esc durante la selección → la captura se cancela y la libreta no se cierra.
  7. Ajustes › Libreta › «Borrar las notas de la libreta» → Estudio › Libreta vacía, el Historial de Parla intacto.
- [ ] **Paso 6:** Tras el visto bueno de Edwin (no antes): quitar `/Applications/Tilde.app` y Tilde de ítems de inicio si estuviera.
