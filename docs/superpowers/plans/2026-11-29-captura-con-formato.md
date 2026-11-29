# Captura con formato — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que la tarjeta de una captura conserve la estructura del original (párrafos, títulos, listas y tablas) en vez de devolverlo todo en un párrafo.

**Architecture:** El modelo escribe `source` y `target` en un subconjunto de Markdown. `CardMarkdown` (ParlaCore) lo parte en bloques y da una versión en texto plano. La tarjeta pinta los bloques con una vista nueva, `MarkdownBlocks`. La voz, el historial y la búsqueda usan el texto plano. Los campos guardados siguen siendo `String`.

**Tech Stack:** Swift 6.2, SwiftUI (macOS 26), Swift Testing, xcodegen. Sin dependencias nuevas.

**Spec:** `docs/superpowers/specs/2026-11-28-captura-con-formato-design.md`

## Global Constraints

- ParlaCore sigue sin dependencias: nada de `swift-markdown` ni paquetes nuevos en `Core/Package.swift`.
- No cambia el esquema JSON de la captura (`CaptureCard`, `CodingKeys`) ni `StoredCard`: sin migración, sin tocar lo que sincroniza iCloud.
- Un texto sin Markdown se ve como hoy: un solo párrafo de `result` sigue en `.title3.weight(.semibold)`.
- La voz nunca recibe `|`, `#`, `-` de lista ni `**`.
- Solo cambian las tarjetas de captura; voz, subtítulos, lectura en vivo y cuadernos no se tocan.
- Código, comentarios, tests y commits en español, como el resto del proyecto. Nombres de tests en español con el estilo `@Test func unaFraseEnMinusculasCamelCase()`.
- Al añadir archivos a `App/`, `make build`/`make test-app` regeneran el proyecto con xcodegen.

## Review Focus

1. **Un número al inicio de una frase** («2024. Fue un buen año») no debe volverse ítem de lista numerada → el marcador numerado acepta 1 a 3 dígitos. Test en Task 1.
2. **Tuberías sueltas en texto normal** («A | B») o una tabla sin fila separadora → párrafo, no tabla. Test en Task 1.
3. **Saltos de línea `\r\n`** en la respuesta → se parsean igual que `\n`. Test en Task 1.
4. **Celda con `\|` escapado** → la celda conserva un `|` literal y no parte la fila. Test en Task 1.
5. **Tabla más ancha que el panel** → scroll horizontal, sin cortar columnas ni romper el ancho del panel. Verificación manual en Task 3.

---

### Task 1: `CardMarkdown` — parser y texto plano

**Files:**
- Create: `Core/Sources/ParlaCore/CardMarkdown.swift`
- Test: `Core/Tests/ParlaCoreTests/CardMarkdownTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public enum CardBlock: Sendable, Equatable {
      case paragraph(String)                       // puede traer Markdown inline
      case heading(level: Int, text: String)       // 1...6
      case listItem(ordered: Bool, number: Int?, depth: Int, text: String)
      case table(header: [String], rows: [[String]])
  }
  public enum CardMarkdown {
      public static func parse(_ text: String) -> [CardBlock]
      public static func plainText(_ text: String) -> String
      /// true si `blocks` es vacío o un único `.paragraph`: la tarjeta lo pinta como hoy.
      public static func isPlain(_ blocks: [CardBlock]) -> Bool
      /// Quita el Markdown inline (negrita, cursiva, enlaces, código) de una línea.
      public static func stripInline(_ text: String) -> String
  }
  ```

Reglas del parser (decididas; el implementador escribe el cuerpo):

