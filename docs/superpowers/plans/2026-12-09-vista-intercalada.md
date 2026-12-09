# Vista intercalada de las capturas: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un segundo modo de vista en la tarjeta de captura, Intercalado, en el
que cada oración del original lleva su traducción justo debajo.

**Architecture:** Una función pura en ParlaCore (`Interlinear.pair`) parte el
original y el resultado con `CardMarkdown.parse`, empareja los bloques uno a
uno y, dentro de cada bloque, las oraciones con `NLTokenizer`. Si algo no casa,
cae al bloque entero (o a `nil` si casa la estructura). La app guarda la
elección del modo en `UserDefaults` y la tarjeta pinta los pares con una vista
nueva, `InterlinearView`.

**Tech Stack:** Swift 6, SwiftUI (macOS 26), NaturalLanguage, Swift Testing,
xcodegen.

**Spec:** `docs/superpowers/specs/2026-12-09-vista-intercalada-design.md`

## Global Constraints

- Sin dependencias nuevas. `NaturalLanguage` ya se usa en ParlaCore (`ListeningScript`).
- No cambia el esquema JSON de la captura ni `StoredCard`: nada se migra.
- Nunca se empareja a ciegas: si no coincide el número de oraciones de un
  bloque, ese bloque es un único par; si no coincide la estructura, no hay
  intercalado (`nil`) y la tarjeta enseña Bloques con un aviso.
- La regla nueva del prompt vale para `understand` y `translate`, no para `correct`.
- Textos de la interfaz en español; nombres de tests en español, como el resto.
- `make test` (ParlaCore) y `make test-app` (app) en verde al final de cada tarea.
- Un archivo nuevo en `App/` o `AppTests/` exige `make generate` (lo hace `make test-app`).

## Review Focus

- Una negrita que cruza el final de una oración (`**Heads up. The client** pushed…`):
  partirla dejaría `**` sueltos en pantalla; ese bloque debe ser un único par. → Task 1.
- Números y abreviaturas con punto (`$3.5`, `04:15`, `e.g.`) no parten la oración;
  si lo hicieran, casi todo caería al bloque entero. → Task 1.
- Una captura antigua de una sola frase (sin Markdown) debe intercalarse como un
  único par, no quedarse sin intercalado. → Task 1.
- Un resultado vacío (o con otra estructura, como en una tabla con una fila de
  menos) da `nil`, nunca un par con un lado vacío. → Task 1.
- Una tarjeta pendiente, fallida o `skip` no enseña el selector: no hay nada
  que intercalar. → Task 4 (verificación a ojo).

---

### Task 1: Emparejar original y resultado

**Files:**
- Create: `Core/Sources/ParlaCore/Interlinear.swift`
- Test: `Core/Tests/ParlaCoreTests/InterlinearTests.swift`
- Commit también: el spec y este plan (están sin seguimiento en `main`; cópialos a la rama).

**Interfaces:**
- Consumes: `CardMarkdown.parse(_:) -> [CardBlock]` (ya existe).
- Produces:
  ```swift
  public struct InterlinearPair: Sendable, Equatable {
      public let source: String
      public let result: String
      public init(source: String, result: String)
  }

  public enum InterlinearBlock: Sendable, Equatable {
      case paragraph([InterlinearPair])
      case heading(level: Int, [InterlinearPair])
      case listItem(ordered: Bool, number: Int?, depth: Int, [InterlinearPair])
      /// Cada celda con su traducción; sin partir en oraciones.
      case table(header: [InterlinearPair], rows: [[InterlinearPair]])
  }

  public enum Interlinear {
      /// `nil` si las dos estructuras no casan bloque a bloque.
      public static func pair(source: String, result: String) -> [InterlinearBlock]?
      /// Las oraciones de un texto, sin espacios alrededor; vacías fuera.
      public static func sentences(_ text: String) -> [String]
  }
  ```

- [ ] **Step 1: Prepara la rama y los documentos**

