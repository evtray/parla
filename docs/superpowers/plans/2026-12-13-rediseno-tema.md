# Rediseño de Parla con el tema de la suite: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que Parla se vea como parte de la suite (gcmon, PrintVault): fichas «Negro puro», SF Pro y SF Mono,
componentes del tema, el ícono de cuatro cuadros, y Estudio con el layout «menú + lista + detalle».

**Architecture:** Las fichas, los radios, el espacio y los tonos del logo se escriben a mano (enfoque C) en
ParlaCore (`ThemeTokens.swift`, solo Foundation), donde `swift test` corre sin sandbox y puede compararlos con
`../tema/tema.json`. La app los convierte en `Color`/`NSColor`/`Font` dinámicos en `App/UI/Theme.swift`, arma
los componentes en `App/UI/Style/` y cambia de piel pantalla por pantalla. Estudio se rehace con una barra de
arriba propia, un menú lateral hecho a mano y dos columnas (lista y detalle) gobernadas por `StudioRouter`.

**Tech Stack:** Swift 6, SwiftUI (macOS 26.4), AppKit donde ya está, SwiftData, Swift Testing, xcodegen.
El tema: Python 3 en `Work/Free/tema`.

**Spec:** `docs/superpowers/specs/2026-12-13-rediseno-tema-design.md`

## Global Constraints

- Sin dependencias nuevas.
- El color de la app (los cuatro tonos naranja) solo en el ícono y en `BrandFigure`. El acento de la interfaz
  es la ficha `texto`.
- Rojo (`peligro`) y verde (`bien`) solo para lo que salió mal o bien, y siempre con texto.
- Nada en serif. Nada de `.thickMaterial`/`.regularMaterial` ni sombras dibujadas por la app en superficies
  propias (las de `SubtitleOverlay` y `SelectionOverlay` se quedan como están).
- SF Mono para números con unidad (fechas, horas, conteos, duraciones), etiquetas de sección e insignias;
  tamaños relativos a los estilos del sistema.
- Todo texto llega a AA (4,5:1) contra su fondo en oscuro y en claro.
- Nada de lo que hoy funciona se pierde (lista de la anti-meta del spec §2).
- Textos de la interfaz, comentarios y nombres de tests en español; tipos y funciones en inglés.
- `make test` (ParlaCore) y `make test-app` (app alojada) en verde al final de cada tarea. Un archivo nuevo en
  `App/` o `AppTests/` exige `make generate` (lo hace `make test-app`).
- No se corre `make install` hasta la Tarea 12.
- Para ver una vista sin `screencapture`: el test desechable con `ImageRenderer` que imprime el PNG en base64
  (memoria «render-swiftui-to-png»; `-only-testing:ParlaTests/<nombre>()` con paréntesis). El test se borra
  antes del commit. Para ver la app entera: `PARLA_APPEARANCE=dark|light` (DebugHooks).

## Review Focus

1. **Borrar la frase o el cuaderno que está elegido.** La selección se limpia y el detalle muestra su estado
   vacío; nunca se queda pintando un modelo borrado. → tests de `StudioRouter` en la Tarea 7.
2. **Cambiar de filtro con una frase elegida que no está en el filtro nuevo.** La selección se limpia. → Tarea 7.
3. **Abrir Estudio desde el menú emergente estando en un cuaderno.** «Historial» lleva a Todo; reabrir sin
   sección no mueve nada. → Tarea 7.
4. **Capturas largas en la lista y en el detalle** (párrafos, listas, tablas en Markdown). La fila corta a dos
   líneas del texto plano; el detalle hace scroll y pinta los bloques. → paso de vista de la Tarea 9.
5. **El panel blanco sobre una app blanca, en claro.** Se separa por el borde `lineaFuerte` y la sombra de
   ventana del sistema. → paso de vista de la Tarea 5.

---

### Task 1: Familia de Parla en el tema e ícono de la app

**Files:**
- Modify (repo del tema): `Work/Free/tema/tema.json`, `Work/Free/tema/salida/**`, `Work/Free/tema/galeria/index.html` (los genera el script)
- Create: `App/Parla.icon/` (copia de `Work/Free/tema/salida/marcas/parla/parla.icon/`)
- Delete: `App/Assets.xcassets/AppIcon.appiconset/`
- Modify: `project.yml` (línea `ASSETCATALOG_COMPILER_APPICON_NAME`)
- Modify: `App/UI/Theme.swift` (quitar `Palette.iconBackground`), `AppTests/ThemeTests.swift` (quitar `elTerracotaDelIconoNoServiriaParaTexto`)

**Interfaces:**
- Produces: los cuatro tonos de la familia `parla` en `tema.json`, que la Tarea 2 copia: `#B84A26`, `#E57856`, `#FEC1AD`, `#FDE3DB` (de adelante hacia atrás).

- [ ] **Step 1: Crear la familia en el tema**

```bash
cd /Users/edwinsandoval/Work/Free/tema
python3 tema.py nueva-marca parla '#B84A26' --nombre Parla
python3 tema.py revisar
python3 -m unittest discover -s pruebas -t .
```
Expected: sin aviso de parecido (tono 38°); `revisar` termina bien; las pruebas pasan; `salida/marcas/parla/`
tiene `logo.svg`, `parla.icns`, `parla.icon/`. Si los tonos que salen no son los de arriba, se usan los que
salgan y se anotan en el commit (la Tarea 2 los copia de `tema.json`).