- Normaliza `\r\n` y `\r` a `\n`; recorre línea a línea.
- Línea en blanco: cierra el párrafo en curso.
- Título: `^(#{1,6})\s+(.+)$` → `level` = número de `#`.
- Ítem: `^( *)([-*+]|\d{1,3}[.)])\s+(.+)$` → `depth = espacios / 2`; `ordered` si el marcador es numérico, con `number` = ese número; `number == nil` si no.
- Tabla: una línea que empieza por `|` (tras quitar espacios) seguida de una fila separadora `^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$`. Sigue consumiendo mientras las líneas empiecen por `|`. Celdas: quita las tuberías de los extremos, parte por `|` no precedido de `\`, convierte `\|` en `|`, recorta espacios. Cada fila se rellena con `""` o se recorta al número de columnas de la cabecera. Sin fila separadora, esas líneas son texto normal.
- Lo demás: líneas de párrafo; las consecutivas se unen con `\n` en un único `.paragraph`.
- Texto vacío o solo espacios → `[]`.

`plainText`: cada bloque en una línea (las líneas de un párrafo se conservan), unidos con `\n`, con `stripInline` aplicado al texto. Párrafo y título → su texto; ítem → su texto, sin marcador ni sangría; tabla → la cabecera y luego cada fila, cada una con sus celdas unidas por `", "` y sin celdas vacías. `stripInline` usa `AttributedString(markdown:options: .inlineOnlyPreservingWhitespace)` y toma sus caracteres; si falla, devuelve el texto tal cual.

- [ ] **Step 1: Escribir los tests que fallan** en `CardMarkdownTests.swift` (`import Testing`, `@testable import ParlaCore`):

```swift
@Test func unaFraseEsUnSoloParrafo() {
    #expect(CardMarkdown.parse("Sounds good") == [.paragraph("Sounds good")])
    #expect(CardMarkdown.isPlain(CardMarkdown.parse("Sounds good")))
}
@Test func unTextoVacioNoTieneBloques() {
    #expect(CardMarkdown.parse("  \n ") == [])
    #expect(CardMarkdown.plainText("") == "")
}
@Test func lasLineasEnBlancoSeparanParrafos() {
    #expect(CardMarkdown.parse("Uno\ndos\n\nTres")
            == [.paragraph("Uno\ndos"), .paragraph("Tres")])
}
@Test func losTitulosLlevanSuNivel() {
    #expect(CardMarkdown.parse("# Hola\n## Mundo")
            == [.heading(level: 1, text: "Hola"), .heading(level: 2, text: "Mundo")])
}
@Test func lasListasAnidadasLlevanSuProfundidad() {
    #expect(CardMarkdown.parse("- a\n  - b\n- c") == [
        .listItem(ordered: false, number: nil, depth: 0, text: "a"),
        .listItem(ordered: false, number: nil, depth: 1, text: "b"),
        .listItem(ordered: false, number: nil, depth: 0, text: "c")])
}
@Test func lasListasNumeradasConservanSuNumero() {
    #expect(CardMarkdown.parse("3. tres\n4) cuatro") == [
        .listItem(ordered: true, number: 3, depth: 0, text: "tres"),
        .listItem(ordered: true, number: 4, depth: 0, text: "cuatro")])
}
@Test func unAnioAlInicioNoEsUnaLista() {
    #expect(CardMarkdown.parse("2024. Fue un buen año") == [.paragraph("2024. Fue un buen año")])
}
@Test func unaTablaSeParte() {
    let text = "| Plan | Precio |\n|---|:---:|\n| Pro | 10 |\n| Team | 25 |"
    #expect(CardMarkdown.parse(text)
            == [.table(header: ["Plan", "Precio"], rows: [["Pro", "10"], ["Team", "25"]])])
    #expect(!CardMarkdown.isPlain(CardMarkdown.parse(text)))
}
@Test func lasFilasDesigualesSeAjustanALaCabecera() {
    let text = "| a | b |\n|---|---|\n| 1 |\n| 1 | 2 | 3 |"
    #expect(CardMarkdown.parse(text)
            == [.table(header: ["a", "b"], rows: [["1", ""], ["1", "2"]])])
}
@Test func sinFilaSeparadoraNoHayTabla() {
    #expect(CardMarkdown.parse("| a | b |\n| 1 | 2 |") == [.paragraph("| a | b |\n| 1 | 2 |")])
    #expect(CardMarkdown.parse("A | B") == [.paragraph("A | B")])
}
@Test func unaTuberiaEscapadaQuedaDentroDeLaCelda() {
    #expect(CardMarkdown.parse("| a |\n|---|\n| x \\| y |")
            == [.table(header: ["a"], rows: [["x | y"]])])
}
@Test func losFinalesDeLineaDeWindowsSeParseanIgual() {
    #expect(CardMarkdown.parse("# T\r\n- a\r\n") == CardMarkdown.parse("# T\n- a\n"))
}
@Test func unaMezclaConservaElOrden() {
    let text = "# Menú\n\nElige uno:\n\n- Café\n- Té\n\n| a |\n|---|\n| 1 |"
    #expect(CardMarkdown.parse(text) == [
        .heading(level: 1, text: "Menú"), .paragraph("Elige uno:"),
        .listItem(ordered: false, number: nil, depth: 0, text: "Café"),
        .listItem(ordered: false, number: nil, depth: 0, text: "Té"),
        .table(header: ["a"], rows: [["1"]])])
}
@Test func elTextoPlanoNoLlevaSimbolos() {
    let text = "# Planes\n\n- **Pro**: 10\n\n| Plan | Precio |\n|---|---|\n| Team | 25 |\n| Free |  |"
    #expect(CardMarkdown.plainText(text) == "Planes\nPro: 10\nPlan, Precio\nTeam, 25\nFree")
}
@Test func elTextoPlanoDeUnaFraseEsLaFrase() {
    #expect(CardMarkdown.plainText("I'll send it after lunch.") == "I'll send it after lunch.")
}
```

- [ ] **Step 2: Comprobar que fallan.** Run: `make test`. Expected: no compila, falta `CardMarkdown`.
- [ ] **Step 3: Implementar `CardMarkdown.swift`** con la interfaz y las reglas de arriba. Las regex con `Regex` de Swift (literales `/…/`) o `NSRegularExpression`, a elección.
- [ ] **Step 4: Comprobar que pasan.** Run: `make test`. Expected: todos los tests en verde, también los que ya existían.
- [ ] **Step 5: Commit.**

```bash
git add Core/Sources/ParlaCore/CardMarkdown.swift Core/Tests/ParlaCoreTests/CardMarkdownTests.swift
git commit -m "feat: parser del Markdown de las tarjetas de captura"
```

---

### Task 2: El prompt pide la estructura, y el eval la comprueba

**Files:**
- Modify: `Core/Sources/ParlaCore/CaptureSystemPrompt.swift` (sección REGLAS y EJEMPLOS)
- Modify: `Core/Tests/ParlaCoreTests/CaptureTests.swift`
- Modify: `Core/Sources/parla-eval/main.swift:96-115` (bucle de `evalCapture`)
- Create: `Core/Fixtures/capturas/fuentes/understand-09-lista.html`, `Core/Fixtures/capturas/fuentes/understand-10-tabla.html` y sus `.png` (con `render.sh`)

**Interfaces:**
- Consumes: `CardMarkdown.parse(_:) -> [CardBlock]` (Task 1).

- [ ] **Step 1: Escribir los tests que fallan** en `CaptureTests.swift`:

```swift
@Test func elPromptDeCapturaPideConservarLaEstructura() {
    let text = CaptureSystemPrompt.text
    #expect(text.contains("ESTRUCTURA"))
    #expect(text.contains("|---|"))       // trae un ejemplo con tabla
    #expect(text.contains("\n- "))        // y uno con lista
}
```

- [ ] **Step 2: Comprobar que falla.** Run: `make test TESTFLAGS="--filter elPromptDeCapturaPideConservarLaEstructura"`. Expected: FAIL en `elPromptDeCapturaPideConservarLaEstructura`.
- [ ] **Step 3: Editar el prompt.** Añadir, entre REGLAS y EJEMPLOS, una sección con este texto (copia fija):

```
ESTRUCTURA