Crea un worktree `feat/vista-intercalada` desde `main` (skill
`superpowers:using-git-worktrees`), copia ahí el spec y este plan, y haz commit:
`git commit -m "docs: diseño y plan de la vista intercalada"`.

- [ ] **Step 2: Escribe los tests que fallan**

En `InterlinearTests.swift` (`import Testing`, `@testable import ParlaCore`):

```swift
private func p(_ s: String, _ r: String) -> InterlinearPair { InterlinearPair(source: s, result: r) }

@Test func unaFraseEsUnSoloPar() {
    #expect(Interlinear.pair(source: "Sounds good", result: "Me parece bien")
            == [.paragraph([p("Sounds good", "Me parece bien")])])
}

@Test func emparejaOracionConOracion() {
    #expect(Interlinear.pair(
        source: "It ran at 11:14 on 42 tenants. That was after the 04:15 job.",
        result: "Se ejecutó a las 11:14 en 42 cuentas. Fue después del trabajo de las 04:15.")
        == [.paragraph([p("It ran at 11:14 on 42 tenants.", "Se ejecutó a las 11:14 en 42 cuentas."),
                        p("That was after the 04:15 job.", "Fue después del trabajo de las 04:15.")])])
}

@Test func sinElMismoNumeroDeOracionesElBloqueVaEntero() {
    // Solo ese bloque: el siguiente sigue emparejado por oraciones.
    let source = "Sure, I will send you after lunch, I have to finish.\n\nSee you. Bye."
    let result = "Sure, I'll send it after lunch. I have to finish first.\n\nNos vemos. Adiós."
    #expect(Interlinear.pair(source: source, result: result) == [
        .paragraph([p("Sure, I will send you after lunch, I have to finish.",
                      "Sure, I'll send it after lunch. I have to finish first.")]),
        .paragraph([p("See you.", "Nos vemos."), p("Bye.", "Adiós.")])])
}

@Test func estructurasDistintasNoSeIntercalan() {
    #expect(Interlinear.pair(source: "- a\n- b", result: "- a") == nil)
    #expect(Interlinear.pair(source: "# T\n\nText.", result: "T. Texto.") == nil)
}

@Test func unResultadoVacioNoSeIntercala() {
    #expect(Interlinear.pair(source: "Hello there.", result: "") == nil)
}

@Test func lasListasConservanNumeroYProfundidad() {
    #expect(Interlinear.pair(source: "1. Open it.\n  - Then close it.",
                             result: "1. Ábrelo.\n  - Luego ciérralo.") == [
        .listItem(ordered: true, number: 1, depth: 0, [p("Open it.", "Ábrelo.")]),
        .listItem(ordered: false, number: nil, depth: 1, [p("Then close it.", "Luego ciérralo.")])])
}

@Test func losTitulosSeEmparejan() {
    #expect(Interlinear.pair(source: "## Reset your password", result: "## Restablece tu contraseña")
            == [.heading(level: 2, [p("Reset your password", "Restablece tu contraseña")])])
}

@Test func lasTablasEmparejanCeldaACelda() {
    let source = "| Plan | Price |\n|---|---|\n| Team | Billed annually |"
    let result = "| Plan | Precio |\n|---|---|\n| Team | Se cobra una vez al año |"
    #expect(Interlinear.pair(source: source, result: result) == [
        .table(header: [p("Plan", "Plan"), p("Price", "Precio")],
               rows: [[p("Team", "Team"), p("Billed annually", "Se cobra una vez al año")]])])
}

@Test func unaNegritaQueCruzaLaOracionDejaElBloqueEntero() {
    let source = "**Heads up. The client** pushed it back."
    let result = "**Ojo. El cliente** lo retrasó."
    #expect(Interlinear.pair(source: source, result: result) == [.paragraph([p(source, result)])])
}

@Test func unaNegritaDentroDeUnaOracionSeConserva() {
    #expect(Interlinear.pair(source: "**Backfill:** done. Nothing failed.",
                             result: "**Relleno:** hecho. Nada falló.")
            == [.paragraph([p("**Backfill:** done.", "**Relleno:** hecho."),
                            p("Nothing failed.", "Nada falló.")])])
}

@Test func losPuntosDeNumerosYAbreviaturasNoPartenLaOracion() {
    #expect(Interlinear.sentences("It costs $3.5 per seat. Use e.g. the app.")
            == ["It costs $3.5 per seat.", "Use e.g. the app."])
}

@Test func losSignosDelEspanolSeRespetan() {
    #expect(Interlinear.sentences("¿Te parece bien? ¡Claro! Quedamos «mañana».")
            == ["¿Te parece bien?", "¡Claro!", "Quedamos «mañana»."])
}
```