- [ ] **Step 2: Commit en el tema**

```bash
git add -A && git commit -m "feat: familia de Parla"
```
(con la línea `Co-Authored-By` de siempre).

- [ ] **Step 3: Poner el ícono en Parla**

Copiar `salida/marcas/parla/parla.icon` a `App/Parla.icon` (la carpeta, sin tocarla), borrar
`App/Assets.xcassets/AppIcon.appiconset/` y cambiar en `project.yml` a `ASSETCATALOG_COMPILER_APPICON_NAME: Parla`
(como `PrintVault.icon` en `taller3d/project.yml`). Quitar `Palette.iconBackground` y su test.

- [ ] **Step 4: Comprobar que compila y que el ícono entra**

Run: `make build && /usr/libexec/PlistBuddy -c "Print CFBundleIconName" "$(xcodebuild -project Parla.xcodeproj -scheme Parla -configuration Debug -showBuildSettings 2>/dev/null | awk -F' = ' '/ BUILT_PRODUCTS_DIR/{print $2}')/Parla.app/Contents/Info.plist"`
Expected: `BUILD SUCCEEDED` y `Parla`.

- [ ] **Step 5: `make test-app` en verde y commit**

```bash
git add -A && git commit -m "build: el ícono de Parla sale del tema"
```

---

### Task 2: Las fichas del tema en ParlaCore

**Files:**
- Create: `Core/Sources/ParlaCore/ThemeTokens.swift`
- Test: `Core/Tests/ParlaCoreTests/ThemeTokensTests.swift`

**Interfaces:**
- Produces:
  - `public enum ColorMode: Sendable { case dark, light }`
  - `public enum ThemeToken: String, CaseIterable, Sendable` con `case fondo, fondoLateral, tarjeta, campo, campoTelefono, seleccion, hover, texto, texto2, texto3, linea, lineaFuerte, peligro, bordePeligro, bien, bordeBien, barra, barraEnCurso` (el `rawValue` es el `nombre` de `tema.json`) y `public func hex(_ mode: ColorMode) -> UInt32`.
  - `public enum ThemeContrast { public static func ratio(_ a: UInt32, _ b: UInt32) -> Double }` (WCAG).
  - `public enum ThemeRadius { public static let insignia = 4.0, campo = 6.0, aviso = 8.0, recuadro = 10.0, tarjeta = 12.0 }`
  - `public enum ThemeSpacing { public static let s2 = 2.0, s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0, s24 = 24.0, s32 = 32.0 }`
  - `public enum BrandTones { public static let front: [UInt32] }` — de adelante hacia atrás: `0xB84A26, 0xE57856, 0xFEC1AD, 0xFDE3DB` (o los de la Tarea 1).

- [ ] **Step 1: Escribir los tests**

```swift
import Foundation
import Testing
@testable import ParlaCore

/// `tema/tema.json`, buscando una carpeta `tema` hermana hacia arriba desde este archivo
/// (sirve igual desde el repo que desde un worktree en `.claude/worktrees/`).
func temaJSON() -> URL? { /* sube por #filePath hasta encontrar <padre>/tema/tema.json */ }

@Test(arguments: [ThemeToken.texto, .texto2, .texto3, .peligro, .bien])
func elTextoLlegaAAA(_ token: ThemeToken) {
    for mode in [ColorMode.dark, .light] {
        for fondo in [ThemeToken.fondo, .tarjeta] {
            #expect(ThemeContrast.ratio(token.hex(mode), fondo.hex(mode)) >= 4.5)
        }
    }
}

@Test func negroSobreBlancoEsVeintiuno() {
    #expect(abs(ThemeContrast.ratio(0x000000, 0xFFFFFF) - 21) < 0.01)
}

@Test func elAcentoEsElTexto() {
    #expect(ThemeToken.texto.hex(.light) == 0x0A0A0A)
    #expect(ThemeToken.texto.hex(.dark) == 0xF5F5F5)
    #expect(ThemeToken.fondo.hex(.dark) == 0x000000)
}

@Test(.enabled(if: temaJSON() != nil, "No está ../tema: no se compara con el tema"))
func lasFichasSonLasDelTema() throws {
    // Lee `fichas` de tema.json: cada `nombre` existe como ThemeToken, con el mismo hex en `oscuro` y `claro`;
    // y cada ThemeToken está en tema.json.
}

@Test(.enabled(if: temaJSON() != nil, "No está ../tema: no se compara con el tema"))
func losTonosDelLogoSonLosDelTema() throws {
    // `familias` → la de `clave` "parla": sus `tonos` == BrandTones.front.
}
```

- [ ] **Step 2: Correr y ver que falla**

Run: `make test`
Expected: no compila (`ThemeToken` no existe).

- [ ] **Step 3: Escribir `ThemeTokens.swift`** con los valores del spec §6 (los de `tema.json`, copiados a mano).

- [ ] **Step 4: Correr y ver que pasa, sin saltar la comparación**