source y target conservan la estructura del original en Markdown:

- Párrafos separados por una línea en blanco.
- Títulos con "# " o "## ".
- Listas con "- " o "1. ", y dos espacios de sangría por cada nivel anidado.
- Tablas con tuberías: una fila de cabecera, la fila separadora "|---|---|"
  y una fila por cada fila del original. Un "|" dentro de una celda se
  escribe "\|".

Si el original es una frase o un solo párrafo, va sin Markdown. target
tiene la misma estructura que source: los mismos títulos, ítems, filas y
columnas, cada uno traducido o corregido, en el mismo orden. No añadas
negritas ni títulos que el original no tenga. why y vocab van siempre en
texto plano.
```

Y dos ejemplos al final de EJEMPLOS, con el mismo formato de los demás: (a) understand de una lista de pasos en inglés de una página de ayuda (título + 3 ítems, un phrasal verb que explicar en why); (b) understand de una tabla de precios de 3 columnas y 2 filas (cabecera traducida, celdas traducidas, una explicación en why sobre un término como "billed annually"). En cada ejemplo, source y target van como bloque de Markdown en varias líneas.

- [ ] **Step 4: Comprobar que pasan.** Run: `make test`. Expected: verde, incluido `elPromptDeCapturaEsLoBastanteLargoParaCachearse`.
- [ ] **Step 5: Crear las dos capturas de muestra.** `understand-09-lista.html`: una página de ayuda con un `<h2>` y un `<ol>` de 4 pasos, de ellos uno con un `<ul>` anidado. `understand-10-tabla.html`: una `<table>` de 4 columnas × 3 filas con cabecera (comparación de planes). Mismo estilo que `understand-01-articulo.html`. Run: `Core/Fixtures/capturas/render.sh`. Expected: imprime los diez `.png`, incluidos los dos nuevos.
- [ ] **Step 6: Comprobar la estructura en el eval.** En `main.swift`, tras decodificar la tarjeta, y solo si `card.kind != .skip`: calcular un perfil por texto (`[String]`, un elemento por bloque: `"p"`, `"h1"`…, `"li\(depth)"`, `"table \(columnas)x\(filas)"`) con un helper privado del eval sobre `CardMarkdown.parse`. Si los perfiles de `source` y `target` difieren, la tarjeta cuenta como fallo y se imprime `— estructura distinta: <perfil source> ≠ <perfil target>`. Run: `cd Core && swift build --product parla-eval`. Expected: compila.
- [ ] **Step 7: Ejecutar el eval real** (gasta tokens; necesita `PARLA_API_KEY`). Run: `make eval-capture`. Expected: `Acierto: 10/10`; en `understand-09` y `understand-10` el `result` impreso trae los ítems y la tabla. Si alguna sale aplanada o con otra estructura, ajustar el texto del prompt y repetir.
- [ ] **Step 8: Commit.**

```bash
git add Core/Sources/ParlaCore/CaptureSystemPrompt.swift Core/Tests/ParlaCoreTests/CaptureTests.swift \
        Core/Sources/parla-eval/main.swift Core/Fixtures/capturas