- [ ] **Step 3: Comprueba que fallan**

Run: `make test`
Expected: no compila, «cannot find 'Interlinear' in scope» (y los tipos nuevos).

- [ ] **Step 4: Implementa `Interlinear` en `Core/Sources/ParlaCore/Interlinear.swift`**

- `sentences`: `NLTokenizer(unit: .sentence)` sobre el texto, cada token sin
  espacios alrededor, vacíos fuera (como `ListeningScript`).
- `pair`: parsea los dos textos; si el número de bloques difiere, `nil`. Bloque a
  bloque exige el mismo caso: párrafo con párrafo, título con título (nivel del
  original), ítem con ítem con la misma `depth` y el mismo `ordered` (número del
  original), tabla con tabla con el mismo número de columnas y de filas. Si uno
  falla, `nil`. Un texto vacío da cero bloques: con el otro lado no vacío, `nil`.
- Dentro de un párrafo, título o ítem:

  ```swift
  let a = sentences(source), b = sentences(result)
  guard a.count == b.count, (a + b).allSatisfy(hasBalancedInline) else {
      return [InterlinearPair(source: source, result: result)]
  }
  return zip(a, b).map(InterlinearPair.init)
  ```

  `hasBalancedInline(_:)` (privada): el número de `**` es par, el de `*`
  sueltos (tras quitar los `**`) es par y el de `` ` `` es par. Los `_` no
  cuentan: aparecen en identificadores.
- Las celdas de una tabla se emparejan tal cual, sin partir en oraciones.

- [ ] **Step 5: Comprueba que pasan**

Run: `make test`
Expected: todos los tests de ParlaCore en verde, incluidos los 12 nuevos.

- [ ] **Step 6: Commit**

```bash
git add Core/Sources/ParlaCore/Interlinear.swift Core/Tests/ParlaCoreTests/InterlinearTests.swift
git commit -m "feat: emparejar oración a oración el original y su traducción"
```

---

### Task 2: El prompt pide las mismas oraciones, y el eval lo mide

**Files:**
- Modify: `Core/Sources/ParlaCore/CaptureSystemPrompt.swift` (sección ESTRUCTURA)
- Modify: `Core/Sources/parla-eval/main.swift` (`evalCaptures`)
- Test: `Core/Tests/ParlaCoreTests/CaptureTests.swift`

**Interfaces:**
- Consumes: `Interlinear.sentences(_:)` (Task 1), `CardMarkdown.parse(_:)`.
- Produces: nada que use otra tarea.

- [ ] **Step 1: Escribe el test que falla**

```swift
@Test func elPromptPideLasMismasOracionesAlTraducir() {
    let text = CaptureSystemPrompt.text
    #expect(text.contains("las mismas oraciones que source"))
    #expect(text.contains("En understand y translate"))
}
```

- [ ] **Step 2: Comprueba que falla**

Run: `make test`
Expected: FAIL en `elPromptPideLasMismasOracionesAlTraducir`.

- [ ] **Step 3: Añade la regla al final de ESTRUCTURA, antes de EJEMPLOS**

Texto exacto:

```
En understand y translate, dentro de cada párrafo, título o ítem, target
tiene las mismas oraciones que source, en el mismo orden: una oración
traducida por cada oración del original. No juntes dos en una ni partas una
en dos. En correct sí puedes partir o juntar oraciones si la corrección lo
exige.
```

Revisa que ningún ejemplo de `understand` o `translate` del prompt la
contradiga (por ejemplo, el de «Quedamos mañana… ¿te parece bien?»: dos
oraciones en source y dos en target).

- [ ] **Step 4: El eval cuenta los bloques que casan oración a oración**

En `evalCaptures`, para `understand` y `translate`, cuenta los bloques de texto
(párrafo, título, ítem) en los que `Interlinear.sentences` da el mismo número en
`source` y `result`, y escribe una línea más por captura:
`   oraciones: 7/8 bloques casan`. Al final, el total:
`Oraciones: N/M bloques casan`. No cambia el acierto (`ok`).

- [ ] **Step 5: Comprueba**

Run: `make test` → verde. Run: `cd Core && swift build --product parla-eval` → compila.
(`make eval-capture` gasta tokens: no se corre aquí; se lo propones a Edwin al final.)

- [ ] **Step 6: Commit**

```bash
git add Core/Sources/ParlaCore/CaptureSystemPrompt.swift Core/Sources/parla-eval/main.swift Core/Tests/ParlaCoreTests/CaptureTests.swift
git commit -m "feat: la captura traduce oración a oración y el eval lo mide"
```

---

### Task 3: Recordar el modo de vista

**Files:**
- Create: `App/UI/CaptureLayout.swift`
- Modify: `App/Preferences.swift`
- Test: `AppTests/PreferencesTests.swift`

**Interfaces:**
- Produces:
  ```swift
  enum CaptureLayout: String, CaseIterable {
      case blocks, interlinear
      var title: String        // "Bloques", "Intercalado"
      var systemImage: String  // "square.split.1x2", "text.alignleft"
  }
  // En Preferences:
  static let captureLayoutKey = "captureLayout"
  var captureLayout: CaptureLayout   // .blocks si nunca se eligió o si el valor guardado no existe
  ```
  La tarjeta lo lee con `@AppStorage(Preferences.captureLayoutKey)`, que usa el
  mismo `UserDefaults.standard` que `Preferences.shared`.

- [ ] **Step 1: Escribe los tests que fallan**

```swift
@Test func elModoDeVistaEsBloquesSiNuncaSeEligio() {
    withScratchDefaults { defaults in
        #expect(Preferences(defaults: defaults).captureLayout == .blocks)
    }
}