Run: `make test 2>&1 | grep -E "lasFichasSonLasDelTema|losTonosDelLogo|passed|failed"`
Expected: los dos tests de comparación aparecen como pasados (no «skipped»).

- [ ] **Step 5: Commit**

```bash
git add Core && git commit -m "feat: las fichas del tema en ParlaCore, comparadas con tema.json"
```

---

### Task 3: `Theme` nuevo en la app y fuera la serif y el naranja

Cambio mecánico para que todo compile con el tema nuevo; el rediseño de cada pantalla viene después.

**Files:**
- Modify: `App/UI/Theme.swift` (se reescribe)
- Modify: `App/Assets.xcassets/AccentColor.colorset/Contents.json`
- Modify: `AppTests/ThemeTests.swift` (se reescribe)
- Modify (solo reemplazos): `App/UI/InterlinearView.swift`, `App/UI/CaptureCardView.swift`, `App/Studio/StudioView.swift`, `App/Studio/SetupBanner.swift`, `App/Studio/HistoryRow.swift`, `App/Studio/NotebookDetailView.swift`, `App/Listening/ListeningTextView.swift`, `App/Listening/ListeningView.swift`, `App/MenuBar/LastPhraseView.swift`, `App/MenuBar/ModeTile.swift`, `App/Setup/SetupIssueRow.swift`, `App/Welcome/WelcomeView.swift`, `App/Live/LivePanelView.swift`

**Interfaces:**
- Consumes: `ThemeToken`, `ColorMode`, `ThemeRadius`, `ThemeSpacing`, `BrandTones` (Tarea 2).
- Produces (en `App/UI/Theme.swift`):
  - `extension Color { static func theme(_ token: ThemeToken) -> Color }` — dinámico, sigue la apariencia (como `Color.estilo` del tema: `NSColor(name:dynamicProvider:)`).
  - `extension NSColor { static func theme(_ token: ThemeToken) -> NSColor }` — el mismo, para AppKit.
  - `extension Color { init(hex: UInt32) }` — para `BrandFigure`.
  - `extension Font { static func figure(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font; static var label: Font }` — SF Mono; `label` es `caption2` monoespaciada de peso medio (etiquetas e insignias).
  - `enum Theme` deja de tener `accent`, `onAccent`, `english`, `Palette`, `RGB`, `contrastRatio`.

- [ ] **Step 1: Reescribir `ThemeTests.swift`**

```swift
@Test func elAcentoDelCatalogoEsLaFichaTexto() throws {
    // NSColor(named: "AccentColor") resuelto en .aqua == 0x0A0A0A y en .darkAqua == 0xF5F5F5
}
@Test func lasFichasCambianConLaApariencia() {
    // NSColor.theme(.fondo) resuelto en .darkAqua == 0x000000 y en .aqua == 0xFFFFFF
}
```

- [ ] **Step 2: Correr y ver que falla**

Run: `make test-app`
Expected: no compila (`NSColor.theme` no existe).

- [ ] **Step 3: Reescribir `Theme.swift` y el `AccentColor`** (`0x0A`,`0x0A`,`0x0A` universal; `0xF5`,`0xF5`,`0xF5` en oscuro).

- [ ] **Step 4: Reemplazos en las vistas**

- `Theme.english(x)` → `.system(x)`; `.system(…, design: .serif)` → `.system(…)`.
- `ListeningTextView.font` → `NSFont.systemFont(ofSize: 18)`; borrar el comentario de la serif.
- `Theme.accent` → `Color.theme(.texto)`; `Theme.onAccent` → `Color.theme(.fondo)`.
- `Theme.accent.opacity(…)` como fondo → `Color.theme(.seleccion)`.

- [ ] **Step 5: Comprobar**

