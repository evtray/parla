# Confirmar la captura — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que la región de una captura no se envíe al soltar el ratón, sino al confirmarla con Enter o «Traducir», y que arrastrar otra vez la rehaga.

**Architecture:** Una máquina de estados pura (`RegionSelection`) decide qué hace cada evento (soltar, clic, Enter, Esc); la capa (`OverlayWindow`/`SelectionView`) solo traduce eventos, dibuja el recuadro y una barra SwiftUI. La capa recibe `confirming`: la captura la usa con confirmación; la lectura en vivo, sin ella (como hoy).

**Tech Stack:** Swift 6, AppKit, SwiftUI (`NSHostingView`), Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-08-captura-confirmar-design.md`

## Global Constraints

- Código, comentarios, nombres de tests, commits y textos en español; los tests con nombres en frase (`@Test func elEnterConfirmaElRecuadro()`).
- Textos exactos de la barra: «Traducir ↩», «Cancelar esc», «arrastra para rehacer».
- Umbral de región: ancho y alto ≥ 4 puntos (el de hoy).
- Teclas: Esc = 53, Return = 36, Enter del teclado numérico = 76.
- `make install`, `make run` y abrir Parla los hace Edwin; ningún agente los corre. Nunca se escribe la clave de la API.
- Los tests alojados no abren la base real (Task 1). Hasta que Task 1 esté hecha, no se corre `make test-app` completo.
- Commits terminan con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Sin dependencias nuevas.

## Review Focus

1. Return con el botón «Traducir» enfocado: AppKit puede entregar la tecla al botón y a la ventana; debe confirmarse una sola vez (test en Task 3).
2. Recuadro pegado al borde inferior de la pantalla: la barra va encima, no fuera de la pantalla (test en Task 2).
3. Recuadro casi a pantalla completa: ni debajo ni encima cabe; la barra va dentro del recuadro, abajo (test en Task 2).
4. Clic sobre la barra: no debe empezar un arrastre ni borrar el recuadro (test en Task 3).
5. Lectura en vivo: su selección termina al soltar, como hoy (test en Task 3).

---

### Task 1: los tests alojados no abren la base real

En `main`, `Persistence.container` abre la base real del usuario también cuando la app corre como anfitriona de `make test-app`.

**Files:**
- Modify: `App/Store/Persistence.swift`
- Test: `AppTests/PersistenceHostTests.swift` (crear)

**Interfaces:**
- Produces: `Persistence.isRunningTests: Bool` (lee `XCTestConfigurationFilePath` del entorno).

- [ ] **Step 1: Test**

```swift
@Test func laAppAnfitrionaDeLosTestsNoAbreLaBaseReal() {
    #expect(Persistence.isRunningTests)
    #expect(Persistence.container.configurations.allSatisfy { $0.isStoredInMemoryOnly })
}
```

- [ ] **Step 2:** `xcodebuild -project Parla.xcodeproj -scheme Parla -destination 'platform=macOS' test -only-testing:'ParlaTests/laAppAnfitrionaDeLosTestsNoAbreLaBaseReal()'` → no compila (`isRunningTests` no existe). No se corre más que este test.
- [ ] **Step 3:** en `container`, si `isRunningTests`, `makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))` antes de cualquier otra cosa; comentario de por qué.
- [ ] **Step 4:** el mismo comando → PASS. Luego `make test-app` y `make test` completos → PASS.
- [ ] **Step 5:** commit `fix: los tests de la app no abren la base real`.

### Task 2: `RegionSelection` y la posición de la barra

**Files:**
- Create: `App/Capture/RegionSelection.swift`
- Test: `AppTests/RegionSelectionTests.swift`

**Interfaces:**
- Produces:
  - `struct RegionSelection { init(confirming: Bool); private(set) var region: CGRect?; mutating func dragEnded(_ candidate: CGRect?) -> Outcome; func confirm() -> Outcome; func cancel() -> Outcome }`
  - `enum RegionSelection.Outcome: Equatable { case keepOpen, finish(CGRect?) }`
  - `static func RegionSelection.isRegion(_ rect: CGRect?) -> Bool` (≥ 4 × 4)
  - `static func RegionSelection.barOrigin(for selection: CGRect, barSize: CGSize, in bounds: CGRect, gap: CGFloat = 8) -> CGPoint` — coordenadas de AppKit (y hacia arriba). Debajo si cabe; si no, encima; si tampoco, dentro del recuadro pegada a su borde inferior. `x` = `selection.minX`, ajustada para no salirse de `bounds`.

- [ ] **Step 1: Tests**

```swift
let grande = CGRect(x: 100, y: 300, width: 200, height: 100)
let clic = CGRect(x: 10, y: 10, width: 2, height: 2)

@Test func conConfirmacionSoltarNoTermina() {
    var s = RegionSelection(confirming: true)
    #expect(s.dragEnded(grande) == .keepOpen)
    #expect(s.region == grande)
}
@Test func arrastrarOtraVezReemplazaElRecuadro() {
    var s = RegionSelection(confirming: true)
    _ = s.dragEnded(grande)
    let otro = CGRect(x: 0, y: 0, width: 50, height: 50)
    _ = s.dragEnded(otro)
    #expect(s.region == otro)
}
@Test func unClicConservaElRecuadro() {
    var s = RegionSelection(confirming: true)
    _ = s.dragEnded(grande)
    #expect(s.dragEnded(clic) == .keepOpen)
    #expect(s.region == grande)
}
@Test func elEnterConfirmaElRecuadro() {
    var s = RegionSelection(confirming: true)
    _ = s.dragEnded(grande)
    #expect(s.confirm() == .finish(grande))
}
@Test func elEnterSinRecuadroNoHaceNada() {
    #expect(RegionSelection(confirming: true).confirm() == .keepOpen)
}
@Test func escCancelaConOSinRecuadro() {
    var s = RegionSelection(confirming: true)
    #expect(s.cancel() == .finish(nil))
    _ = s.dragEnded(grande)
    #expect(s.cancel() == .finish(nil))
}
@Test func sinConfirmacionSoltarTerminaComoHoy() {
    var s = RegionSelection(confirming: false)
    #expect(s.dragEnded(grande) == .finish(grande))
    var t = RegionSelection(confirming: false)
    #expect(t.dragEnded(clic) == .finish(nil))
}

