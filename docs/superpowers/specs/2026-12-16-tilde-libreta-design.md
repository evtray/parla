# Tilde — la libreta (diseño)

**Fecha:** 2026-12-16
**Estado:** aprobado por Edwin el 2026-12-16
**Sustituye** a `2026-11-29-tilde-design.md` en todo lo que toca la captura, el
aviso en vivo y el repaso diario. Lo que este documento no cambia (temas,
práctica, progreso, privacidad de la clave, molde de Parla) sigue valiendo y se
cita por sección.

## 1. Por qué cambia

La entrega 1 (rama `entrega-1`) lee lo que Edwin escribe en WhatsApp y Gmail
por Accesibilidad y le avisa con una insignia. A Edwin le resulta **lento**, y
además no es lo que busca: lo que quiere es **aprender**, no que le corrijan
siempre. En sus palabras: «no voy a estar con el app toda la vida».

Nueva idea, de Edwin: una **libreta** dentro de Tilde. Escribe ahí, Tilde le
marca los errores, le explica por qué y le deja arreglarlos; cuando el texto
está bien, lo copia a donde lo necesite.

El valor sigue siendo el del diseño original (§1): la explicación, los
patrones que repite y el progreso. Lo que cambia es de dónde sale el texto: ya
no se vigila nada; Edwin decide qué escribe en la libreta.

## 2. Objetivos, no-objetivos y anti-objetivos

**Objetivos**

- Una ventana para escribir, que se abre al instante con un atajo global y
  desde la barra de menú.
- Mientras escribe, las faltas claras de ortografía se subrayan en el Mac, sin
  red y sin esperar.
- Con «Revisar», Claude encuentra todos los errores (deslices, ortografía,
  puntuación, redacción) y Tilde los **marca con una pista, sin dar la
  respuesta**. Edwin intenta arreglarlo; después ve la explicación.
- «Corrígelo ya», para cuando hay prisa: aplica todo y muestra las
  explicaciones.
- «Copiar» deja el texto en el portapapeles.
- Cada error cuenta para los patrones, los temas, la práctica y el progreso
  (§6.5–6.7 del diseño original).
- **El éxito es dejar de necesitarlo:** menos errores por cada 1000 palabras y
  más errores arreglados por él mismo, semana tras semana.

**No-objetivos (v1)** — decisiones tomadas, no olvidos:

- No lee otras apps. No hay permiso de Accesibilidad, insignia ni pegado
  automático.
- No pega en la app de destino: Edwin copia y pega.
- No corrige inglés. Solo español.
- No hay hook de Claude Code en la terminal (*decisión de Claude*, ver §7).
- Sin cuentas ni sincronización.

**Anti-objetivos** — si pasa esto, fracasó aunque funcione:

- **Que sea lento.** La libreta abre al instante; el subrayado local no espera
  a nada; «Revisar» contesta en pocos segundos.
- **Que dé la respuesta sin hacerle pensar.** Por defecto marca y da pista; la
  respuesta llega después de que lo intente o cuando él la pida.
- **Que dé la lata con el registro informal.** «jaja», «xq», «va», «chilero»,
  el voseo y los modismos guatemaltecos no son error (§2 del original).
- **Que sea una lista de correcciones sin más.** Si no agrupa en temas y no
  enseña, es un corrector con historial.

## 3. Enfoques considerados

| Enfoque | Qué ofrece | Por qué sí / por qué no |
|---|---|---|
| Aviso en vivo dentro de cada app (entrega 1) | Corrige donde escribe | Lento y frágil; corrige pero no enseña. **Se deja.** |
| **Libreta propia + API de Anthropic** ✅ | Subrayado local al instante; «Revisar» con Claude en 2–4 s | **Elegido por Edwin.** Rápido, sin permisos, y Claude puede explicar. Cuesta un poco por revisión. |
| Libreta + Claude Code (`claude -p`) | Usa la suscripción, sin coste extra | 8–15 s por revisión y se rompe si Claude Code no tiene sesión. Descartado por lento. |
| Libreta solo local | Gratis, sin red | No ve «que/qué», comas ni palabras que faltan, y no explica. No enseña. |

Cómo responde la libreta (elegido por Edwin, opción C): **marca y da pista;
Edwin arregla; luego ve el porqué**, con el botón «Corrígelo ya» para cuando
tiene prisa.

## 4. Restricciones

- macOS 26.4+, SwiftUI, Swift 6, como la entrega 1.
- Vive en la barra de menú, sin icono en el Dock (`LSUIElement`).
- La clave de la API de Anthropic va en el **Llavero**, nunca en disco
  (piezas copiadas de Parla: `KeychainStore`, `APIKeyValidator`, cliente HTTP,
  salida estructurada).
- *Decisión de Claude:* **con sandbox** (`app-sandbox` + `network.client`). Ya
  no hace falta salir de él: no se lee ninguna otra app. El atajo global
  (KeyboardShortcuts) funciona dentro del sandbox.