Run: `make test-app && grep -rn "serif\|Theme\.accent\|onAccent\|Theme\.english" App`
Expected: `TEST SUCCEEDED` y el grep no encuentra nada.

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: Theme con las fichas del tema; fuera la serif y el acento naranja"
```

---

### Task 4: Los componentes

**Files:**
- Create: `App/UI/Style/Brand.swift`, `App/UI/Style/Badge.swift`, `App/UI/Style/Buttons.swift`, `App/UI/Style/Surfaces.swift`, `App/UI/Style/Rows.swift`, `App/UI/Style/Fields.swift`
- Test: `AppTests/StyleTests.swift`

**Interfaces:**
- Consumes: Tarea 3.
- Produces (los valores, los del tema: `plantillas/componentes.css` y `taller3d/App/Shared/Estilo/`):
  - `Brand.swift`: `struct BrandFigure: View { var side: CGFloat = 18 }` (cuatro `Rectangle` de `12 * side/24` en (0,0), (4,4), (8,8), (12,12), dibujados de atrás hacia adelante con `BrandTones.front` al revés); `struct BrandMark: View` (figura de 18 y «parla» en SF Mono seminegrita, `@ScaledMetric` 12,5, `texto`).
  - `Badge.swift`: `struct Badge: View { enum Tone { case normal, strong, danger, good, filled }; init(_ text: String, tone: Tone = .normal, systemImage: String? = nil, showsDot: Bool = false) }` y `extension Badge.Tone { var ink: ThemeToken; var border: ThemeToken; var fill: ThemeToken? }`.
  - `Buttons.swift`: `struct PrimaryButtonStyle: ButtonStyle` (`.buttonStyle(.primary)`), `struct OutlineButtonStyle: ButtonStyle` (`.buttonStyle(.outline)`), `struct IconButton: View { init(_ systemImage: String, help: String, size: CGFloat = 34, isOn: Bool = false, action: @escaping () -> Void) }`, `struct ActionSeparator: View` (1 × 20, `lineaFuerte`). Desactivados al 40 %.
  - `Surfaces.swift`: `extension View { func box(radius: CGFloat = ThemeRadius.recuadro, fill: ThemeToken = .tarjeta) -> some View }`; `struct SectionLabel: View { init(_ text: String) }` (MAYÚSCULAS, `Font.label`, `tracking` 0,08 em, `texto3`); `struct Banner<Trailing: View>: View { enum Tone { case normal, danger }; init(tone: Tone = .normal, systemImage: String? = nil, @ViewBuilder content: () -> some View, @ViewBuilder trailing: () -> Trailing) }` (y un `init` sin `trailing`); `struct EmptyLine: View { init(_ text: String) }`.
  - `Rows.swift`: `extension View { func selectableRow(isSelected: Bool) -> some View }` (fondo `seleccion` si elegida, `hover` bajo el puntero, barra de 2 pt `texto` a la izquierda si elegida, línea `linea` arriba).
  - `Fields.swift`: `struct SearchField: View { init(_ prompt: String, text: Binding<String>) }`; `struct FilterPills<Value: Hashable>: View { init(_ options: [(value: Value, label: String)], selection: Binding<Value>) }`.

- [ ] **Step 1: Escribir los tests**

```swift
@Test func losTonosDeLaInsigniaSonLosDelTema() {
    #expect(Badge.Tone.normal.ink == .texto2 && Badge.Tone.normal.border == .lineaFuerte)
    #expect(Badge.Tone.strong.ink == .texto && Badge.Tone.strong.border == .texto3)
    #expect(Badge.Tone.danger.ink == .peligro && Badge.Tone.danger.border == .bordePeligro)
    #expect(Badge.Tone.good.ink == .bien && Badge.Tone.good.border == .bordeBien)
    #expect(Badge.Tone.filled.ink == .fondo && Badge.Tone.filled.fill == .texto)
    #expect(Badge.Tone.normal.fill == nil)
}
```

- [ ] **Step 2: `make test-app` y ver que falla** (no compila).

- [ ] **Step 3: Escribir los seis archivos.**

- [ ] **Step 4: `make test-app` en verde.**

- [ ] **Step 5: Verlos**

Un test desechable pinta en oscuro y en claro: `BrandMark`, los cinco `Badge`, `ESCUCHANDO` con punto, un `Banner` normal y uno de peligro, `SectionLabel`, `EmptyLine`, `FilterPills`, dos filas con `selectableRow` (una elegida) y un `box()`. Para los botones, el camino de `NSHostingView` de la memoria. Comparar con `galeria/index.html` del tema. Borrar el test.

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: componentes del tema: insignia, botones, recuadro, franja, filas, buscador y filtros"
```

---

### Task 5: Panel flotante, tarjetas y barra de confirmar

**Files:**
- Modify: `App/UI/PanelChrome.swift`, `App/UI/PanelView.swift`, `App/UI/QueueView.swift`, `App/UI/CardView.swift`, `App/UI/CardParts.swift`, `App/UI/CaptureCardView.swift`, `App/UI/InterlinearView.swift`, `App/Capture/ConfirmBar.swift`, `App/Live/LivePanelView.swift`, `App/Live/LiveSetupFlow.swift`

**Interfaces:**
- Consumes: Tareas 3 y 4.
- Produces: `struct CaptureBlocksView: View { init(source: String, result: String, kind: CaptureKind, side: EnglishSide) }` en `App/UI/CaptureBlocksView.swift`, sacada de `CaptureCardView.blocks(_:side:)` y `result(_:isEnglish:)` (el original, la etiqueta del caso y el resultado con su barra de 2 pt `texto`). La Tarea 9 la usa en el detalle del historial. `panelCard()` desaparece (lo reemplaza `box(radius: ThemeRadius.tarjeta)`).

- [ ] **Step 1: `PanelChrome`** — fondo `Color.theme(.fondo)` sólido, borde de 1 pt `lineaFuerte`, esquinas `ThemeRadius.tarjeta`; sin `.thickMaterial`, sin el doble filo ni el fondo teñido de la cabecera; debajo de la cabecera una línea `linea`. `PanelIconButton` → `IconButton(…, size: 24)`. `ListeningBadge` → `Badge("ESCUCHANDO", tone: .strong, showsDot: true)` con la etiqueta de accesibilidad «Escuchando».
- [ ] **Step 2: Errores y avisos** — `PanelView` y `LiveSetupFlow`: texto `.red` → `Banner(tone: .danger)`; `.orange` → `Color.theme(.texto2)`. `QueueView`: fondo `.tint` → `box()`; `.orange` → `texto2`.
- [ ] **Step 3: Tarjetas** — `CardView`/`CaptureCardView`: `.panelCard()` → `.box(radius: ThemeRadius.tarjeta)`; lo dicho en español en `texto3`; `WhyList` en `texto2`; `VocabChips` → `Badge` normal con `.help(meaning)`; «Nada que corregir» en `bien` (ya lleva texto); `section(…)` → `SectionLabel`; `HeaderButton` → `IconButton(size: 24)`; extraer `CaptureBlocksView`. `InterlinearView`: el original en `texto2`, el resultado en `texto` con peso medio.
- [ ] **Step 4: `ConfirmBar`** — como el panel: `fondo` sólido y borde `lineaFuerte`.
- [ ] **Step 5: Comprobar**