let pantalla = CGRect(x: 0, y: 0, width: 1000, height: 800)
let barra = CGSize(width: 300, height: 30)
@Test func laBarraVaDebajoSiCabe() {
    #expect(RegionSelection.barOrigin(for: grande, barSize: barra, in: pantalla) == CGPoint(x: 100, y: 262))
}
@Test func pegadoAbajoLaBarraVaEncima() {
    let abajo = CGRect(x: 100, y: 10, width: 200, height: 100)
    #expect(RegionSelection.barOrigin(for: abajo, barSize: barra, in: pantalla) == CGPoint(x: 100, y: 118))
}
@Test func casiAPantallaCompletaLaBarraVaDentro() {
    let casi = CGRect(x: 0, y: 20, width: 1000, height: 770)
    #expect(RegionSelection.barOrigin(for: casi, barSize: barra, in: pantalla) == CGPoint(x: 0, y: 28))
}
@Test func laBarraNoSeSaleDeLaPantallaPorLaDerecha() {
    let derecha = CGRect(x: 900, y: 300, width: 80, height: 100)
    #expect(RegionSelection.barOrigin(for: derecha, barSize: barra, in: pantalla).x == 700)
}
```

- [ ] **Step 2:** correr solo estos tests (`-only-testing:` por nombre) → no compila.
- [ ] **Step 3:** implementar en `App/Capture/RegionSelection.swift`.
- [ ] **Step 4:** los mismos → PASS.
- [ ] **Step 5:** commit `feat: la selección de la captura espera a que se confirme`.

### Task 3: la capa usa `RegionSelection` y muestra la barra

**Files:**
- Modify: `App/Capture/SelectionOverlay.swift`, `App/Capture/ScreenCapturer.swift` (`live.select` pasa `confirming: true`)
- Create: `App/Capture/ConfirmBar.swift` (vista SwiftUI)
- Test: `AppTests/ScreenCapturerTests.swift`

**Interfaces:**
- Consumes: `RegionSelection` (Task 2).
- Produces: `SelectionOverlay.selectRegion(confirming: Bool = false) async -> CGRect?`; `OverlayWindow(screen:confirming:finish:)` con `confirming` por defecto `false`. `LiveReadingController` no cambia (queda sin confirmación).

Comportamiento: `SelectionView.mouseUp` pasa el rectángulo a `dragEnded`; con `.keepOpen` el recuadro queda dibujado y la barra (`ConfirmBar`, en un `NSHostingView` subvista de la capa) aparece en `barOrigin`. Mientras se arrastra, la barra se oculta. Return (36) y Enter (76) llaman a `confirm()`; Esc (53) y «Cancelar esc» a `cancel()`; «Traducir ↩» a `confirm()`. `complete` sigue siendo el único sitio que cierra la capa, con su guarda `finished` y la conversión a coordenadas globales. `ConfirmBar` con fondo de material, en la línea de `PanelChrome`; el botón «Traducir ↩» es el predeterminado.

- [ ] **Step 1: Tests** (en `ScreenCapturerTests.swift`, `@MainActor`, con eventos de ratón sintetizados por `NSEvent.mouseEvent(with:location:modifierFlags:timestamp:windowNumber:context:eventNumber:clickCount:pressure:)` enviados a `SelectionView` y teclas como el helper `escape(for:)` existente)
  - `conConfirmacionSoltarNoCierraLaCapa`: arrastre de (100,100) a (300,200) → `result` sigue sin valor y la ventana visible.
  - `elReturnConfirmaUnaSolaVez`: tras el arrastre, `keyDown` Return dos veces y pulsar el botón por defecto → `finish` llamado exactamente una vez, con un rectángulo de 200 × 100.
  - `elEnterDelTecladoNumericoTambienConfirma`: igual con 76.
  - `escTrasSeleccionarCancela`: arrastre y Esc → `result == .some(nil)`.
  - `unClicEnLaBarraNoEmpiezaUnArrastre`: tras el arrastre, `hitTest` en el centro del marco de la barra no devuelve la `SelectionView`.
  - `laLecturaEnVivoTerminaAlSoltar`: `OverlayWindow(screen:confirming: false)` y arrastre → `finish` con el rectángulo.
  - Los tests existentes (`cerrarLaCapaNoLaDejaViva`, etc.) siguen pasando sin cambios.
- [ ] **Step 2:** correr `ScreenCapturerTests` (por nombre) → fallan los nuevos.
- [ ] **Step 3:** implementar.
- [ ] **Step 4:** `make test-app` ×3 y `make test` → PASS.
- [ ] **Step 5:** commit `feat: la captura se confirma con Enter y se rehace arrastrando`.
- [ ] **Step 6 (Edwin):** `make install`; capturar, rehacer arrastrando, confirmar con Enter y con el botón, cancelar con Esc; comprobar que la barra no sale en la foto y que la lectura en vivo elige su recuadro como antes.