git commit -m "feat: la captura conserva la estructura del original"
```

---

### Task 3: La tarjeta pinta los bloques

**Files:**
- Create: `App/UI/MarkdownBlocks.swift`
- Modify: `App/UI/CaptureCardView.swift:55-68`

**Interfaces:**
- Consumes: `CardBlock`, `CardMarkdown.parse`, `CardMarkdown.isPlain`, `CardMarkdown.plainText` (Task 1).
- Produces: `struct MarkdownBlocks: View { init(blocks: [CardBlock], font: Font) }`.

Cómo pinta `MarkdownBlocks` (decidido): `VStack(alignment: .leading, spacing: 8)`. Párrafo → `Text(AttributedString(markdown:options: .inlineOnlyPreservingWhitespace))`, o el texto tal cual si el Markdown falla. Título → `font` en `.bold()`, con el mismo tamaño en todos los niveles. Ítem → `HStack(alignment: .firstTextBaseline)` con `"•"` o `"\(number ?? 1)."` y sangría de `CGFloat(depth) * 14`. Tabla → `ScrollView(.horizontal, showsIndicators: false)` con un `Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6)`: la cabecera en `.semibold`, un `Divider()` bajo la cabecera y celdas con `.fixedSize()` para que no se corten. Todo con `.textSelection(.enabled)` y `.fixedSize(horizontal: false, vertical: true)` en los textos fuera de la tabla.

- [ ] **Step 1: Crear `MarkdownBlocks.swift`** según lo de arriba, con un `#Preview` que pinte la mezcla del test `unaMezclaConservaElOrden` y una tabla de 6 columnas.
- [ ] **Step 2: Cambiar `CaptureCardView.ready(_:)`.**
  - `result`: `let blocks = CardMarkdown.parse(card.result)`. Si `CardMarkdown.isPlain(blocks)`, el `Text(card.result)` de hoy, sin cambios. Si no, `MarkdownBlocks(blocks: blocks, font: .body)`.
  - `source`: plegado, `Text("«\(CardMarkdown.plainText(card.source))»")` con `.lineLimit(3)`, como hoy. Desplegado, si `isPlain`, el mismo `Text` sin límite; si no, `MarkdownBlocks(blocks:, font: .caption)` en `.secondary`. El toque sigue alternando `sourceExpanded`.