Run: `make test-app && grep -n "Material\|\.red\b\|\.orange\|\.green\|\.tint" App/UI App/Capture/ConfirmBar.swift App/Live`
Expected: verde, y el grep vacío.

- [ ] **Step 6: Verlo** — test desechable: `PanelChrome` con una `CardView` lista, una de error y una `CaptureCardView` abierta (Bloques e Intercalado), en oscuro y en claro, sobre un fondo blanco (Review Focus 5). Borrar el test.
- [ ] **Step 7: Commit**

```bash
git add -A && git commit -m "feat: panel flotante y tarjetas con el tema"
```

---

### Task 6: Menú emergente, bienvenida y escucha

**Files:**
- Modify: `App/MenuBar/MenuBarPopover.swift`, `App/MenuBar/ModeTile.swift`, `App/MenuBar/NoticeRows.swift`, `App/MenuBar/LastPhraseView.swift`, `App/Setup/SetupIssueRow.swift`, `App/Welcome/WelcomeView.swift`, `App/Listening/ListeningView.swift`

**Interfaces:**
- Consumes: Tareas 3 y 4. `ModeTileModel` no cambia (sus tests siguen).

- [ ] **Step 1: Menú emergente** — `ModeTile` activo: relleno `texto`, letra `fondo`; inactivo: `box()` con borde `linea`. Avisos: `box()`; íconos `texto2` (los de error, `peligro`). «Traducir N frases» → `.buttonStyle(.primary)`. Pie: «Abrir Estudio» → `.outline`; Ajustes y Salir → `IconButton`. «Elegir otro recuadro…» y «y N más» → texto `texto2` subrayado.
- [ ] **Step 2: Bienvenida** — `ProgressDots`: hecho `texto`, por hacer `lineaFuerte`. Íconos `texto`. El botón de avanzar → `.primary`. `.orange` → `peligro` si es error, `texto2` si no. Marcas verdes → `bien` con su texto. Recuadro del atajo con borde `texto`.
- [ ] **Step 3: Escucha** — el botón de repetir → `IconButton(…, isOn: player.isRepeating)`.
- [ ] **Step 4: Comprobar**

Run: `make test-app && grep -rn "\.orange\|\.green\|\.red\b\|\.tint\|Material" App/MenuBar App/Welcome App/Listening App/Setup`
Expected: verde, grep vacío.