- Firma igual que hasta ahora (`Apple Development`, equipo `N39D5U3KH7`,
  `com.evtray.Tilde`).

## 5. Privacidad

| Qué | Dónde ocurre |
|---|---|
| Subrayado mientras escribe | En el Mac, sin red |
| Revisión | API de Anthropic, **solo al pulsar «Revisar»** (o «Corrígelo ya» sin revisión previa) |
| Historial, temas, práctica, progreso | En el Mac (SwiftData) |
| Explicación de cada tema | Se pide una vez a la API, con 2–3 frases reales de ejemplo (§6.5 del original) |

- Antes de enviar se tapan en local correos, URLs, teléfonos, números largos
  y cadenas con forma de clave (§5.1 del original). Lo tapado viaja como
  marcador y vuelve sin tocar.
- Tope de gasto mensual, 10 USD por defecto; al llegar, «Revisar» se desactiva
  y lo dice. Ajustes muestra lo gastado.
- Retención: el texto completo de cada nota se borra a los 30 días; se guardan
  sin límite la frase con error, la corrección, el tema y los contadores.
- «Borrar todo» en Ajustes.

## 6. Cómo funciona

### 6.1 Abrir y escribir

- Atajo global (por defecto ⌃⌥⌘T, el que ya existe; cambiable en Ajustes) y
  «Abrir libreta» en el menú. Abre una ventana flotante con el cursor listo.
  Si ya está abierta, la trae delante.
- Una nota a la vez. «Nueva» empieza otra; la anterior queda en el historial
  si se revisó o se copió.
- Mientras escribe, tras 400 ms sin teclear, el corrector local de la entrega 1
  (`LiveChecker` con el diccionario personal y la lista de informal aceptado)
  subraya palabras desconocidas, letras o dígitos colados y palabras repetidas.
  Ese subrayado no explica nada y desaparece en cuanto hay revisión de Claude.

### 6.2 Revisar (opción C)

- «Revisar» (⌘↩) manda la nota, ya tapada (§5), a Claude.
- **Por nota, Claude devuelve** una lista de errores:
  `{fragmento, ocurrencia, corrección, pista, categoría, tema_id, porqué}`.
  - `fragmento` + `ocurrencia` (la n-ésima vez que aparece) en lugar de
    posiciones: los modelos se equivocan contando caracteres. Tilde lo
    localiza en local; si no lo encuentra, el error se muestra en la lista sin
    marca en el texto.
  - `pista`: corta y **sin la respuesta** («falta una tilde», «sobra una
    palabra», «aquí van dos frases»).
  - `categoría` ∈ {desliz, ortografía, puntuación, redacción}; `tema_id` de un
    **catálogo fijo** (§6.5 del original), como enum en el esquema.
  - `porqué`: 1–2 frases, español sencillo, con la regla.
  - Puede devolver «sin errores».
- Reglas del *system prompt*: las de §6.4 del original (informal y modismos no
  son error; una falta sí lo es aunque sea un chat; no reescribir el estilo
  más de lo necesario) y, además, que la pista nunca contenga la corrección.
- **Modelo:** Opus 5.5 (`claude-opus-5-5`) por defecto, elegible en Ajustes.
  Si en la prueba con Edwin tarda más de ~5 s con notas normales, se cambia el
  predeterminado.
- Cada error se marca en el texto (subrayado por categoría) con su pista al
  pasar el ratón o al poner el cursor encima, y aparece en una lista lateral.

### 6.3 Arreglar, ver el porqué

- Edwin edita el texto marcado. Cuando sale de ese fragmento, Tilde compara
  **en local** lo que escribió con la corrección, igual que la práctica (§6.6
  del original: normalizando espacios y mayúscula inicial).
  - Coincide → ✓ y el porqué. Cuenta como **arreglado por él**.
  - No coincide → sigue marcado; puede reintentar, pulsar «Ver respuesta»
    (muestra corrección y porqué; cuenta como **revelado**) o «Lo tenía bien»
    (su versión también vale: era error y lo arregló él; cuenta como
    **arreglado por él**).
- **«No es error»**, en cualquier marca y sin editar nada: Claude se equivocó
  (un modismo, voseo, un nombre). No cuenta como error en ningún sitio. Ofrece
  además añadir la palabra al diccionario personal o al informal aceptado.
  *Decisión de Claude.*
- Lo que Claude marque y esté en el diccionario personal o en el informal
  aceptado se descarta en local antes de mostrarlo.
- «Corrígelo ya» aplica todas las correcciones pendientes de una vez y deja
  las explicaciones en la lista. Lo pendiente cuenta como revelado. Si no había
  revisión, primero revisa.
- Si Edwin cambia mucho el texto después de revisar, puede volver a pulsar
  «Revisar» (otra llamada).