- [ ] **Step 3: Compilar.** Run: `make build`. Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 4: Verificarlo en la app.** Run: `make run`; capturar (a) una frase corta, (b) `Core/Fixtures/capturas/fuentes/understand-09-lista.html` abierta en el navegador, (c) `understand-10-tabla.html` con el panel en su ancho mínimo. Expected: (a) igual que antes; (b) título y pasos con sangría; (c) cuadrícula con scroll horizontal, sin desbordar el panel. Ver `macos-gui-testing-constraints` en la memoria si hace falta forzar la captura por el hook de depuración.
- [ ] **Step 5: Commit.**

```bash
git add App/UI/MarkdownBlocks.swift App/UI/CaptureCardView.swift
git commit -m "feat: la tarjeta de captura pinta títulos, listas y tablas"
```

---

### Task 4: Voz, historial y búsqueda en texto plano

**Files:**
- Modify: `App/Studio/EnglishSide.swift` (extensiones de `StoredCard` y `CaptureCard`)
- Modify: `App/AppState.swift:625-634` (`hear`)
- Modify: `App/Studio/HistoryRow.swift:20-24`
- Modify: `App/Studio/HistorySection.swift:19-22`
- Test: `AppTests/EnglishSideTests.swift`

**Interfaces:**
- Consumes: `CardMarkdown.plainText` (Task 1).
- Produces:
  - `extension CaptureCard { var spokenText: String }`: `CardMarkdown.plainText(englishText)`.
  - `extension StoredCard { var plainSource: String; var plainResult: String; func matches(search: String) -> Bool }`: `matches` es `localizedStandardContains` sobre `plainSource` o `plainResult`.
- `StoredCard.englishText` (lo que copia «Copiar el inglés») **no cambia**: copia el Markdown crudo, que conserva filas e ítems al pegarlo. Decisión mía, revisable.

- [ ] **Step 1: Escribir los tests que fallan** en `EnglishSideTests.swift`:

```swift
@Test func escucharUnaTablaNoLeeLosSimbolos() {
    let capture = CaptureCard(kind: .understand,
                              source: "| Plan | Price |\n|---|---|\n| Pro | $10 |",
                              result: "| Plan | Precio |\n|---|---|\n| Pro | 10 $ |",
                              why: [], vocab: [])
    #expect(capture.spokenText == "Plan, Price\nPro, $10")
}
@Test func laBusquedaEncuentraTextoConFormato() {
    let stored = card(origin: "screen", kind: "understand",
                      source: "- **Billed** annually", result: "- Facturado al año")
    #expect(stored.matches(search: "billed annually"))
    #expect(stored.plainSource == "Billed annually")
    #expect(!stored.matches(search: "monthly"))
}
```

- [ ] **Step 2: Comprobar que fallan.** Run: `make test-app`. Expected: no compila, faltan `spokenText`, `matches(search:)` y `plainSource`.
- [ ] **Step 3: Implementar** las extensiones en `EnglishSide.swift`. En `AppState.hear`, usar `card.spokenText` en vez de `card.englishText`. En `HistoryRow`, mostrar `card.plainSource` y `card.plainResult`; el `"(sin traducción)"` sigue mirando `card.result.isEmpty`. En `HistorySection.filtered`, usar `$0.matches(search: search)`.
- [ ] **Step 4: Comprobar que pasan.** Run: `make test-app` y `make test`. Expected: todo en verde.
- [ ] **Step 5: Commit.**

```bash
git add App/Studio/EnglishSide.swift App/AppState.swift App/Studio/HistoryRow.swift \
        App/Studio/HistorySection.swift AppTests/EnglishSideTests.swift
git commit -m "feat: la voz y el historial usan el texto sin Markdown"
```