- [ ] **Step 5: Verlo** — `make run` con `PARLA_OPEN_MENU=1 PARLA_APPEARANCE=dark` (y `light`), o test desechable del popover; la bienvenida en sus cuatro pasos.
- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: menú emergente, bienvenida y escucha con el tema"
```

---

### Task 7: Lo que se elige en Estudio (`StudioRouter`)

**Files:**
- Modify: `App/Studio/StudioRouter.swift`, `App/Studio/HistorySection.swift` (solo `HistoryFilter`; o moverlo a `App/Studio/HistoryFilter.swift`)
- Test: `AppTests/StudioRouterTests.swift`, `AppTests/HistoryFilterTests.swift`

**Interfaces:**
- Consumes: `NotebookListEntry` (`App/Studio/NotebooksSection.swift`).
- Produces:
  - `HistoryFilter`: `case all, voice, screen, system, favorites` (labels «Todo», «Voz», «Capturas», «Subtítulos», «Favoritas»); `func includes(origin: String, isFavorite: Bool) -> Bool`; `var symbol: String`. Se quita la combinación con `favoritesOnly`.
  - `static func HistoryFilter.counts(_ cards: [(origin: String, isFavorite: Bool)]) -> [HistoryFilter: Int]`.
  - `enum StudioDestination: Hashable { case history(HistoryFilter), notebook(NotebookListEntry), settings }`.
  - `StudioRouter`: `var destination: StudioDestination = .history(.all)`; `var selectedCard: UUID?`; `var selectedLine: UUID?`; `func open(_ section: StudioSection?)` (se queda para `WindowCoordinator.showStudio` y el menú emergente); `func select(_ destination: StudioDestination)`; `func cardDeleted(_ id: UUID)`; `func notebookDeleted(_ id: UUID)`. `StudioSection` se queda con `history`, `notebooks`, `settings`.

- [ ] **Step 1: Escribir los tests** (reemplazan los de hoy)

```swift
@Test @MainActor func estudioAbreEnTodo() { #expect(StudioRouter().destination == .history(.all)) }

@Test @MainActor func abrirEnAjustes() {
    let r = StudioRouter(); r.open(.settings); #expect(r.destination == .settings)
}

@Test @MainActor func abrirElHistorialDesdeUnCuadernoLlevaATodo() {
    let r = StudioRouter(); r.select(.notebook(.none)); r.open(.history)
    #expect(r.destination == .history(.all))
}

@Test @MainActor func abrirElHistorialEstandoEnUnFiltroLoDeja() {
    let r = StudioRouter(); r.select(.history(.voice)); r.open(.history)
    #expect(r.destination == .history(.voice))
}

@Test @MainActor func reabrirSinSeccionNoTeMueve() {
    let r = StudioRouter(); r.select(.notebook(.none)); r.open(nil)
    #expect(r.destination == .notebook(.none))
}

@Test @MainActor func abrirCuadernosVaASinCuaderno() {
    // «Sin cuaderno» siempre existe; el router no conoce los cuadernos guardados.
    let r = StudioRouter(); r.open(.notebooks); #expect(r.destination == .notebook(.none))
}

@Test @MainActor func cambiarDeDestinoLimpiaLaSeleccion() {
    let r = StudioRouter(); r.selectedCard = UUID(); r.selectedLine = UUID()
    r.select(.history(.screen))
    #expect(r.selectedCard == nil && r.selectedLine == nil)
}

@Test @MainActor func borrarLaFraseElegidaLimpiaLaSeleccion() {
    let id = UUID(); let r = StudioRouter(); r.selectedCard = id
    r.cardDeleted(UUID()); #expect(r.selectedCard == id)
    r.cardDeleted(id); #expect(r.selectedCard == nil)
}

@Test @MainActor func borrarElCuadernoElegidoVuelveAlHistorial() {
    let id = UUID(); let r = StudioRouter(); r.select(.notebook(.notebook(id)))
    r.notebookDeleted(id); #expect(r.destination == .history(.all))
}
```

En `HistoryFilterTests.swift`, en lugar de los tests de la combinación:

```swift
@Test func favoritasIncluyeCualquierOrigenMarcado() {
    #expect(HistoryFilter.favorites.includes(origin: "screen", isFavorite: true))
    #expect(!HistoryFilter.favorites.includes(origin: "voice", isFavorite: false))
}
@Test func losConteosSonPorFiltro() {
    let c = HistoryFilter.counts([("voice", true), ("voice", false), ("screen", false), ("system", true)])
    #expect(c[.all] == 4 && c[.voice] == 2 && c[.screen] == 1 && c[.system] == 1 && c[.favorites] == 2)
}
```

- [ ] **Step 2: `make test-app` y ver que falla.**
- [ ] **Step 3: Implementar.** `HistorySection` deja de usar `favoritesOnly` (se rehace en la Tarea 9; aquí basta con que compile filtrando por `router.destination`).
- [ ] **Step 4: `make test-app` en verde.**
- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: StudioRouter guarda el destino y la selección de Estudio"
```

---

### Task 8: El marco de Estudio: ventana, barra de arriba y menú lateral

**Files:**
- Modify: `App/Windows/WindowCoordinator.swift` (`makeStudioWindow`)
- Modify: `App/Studio/StudioView.swift` (se reescribe)
- Create: `App/Studio/StudioSidebar.swift`, `App/Studio/NotebookEditorSheet.swift`
- Modify: `App/Studio/SetupBanner.swift`

**Interfaces:**
- Consumes: `StudioRouter`, `StudioDestination`, `HistoryFilter.counts` (Tarea 7); `BrandMark`, `SectionLabel`, `selectableRow`, `Banner`, `IconButton` (Tarea 4); `NotebookStore.createNotebook(name:about:)`, `updateNotebook(_:name:about:)`, `deleteNotebook(_:)`; `NotebookList.entries(_:)`.
- Produces: `struct NotebookEditorSheet: View { init(notebook: Notebook?, store: NotebookStore, onDone: @escaping () -> Void) }` — crear (con `nil`) o editar nombre y «De qué trata», con el `prompt` de hoy («Ej.: RPG de fantasía; Maren es la capitana…»). El contenido a la derecha del menú lo ponen las Tareas 9 a 11; aquí, un marcador por destino.

- [ ] **Step 1: La ventana** — `setContentSize(1100 × 680)`, `center()` y después `setFrameAutosaveName("Estudio")` (como «Escuchar»). Barra de título transparente con el contenido debajo (`titlebarAppearsTransparent`, `.fullSizeContentView`, título oculto), y `minSize` 760 × 520. Si se quita `sceneBridgingOptions = [.toolbars]`, la barra de herramientas de SwiftUI desaparece: nada de Estudio debe seguir usando `.toolbar` ni `.searchable`.
- [ ] **Step 2: `StudioView`** — barra de arriba de 44 pt a lo ancho (deja sitio a los semáforos; `BrandMark` a su derecha; arrastra la ventana con `WindowDragGesture`) y línea `linea`; debajo, el `SetupBanner` (rehecho con `Banner`) y un `HStack` con `StudioSidebar` (170 pt) y el contenido. `⌘,` sigue abriendo Ajustes. Fondo `fondo`.
- [ ] **Step 3: `StudioSidebar`** — fondo `fondoLateral`, línea `linea` a la derecha. `SectionLabel("Historial")` y una fila por `HistoryFilter` con su ícono, su nombre y el conteo en `Font.figure(.caption)` `texto3`. `SectionLabel("Cuadernos")` con un `IconButton("plus", help: "Nuevo cuaderno", size: 20)` a la derecha; una fila por `NotebookList.entries` con el conteo de líneas guardadas; menú contextual en cada cuaderno (no en «Sin cuaderno»): «Editar…» (abre `NotebookEditorSheet`) y «Borrar…» con la confirmación de hoy («¿Borrar «nombre» y todas sus líneas?») y `router.notebookDeleted(id)`. Abajo y aparte, Ajustes. La fila elegida con `selectableRow`. Sin plegado a íconos.
- [ ] **Step 4: Comprobar** — `make test-app` en verde; test desechable o `make run` + `PARLA_APPEARANCE` para ver la barra y el menú en los dos modos.
- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: Estudio con barra de la marca y menú lateral del tema"
```

---

### Task 9: Historial: lista y detalle

**Files:**
- Modify: `App/Studio/HistorySection.swift` (se reescribe: lista + detalle)
- Create: `App/Studio/HistoryDetail.swift`
- Modify: `App/Studio/HistoryRow.swift` (se reescribe como fila del tema)
- Test: `AppTests/HistoryDetailTests.swift`

**Interfaces:**
- Consumes: `StudioRouter.destination/selectedCard/cardDeleted` (Tarea 7); `CaptureBlocksView` (Tarea 5); `SearchField`, `selectableRow`, `Badge`, `IconButton`, `ActionSeparator`, `.primary`, `EmptyLine` (Tarea 4); `StoredCard.plainEnglishText`, `plainOtherText`, `englishText`, `englishSide`, `matches(search:)`, `CardOriginStyle.name(origin:kind:)`.
- Produces: `enum HistoryDetailHeader { static func label(origin: String, kind: String?, date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String }` y `static func badge(origin: String) -> String` (`VOZ`, `CAPTURA`, `SUBTÍTULO`).

- [ ] **Step 1: Escribir los tests**

```swift
@Test func laEtiquetaDelDetalleLlevaOrigenFechaYHora() {
    let date = ISO8601DateFormatter().date(from: "2026-12-13T20:32:00Z")!
    let label = HistoryDetailHeader.label(origin: "voice", kind: nil, date: date,
                                          locale: Locale(identifier: "es_ES"),
                                          timeZone: TimeZone(identifier: "America/Guatemala")!)
    #expect(label == "VOZ · 13 DIC 2026 · 14:32")
}
@Test func laEtiquetaDeUnaCapturaLlevaSuCaso() {
    let label = HistoryDetailHeader.label(origin: "screen", kind: CaptureKind.translate.rawValue, date: .now)
    #expect(label.hasPrefix(CaptureKind.translate.title.uppercased() + " · "))
}
@Test func laInsigniaDeLaFilaEsElOrigen() {
    #expect(HistoryDetailHeader.badge(origin: "voice") == "VOZ")
    #expect(HistoryDetailHeader.badge(origin: "screen") == "CAPTURA")
    #expect(HistoryDetailHeader.badge(origin: "system") == "SUBTÍTULO")
}
```

- [ ] **Step 2: `make test-app` y ver que falla.**
- [ ] **Step 3: La lista** (mínimo 260 pt, ideal 320, línea a la derecha): `SearchField("Buscar en tus frases")`; filas con `plainEnglishText` (máximo dos líneas, SF Pro peso medio), una línea `texto3` con `plainOtherText` (una línea) y la fecha en `Font.figure(.caption)`, a la derecha el `Badge` del origen y una estrella si es favorita; `selectableRow(isSelected:)`; el clic elige (`router.selectedCard`). Menú contextual de hoy: Escuchar, Copiar el inglés, Borrar… con su confirmación; al borrar, `router.cardDeleted(id)`. Estados vacíos con `EmptyLine`: «Tus frases aparecerán aquí.», «Nada con este filtro.», «Nada coincide con “…”.».
- [ ] **Step 4: El detalle** (`ScrollView`, márgenes 28 × 34): `HistoryDetailHeader.label` en `Font.label` `texto3`; el inglés en `.title2` seminegrita (`plainEnglishText` si es corto; si es una captura con estructura, el bloque grande va en `CaptureBlocksView` abajo y el título es la primera línea); el otro texto en `texto2`; acciones: `Button("Escuchar")` `.primary` (`onHear`), `IconButton("doc.on.doc", help: "Copiar el inglés")`, `IconButton("star", help:…, isOn: card.isFavorite)`, `ActionSeparator()`, `IconButton("trash", help: "Borrar…")`. Debajo: el porqué en `texto2`, el vocabulario como `Badge`, y en una captura `CaptureBlocksView`. Sin frase elegida: `EmptyLine("Elige una frase.")`.
- [ ] **Step 5: `make test-app` en verde.**
- [ ] **Step 6: Verlo** — con frases de voz, una captura larga con tabla (Review Focus 4) y un subtítulo, en los dos modos.
- [ ] **Step 7: Commit**

```bash
git add -A && git commit -m "feat: historial de Estudio con lista y detalle"
```

---

### Task 10: Cuadernos: lista de líneas y detalle

**Files:**
- Create: `App/Studio/NotebookColumns.swift` (lista de líneas + detalle de una línea)
- Delete: `App/Studio/NotebookDetailView.swift`; de `App/Studio/NotebooksSection.swift` se queda solo lo que no es vista (`NotebookListEntry`, `NotebookList`, `ExpressionHighlight`), renombrado a `App/Studio/NotebookList.swift`
- Test: `AppTests/NotebookListTests.swift` (sigue igual)

**Interfaces:**
- Consumes: `StudioRouter.destination == .notebook(entry)` y `selectedLine` (Tarea 7); `NotebookStore.unsave(line:)`, `neighbors(ofLine:)`; `ExpressionHighlight.ranges(of:in:)`; `FilterPills`, `SearchField`, `selectableRow`, `.outline`, `EmptyLine` (Tarea 4).

- [ ] **Step 1: La lista** — arriba `FilterPills` con `Guardadas` / `Todas` (hoy «Ver todas las líneas», por defecto Guardadas) y `SearchField("Buscar en el cuaderno")` (sobre `english` y `spanish`); el mismo `@Query` por `(notebookID, showsAll)` que `NotebookLinesList`; filas con el inglés (dos líneas) y el español o «sin traducir» en `texto3`; `selectableRow`; clic → `router.selectedLine`. Vacíos: «Todavía no hay líneas guardadas.» / «Todavía no hay líneas.».
- [ ] **Step 2: El detalle** — línea anterior y siguiente en `texto3` (`neighbors(ofLine:)`); el inglés en `.title2` con las expresiones subrayadas y en seminegrita `texto` (sin color); el español; cada expresión «**frase**: significado» en `texto2`; si está guardada, `Button("Quitar")` `.outline` (`unsave`; si la lista es Guardadas, la selección se limpia). Sin línea elegida: `EmptyLine("Elige una línea.")`.
- [ ] **Step 3: Comprobar** — `make test-app` en verde; crear, editar (nombre y «De qué trata»), borrar un cuaderno y quitar una línea a mano.
- [ ] **Step 4: Commit**

```bash
git add -A && git commit -m "feat: cuadernos de Estudio en el menú lateral con lista y detalle"
```

---

### Task 11: Ajustes con el layout del tema

**Files:**
- Modify: `App/Studio/SettingsSection.swift`

**Interfaces:**
- Consumes: `box()`, `SectionLabel`, `.primary` (Tarea 4).

- [ ] **Step 1: Rehacer el cuerpo** — fuera el `Form`; un `ScrollView` con una columna (máximo 640 pt, margen 28 × 34, separación 12) de `box()`, uno por sección de hoy y en el mismo orden: Clave de la API de Anthropic, Modelo, Lectura en vivo, Cuándo traducir, Audio, Voz, Subtítulos, Atajo, Bienvenida. Cada uno con su `SectionLabel` y filas «etiqueta en `texto2` (120 pt) | control». Los controles (`Picker`, `Toggle`, `KeyboardShortcuts.Recorder`, el campo de la clave) se quedan como están. El botón que guarda la clave es el `.primary` de la pantalla.
- [ ] **Step 2: Comprobar** — `make test-app` en verde (los tests de Preferences y APIKeyEntry no cambian); verla en los dos modos; cambiar un ajuste de cada sección y comprobar que se guarda.
- [ ] **Step 3: Commit**

```bash
git add -A && git commit -m "feat: Ajustes con recuadros del tema"
```

---

### Task 12: Repaso final

**Files:**
- Modify: lo que salga del repaso; `README.md` (el párrafo de **Estudio**: filtros en el menú lateral, cuadernos ahí, detalle a la derecha)

- [ ] **Step 1: Barrido**

Run: `grep -rn "serif\|Material\|\.orange\|\.red\b\|\.green\|\.blue\|\.tint\|accentColor\|shadow(\|panelCard\|Theme\.accent" App`
Expected: solo `App/Subtitles/SubtitleOverlay.swift` y `App/Capture/SelectionOverlay.swift`.

- [ ] **Step 2: Pruebas**

Run: `make test && make test-app`
Expected: los dos en verde; en `make test`, `lasFichasSonLasDelTema` y `losTonosDelLogoSonLosDelTema` pasan (no se saltan).

- [ ] **Step 3: A mano, en oscuro y en claro** (`make run` con `PARLA_APPEARANCE`): panel de voz, captura (Bloques e Intercalado), lectura en vivo, subtítulos, escucha, menú emergente, bienvenida, Estudio (los cinco filtros, un cuaderno, Ajustes). Revisar la lista de la anti-meta «perder algo que hoy funciona» del spec §2 una por una. Comparar Estudio con gcmon y PrintVault abiertos al lado.
- [ ] **Step 4: README y commit**

```bash
git add -A && git commit -m "docs: el README describe Estudio rediseñado"
```

- [ ] **Step 5: `make install`** (sin sandbox; comprobar la fecha de `/Applications/Parla.app`, memoria «make-install-sandbox»).