@Test func elModoDeVistaSobreviveAReabrirLaApp() {
    withScratchDefaults { defaults in
        Preferences(defaults: defaults).captureLayout = .interlinear
        #expect(Preferences(defaults: defaults).captureLayout == .interlinear)
    }
}

@Test func unModoDeVistaGuardadoQueNoExisteCaeABloques() {
    withScratchDefaults { defaults in
        defaults.set("columnas", forKey: Preferences.captureLayoutKey)
        #expect(Preferences(defaults: defaults).captureLayout == .blocks)
    }
}
```

- [ ] **Step 2: Comprueba que fallan**

Run: `make test-app`
Expected: no compila, «has no member 'captureLayout'».

- [ ] **Step 3: Implementa `CaptureLayout` y `Preferences.captureLayout`**

Mismo patrón que `liveDisplay` (lee con `string(forKey:)` y `init(rawValue:)`).

- [ ] **Step 4: Comprueba que pasan**

Run: `make test-app`
Expected: `** TEST SUCCEEDED **`, con los 3 nuevos.

- [ ] **Step 5: Commit**

```bash
git add App/UI/CaptureLayout.swift App/Preferences.swift AppTests/PreferencesTests.swift
git commit -m "feat: Parla recuerda el modo de vista de las capturas"
```

---

### Task 4: La tarjeta en modo Intercalado

**Files:**
- Create: `App/UI/InterlinearView.swift`
- Modify: `App/UI/CaptureCardView.swift`
- Modify: `README.md` (sección «Capturar la pantalla», el párrafo de la tarjeta)

**Interfaces:**
- Consumes: `Interlinear.pair(source:result:)`, `InterlinearBlock`, `InterlinearPair`
  (Task 1); `CaptureLayout`, `Preferences.captureLayoutKey` (Task 3);
  `MarkdownBlocks.attributed(_:)`, `Theme.english(_:)`, `Theme.accent`,
  `EnglishSide` (existen).
- Produces:
  ```swift
  struct InterlinearView: View {
      let blocks: [InterlinearBlock]
      let sourceIsEnglish: Bool
      let resultIsEnglish: Bool
  }
  ```

- [ ] **Step 1: `InterlinearView`**

Cada par: el original arriba en `.body` (serif con `Theme.english(.body)` si es
inglés), color primario; la traducción debajo en `.callout` (serif si es
inglés), color `Theme.accent`. 2 pt entre las dos líneas de un par, 8 pt entre
pares. Títulos en negrita. Ítems con su viñeta o número y 14 pt de sangría por
nivel, como `MarkdownBlocks`. Tablas en un `Grid` dentro de
`ScrollView(.horizontal)`, cada celda con el original y la traducción debajo.
Inline Markdown con `MarkdownBlocks.attributed`. `.textSelection(.enabled)`.

- [ ] **Step 2: El selector y el modo en `CaptureCardView`**

- `@AppStorage(Preferences.captureLayoutKey) private var layout: CaptureLayout = .blocks`.
- En la cabecera abierta, entre la hora y 🔊, solo si hay `readyCard`: un
  `Picker` segmentado con los iconos de `CaptureLayout` (`.labelsHidden()`,
  `.fixedSize()`, `.controlSize(.small)`), `.help` con el título de cada modo.
  Cambiarlo cambia todas las tarjetas a la vez (comparten el `@AppStorage`).
- En `ready(card)`: con `.interlinear` y `Interlinear.pair` distinto de `nil`,
  `InterlinearView` ocupa el sitio de las secciones «Original» y del resultado.
  Con `nil`, las secciones de Bloques y encima un aviso en `.caption`,
  `.tertiary`: «Esta captura no se puede intercalar: el original y la
  traducción no tienen la misma forma.»
- El porqué, el vocabulario y «¿No era eso?» no cambian.

- [ ] **Step 3: Compila y pasa los tests**

Run: `make test-app`
Expected: `** TEST SUCCEEDED **`.

- [ ] **Step 4: Revísalo a ojo**

`screencapture` no funciona en este Mac y la carpeta del contenedor de la app
está protegida. Con un test desechable en `AppTests/` que pinte con
`ImageRenderer` (escala 2, oscuro y claro, ancho 440 y 320) una tarjeta
`understand` con el texto de la captura de Edwin (párrafo, lista anidada,
negritas), una `correct` de una frase y una con estructuras distintas, imprime
el PNG en base64 por stdout, córrelo con
`-only-testing:"ParlaTests/<nombre>()"`, decodifícalo en el scratchpad y
míralo. Comprueba: los pares alineados, el selector cabe a 320, el aviso sale
en la tercera. Borra el test después. (El `Menu` de «¿No era eso?» sale como un
recuadro amarillo en `ImageRenderer`: es del renderizador.)

- [ ] **Step 5: README**

En «Capturar la pantalla», tras el párrafo de la tarjeta: el selector Bloques |
Intercalado, que en Intercalado cada oración lleva su traducción debajo, que
la elección vale para todas las capturas y se recuerda, y que si un párrafo no
casa oración a oración se ve entero bajo entero.

- [ ] **Step 6: Suite completa y commit**

Run: `make test && make test-app` → ambos en verde.

```bash
git add App/UI/InterlinearView.swift App/UI/CaptureCardView.swift README.md
git commit -m "feat: vista intercalada en la tarjeta de captura"
```