- «Copiar» (⌘⇧C) copia la nota tal como está, con errores pendientes o sin
  ellos, y la guarda en el historial.

### 6.4 Hoy, temas, práctica y progreso

- **Hoy** sustituye al repaso diario: los errores del día agrupados por tema,
  contados en local con el `tema_id` de cada revisión. Ya no hay lote nocturno
  a la API.
- **Temas, práctica y progreso:** como §6.5, §6.6 y §6.7 del original, con dos
  cambios: las palabras escritas se cuentan sobre las notas revisadas, y el
  progreso muestra también **qué parte de los errores arregló él mismo**.

### 6.4b Cómo se cuenta (*decisión de Claude*; se guarda así desde la entrega A
para que las primeras semanas sirvan de punto de partida)

- Cada error tiene un estado: **pendiente**, **arreglado por él**,
  **revelado** o **no es error**.
- La unidad es la **nota**, no la revisión. Una segunda revisión conserva los
  errores ya resueltos con su estado, sustituye los pendientes por lo que
  devuelva y añade los nuevos. Un error que las dos revisiones encuentran
  (mismo fragmento y corrección) cuenta una vez.
- Las palabras de la nota se cuentan una vez, sobre la última versión (la que
  se copió o, si no se copió, la última revisada).
- Al copiar o cerrar la nota, lo pendiente pasa a **revelado**: no lo
  arregló él.
- Errores por 1000 palabras = errores que no son «no es error» / palabras.
  Parte arreglada por él = arreglados por él / (arreglados por él +
  revelados).

### 6.5 Barra de menú y ventana de Tilde

- **Menú:** «Abrir libreta», revisiones de hoy, abrir Tilde, avisos de
  configuración pendiente (clave), salir. Sin pausa ni interruptores por sitio:
  no hay nada que vigilar.
- **Ventana de Tilde:** Hoy, Temas, Práctica, Progreso, Historial, Ajustes
  (clave, modelo, tope y gasto, atajo, diccionario personal, informal aceptado,
  borrar todo).
- **Primer uso:** bienvenida que explica qué es la libreta, qué se manda a
  Claude y cuándo, y pide la clave (la valida antes de guardarla).

## 7. Qué pasa con lo que ya existe

- *Decisión de Claude:* la entrega A parte de la rama `entrega-1` y la rama
  de la captura nunca se integra sola en `main`. Las pruebas a mano de la
  entrega 1 (`docs/superpowers/notes/2026-12-02-entrega-1-pruebas.md`, sin
  commit) no se hacen y la nota se borra: lo que probaban se quita.

- **Se queda** (rama `entrega-1`): `LiveChecker`, `SystemLexicon`, `Suggestion`,
  `WordRange`, informal aceptado, diccionario personal, la ventana de Tilde y
  sus secciones, `project.yml` y `Makefile`.
- **Se quita:** captura (`FieldWatcher`, `AXElement`, `FieldPolicy`, `Sites`),
  `DraftTracker`, `TextDiff`, insignia y lista flotante, `Fixer`,
  `ClipboardSnapshot`, `CaretMath`, `ScreenGeometry`, pausa y permiso de
  Accesibilidad. Quedan en el historial de git.
- Los modelos `DraftRecord` y `LiveFix` se sustituyen por los de la libreta. No
  hay datos reales que migrar.
- *Decisión de Claude:* el hook de Claude Code (§6.1b del original) no entra.
  Era otra forma de vigilar lo escrito; con la libreta, Edwin elige qué
  revisar.
- Deja de tener sentido la pregunta pendiente sobre el Gmail de trabajo: Tilde
  ya no lee Gmail.
- `sonda/` sigue igual hasta que Edwin diga otra cosa.

## 8. Entregas

| Entrega | Qué incluye | Usable sin la siguiente |
|---|---|---|
| **A. Libreta** | Quitar la captura, sandbox, clave y bienvenida, libreta con subrayado local, «Revisar» con Claude, marcas con pista, arreglar y comprobar, «Corrígelo ya», «Copiar», historial, tope de gasto. | Sí: ya enseña con cada nota |
| **B. Aprender** | Hoy por temas, explicación de cada tema, práctica, progreso (con la parte arreglada por él). | — |

## 9. Cómo se sabe que funciona

- Edwin la abre por costumbre para lo que importa, y no le parece lenta.
- La mayoría de las pistas le bastan para arreglar el error sin ver la
  respuesta.
- A las 6–8 semanas, los 2–3 temas con más errores al principio bajan en
  errores por 1000 palabras, y sube la parte que arregla él mismo.

## 10. Lo que queda al constructor

- Estructura de módulos, nombres de tipos, esquema de SwiftData.
- Diseño visual de la libreta, las marcas y la lista (estilo de Parla).
- Redacción de los *system prompts* y la lista final de temas, dentro de lo
  descrito.
