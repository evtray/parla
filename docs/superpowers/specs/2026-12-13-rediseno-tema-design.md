# Rediseño de Parla con el tema de la suite (diseño)

**Fecha:** 13 de diciembre de 2026
**Estado:** borrador para revisión de Edwin.
**Rama:** `feat/rediseno-tema`, sacada de `main` (`793b12b`).
**Base visual:** `Work/Free/tema` (README, `tema.json`, `plantillas/componentes.css`, `galeria/index.html`,
y su diseño `docs/superpowers/specs/2026-12-10-tema-base-design.md`). Ejemplo ya hecho en SwiftUI:
PrintVault, `Work/Free/taller3d/App/Shared/Estilo/` y `App/macOS/MarcaVentana.swift`.

> Convención: **(Edwin)** = lo pidió o lo aprobó explícitamente. **(Claude)** = recomendación de Claude que
> Edwin no objetó; revisable.

---

## 1. Qué es y por qué

Edwin tiene una suite de apps (gcmon, PrintVault, y las que vengan) que comparten un tema: el logo de cuatro
cuadros, los colores «Negro puro», los íconos de línea, sin sombras, SF Pro para leer y SF Mono para contar.
Parla no se parece a ellas: tiene un acento naranja que tiñe los controles, paneles de cristal, el inglés en
serif y un Estudio con el aspecto de una ventana estándar de la Mac.

**El objetivo es que Parla se vea como parte de la suite** **(Edwin: «se trata de que se parezca a mi suite de
apps»)**. No es arreglar pantallas que molesten ni cambiar lo que hace la app.

## 2. Metas, no metas y anti-metas

**Metas**
- Todas las pantallas propias de Parla con los colores, la letra, las formas y los componentes del tema.
- **Estudio con el layout «menú + lista + detalle»** del tema (el de gcmon y PrintVault en la Mac). El panel
  flotante, el menú emergente, la bienvenida y las demás ventanas conservan su forma y solo cambian de piel
  **(Edwin eligió la opción B)**.
- Parla con su familia de logo en el tema y su ícono de app sacado de ahí **(Claude)**.

**No metas**
- **La app del iPhone.** Solo la Mac en este trabajo; lo que se escriba debe poder compartirse después
  (nada de AppKit donde SwiftUI basta) **(Claude)**.
- Cambiar el tema, salvo agregar la familia de Parla (§5).
- Funciones nuevas. La columna de detalle del Historial y los cuadernos en el menú lateral son cambios de
  layout, no de lo que la app sabe hacer.
- Animaciones propias (tampoco las tiene el tema).
- El ícono de la barra de menú: sigue siendo un SF Symbol en plantilla, como pide macOS.
- La capa de subtítulos sobre el video y la capa de selección de la captura (§8.6).

**Anti-metas (fallaría aunque «funcione»)**
- Que el naranja del logo aparezca en la interfaz: en botones, selección, resaltes, chips o el texto.
- Que algo se lea **solo** por su color. Rojo y verde solo para lo que salió mal o bien, siempre con texto.
- Que quede algo en serif.
- Sombras dibujadas por la app o materiales de cristal en las superficies propias de Parla.
- Que los valores copiados en Parla se separen de `tema.json` sin que nadie se entere (§4).
- Que un texto no llegue a AA (4,5:1) contra su fondo, en oscuro o en claro.
- Perder algo que hoy funciona: filtros, favoritas, búsqueda, menú contextual (Escuchar, Copiar, Borrar), ⌘,
  para Ajustes, crear, renombrar y borrar cuadernos, editar su «De qué trata», ver todas las líneas o solo las
  guardadas, quitar una línea guardada, el aviso de configuración.
- Que Estudio, junto a gcmon o PrintVault, siga pareciendo otra familia de app.

## 3. Restricciones

- macOS 26.4, SwiftUI, proyecto generado con XcodeGen (`project.yml`), tests con Swift Testing en `AppTests`.
- Sin dependencias nuevas.
- Español en comentarios y textos, como el resto del proyecto. Los nombres de tipos y funciones siguen la
  costumbre de Parla (inglés); los nombres de las fichas son los de `tema.json` para poder compararlas (§4)
  **(Claude)**.
- La rama `feat/sync-icloud` no está fusionada y toca `HistoryRow.swift` y `NotebookDetailView.swift` (pocas
  líneas). La que se fusione segunda se rebasa; el conflicto esperado es pequeño.

## 4. Enfoques considerados

| | Qué es | A favor | En contra |
|---|---|---|---|
| A. Copiar los archivos generados | `Identidad.swift` y `Estilo.swift` de `tema/salida/swift/` dentro de Parla, sin tocarlos | Lo que dice el README del tema; cero copia a mano | Dos archivos generados con nombres en español dentro de Parla |
| B. El tema como paquete de Swift | Parla importa el tema | Se actualiza solo | El tema dice «no paquetes»; la compilación de Parla dependería de `../tema` |
| **C. Escribir los valores a mano en `Theme`** | Parla guarda en su `Theme.swift` las fichas, la letra y los radios del tema | Parla no depende de nada de fuera; todo queda en el estilo del proyecto | Copia a mano: puede separarse del tema |

**Edwin eligió C.**

Para cubrir el riesgo de C **(Claude)**: un test compara las fichas de `Theme` con `../tema/tema.json` (mismos
nombres, mismos hex en oscuro y en claro) y se salta con un aviso si la carpeta no está, como hacen las pruebas
del tema con gcmon y PrintVault. Si el sandbox de los tests no deja leer fuera del contenedor (ver la memoria
«render-swiftui-to-png»: el contenedor da EPERM), la comparación va en un script (`scripts/check-tema.sh` o
similar) que `make test` corre antes; lo decide el constructor.

## 5. El logo y el ícono (Claude)

- En el repositorio del tema: `python3 tema.py nueva-marca parla '#B84A26' --nombre Parla`. Es el naranja de hoy;
  su claridad OKLCH es 0,55 (en el borde del rango 0,40–0,55, sin aviso esperado) y su tono, 38°, está lejos de
  las otras familias (índigo 270°, cian 226°, verde 159°). La regla del tema da `#B84A26`, `#E57856`, `#FEC1AD`,
  `#FDE3DB`. Se hace commit en el tema.
- Parla usa el `parla.icon` que sale en `tema/salida/marcas/parla/` en lugar de `AppIcon.appiconset` (los PNG).
  Cómo se conecta en `project.yml` (Xcode 26 acepta `.icon`) lo resuelve el constructor; el resultado es el ícono
  del tema, idéntico al de gcmon y PrintVault salvo el color.
- `Theme.Palette.iconBackground` (`#D85A30`) desaparece.
- **La figura en SwiftUI**, para la barra de Estudio: `BrandFigure` con los cuatro tonos de arriba, de atrás hacia
  adelante, como `FiguraMarca` de PrintVault. Es el único sitio de la interfaz con color.

## 6. Los valores en `Theme.swift` (Claude)

`Theme.swift` se reescribe. Lo de hoy (el acento naranja, `onAccent`, `english(_:)` en serif) se va.

- **Las fichas** de `tema.json` con sus hex en oscuro y en claro: `fondo`, `fondoLateral`, `tarjeta`, `campo`,
  `seleccion`, `hover`, `texto`, `texto2`, `texto3`, `linea`, `lineaFuerte`, `peligro`, `bordePeligro`, `bien`,
  `bordeBien`. (`campoTelefono`, `barra` y `barraEnCurso` no se usan en la Mac; el constructor decide si las copia
  para que la comparación de §4 sea completa, y lo anota.)
- Un color dinámico por ficha que sigue el modo del sistema, como `Color.estilo(_:)` del tema.
- **La letra:** SF Pro para todo lo que se lee, inglés y español iguales **(Edwin: «quitar serif, usar la de la
  suite»)**. SF Mono para números con unidad (fechas, horas, conteos, duraciones, velocidades), etiquetas de
  sección e insignias: `Font` relativas a los estilos del sistema, como `Estilo.swift` del tema, para respetar el
  tamaño de texto del usuario.
- **Los radios:** insignia 4, campo 6, aviso 8, recuadro 10, tarjeta 12, píldora. **El espacio:** 2, 4, 8, 12, 16,
  24, 32.
- **`AccentColor` del catálogo** pasa a ser la ficha `texto` (`#0A0A0A` en claro, `#F5F5F5` en oscuro). Así los
  controles del sistema que queden (interruptores, selectores, foco, enlaces) siguen la regla «el acento es el
  texto» sin tocarlos uno a uno.
- `ThemeTests` cambia: contraste AA de `texto`, `texto2`, `texto3`, `peligro` y `bien` sobre `fondo` y
  `tarjeta`, en los dos modos; el `AccentColor` del catálogo es la ficha `texto`; y la comparación con el tema
  de §4.

## 7. Los componentes (Claude)

En `App/UI/Style/` (o donde el constructor vea mejor), hechos como la galería del tema y como
`App/Shared/Estilo/` de PrintVault. Ninguno usa un color fuera de las fichas.

| Componente | Cómo es | Reemplaza |
|---|---|---|
| `BrandMark` | La figura a 18 pt y «parla» en SF Mono seminegrita 12,5, minúscula | — |
| `SectionLabel` | SF Mono pequeño, peso medio, MAYÚSCULAS, espaciado 0,08 em, `texto3` | títulos de `Section` |
| `Badge` | Borde de 1 px, sin fondo, SF Mono pequeño. Tonos: normal, fuerte, peligro, bien, rellena | chips de vocabulario, indicador «Escuchando» |
| `PrimaryButton` | Píldora rellena de `texto`, letra `fondo`, ícono y texto. **Una por pantalla** | botones con acento |
| `IconButton` | Círculo con borde `lineaFuerte`, solo ícono, ayuda y etiqueta de accesibilidad; estado «activado» con fondo `seleccion` y borde `texto3` | `PanelIconButton`, botones sin borde |
| `OutlineButton` | Píldora con borde `lineaFuerte`; lo secundario | botones del sistema en tarjetas y pies |
| `Box` | Fondo `tarjeta`, borde `linea`, esquinas de 10–12 | `panelCard()`, cajas grises |
| `ListRow` | Título, línea gris de datos, insignia a la derecha; elegida con fondo `seleccion` y barra de 2 px de `texto` a la izquierda | filas de `List` en Estudio |
| `FilterPills` | Píldoras pequeñas en SF Mono; la elegida rellena | `Picker` segmentado |
| `SearchField` | Fondo `campo`, borde `linea`, ícono de lupa; al enfocar, borde `texto3` | `.searchable` en Estudio |
| `Banner` | Franja con borde de 1 px y texto, sin fondo de color; tono peligro para errores | `SetupBanner`, textos de error en rojo |
| Estado vacío | Una línea en `texto3` | `ContentUnavailableView` |

## 8. Las pantallas

### 8.1 Panel flotante (`PanelChrome`, `PanelView`, `QueueView`)

- Fondo sólido `fondo` y borde de 1 px `lineaFuerte`, esquinas de 12. Sin `.thickMaterial` ni el doble filo
  **(Claude: el panel es sólido, sin cristal; el texto se lee igual sobre cualquier app)**. La sombra de ventana
  que pone macOS se queda: es del sistema, como la de las ventanas de gcmon y PrintVault; la app no dibuja
  sombras **(Claude)**.
- Cabecera de 38 pt: sin fondo teñido, separada por una línea `linea`. Título en SF Pro seminegrita. Los botones
  de ampliar y cerrar son `IconButton` circulares, compactos para caber en la cabecera (el tamaño exacto lo elige
  el constructor).
- **«Escuchando»:** un `Badge` fuerte con un punto pequeño de `texto` y el texto `ESCUCHANDO`. Ya no es rojo
  **(Claude: el rojo es para errores en el tema)**. Sin parpadeo.
- Errores (hoy texto rojo) → `Banner` de peligro. Avisos en naranja → texto `texto2` con su ícono, o `Badge`
  fuerte si pide atención.
- La cola del modo lote: `Box` en lugar del fondo teñido de acento.

### 8.2 Tarjetas (`CardView`, `CaptureCardView`, `InterlinearView`, `CardParts`, `MarkdownBlocks`)

- Cada tarjeta es un `Box`.
- El inglés: SF Pro, `texto`, seminegrita donde hoy es título. Lo dicho en español: `texto3`.
- El porqué: viñetas en `texto2`.
- Vocabulario: `Badge` normal, con el significado en la ayuda como hoy.
- «Nada que corregir»: `bien` con su texto (ya lo lleva).
- Lo que hoy se marca con el acento (el resultado en la vista intercalada, la barra de la captura, las
  expresiones resaltadas de un cuaderno): `texto` con más peso o subrayado; las barras de marca, de 2 px en
  `texto`, como la fila elegida **(Claude)**.
- El menú «¿No era eso?» y demás controles secundarios: `OutlineButton` o menú sin borde, sin acento.

### 8.3 Menú emergente (`MenuBarPopover`, `ModeTile`, `NoticeRows`, `LastPhraseView`)

- Los cuatro modos: activo relleno de `texto` con letra `fondo`; inactivo `Box` con borde `linea`.
- Los avisos: un `Box`; los íconos en `texto2`, los de error en `peligro`, siempre con su texto.
- «Traducir N frases» (cuando hay cola): el `PrimaryButton` del menú. Sin cola, el menú no tiene acción principal.
- El pie: «Abrir Estudio» como `OutlineButton`; Ajustes y Salir como `IconButton`.
- «Elegir otro recuadro…» y «y N más»: enlaces en `texto2` subrayados, como `a` en el tema.
- La última frase: SF Pro.

### 8.4 Bienvenida (`WelcomeView`)

Misma forma y pasos. Los puntos de avance en `texto` (hecho) y `lineaFuerte` (por hacer); íconos en `texto`;
«Continuar» como `PrimaryButton`; los mensajes en naranja pasan a `peligro` si son error o a `texto2` si no; las
marcas verdes, `bien` con texto; el recuadro del atajo con borde `texto`.

### 8.5 Lectura en vivo, escucha y barra de confirmar

- `LivePanelView` y `LiveSetupFlow`: usan `PanelChrome`, así que heredan §8.1. El inglés en SF Pro; el error en
  `Banner`.
- `ListeningView` y `ListeningTextView` (AppKit): SF Pro de 18 en lugar de la serif. El botón de repetir, un
  `IconButton` con su estado «activado».
- `ConfirmBar` (la barra para confirmar una captura): sólida como el panel, sin `.thickMaterial`.

### 8.6 Lo que no cambia

- `SubtitleOverlay`: el subtítulo sobre el video sigue con su fondo negro translúcido; tiene que leerse sobre
  cualquier imagen y no es una superficie de la app.
- `SelectionOverlay`: la capa oscura y el trazo blanco al elegir una región.

### 8.7 Estudio (el layout «menú + lista + detalle»)

```
┌ ● ● ●  ▣ parla ──────────────────────────────────────────────────┐
│ HISTORIAL      │ ⌕ Buscar en tus frases │ VOZ · 13 DIC · 14:32      │
│ ▌Todo      128 │ ───────────────────────│ I need you to let me know │
│  Voz        90 │▌I need you to let me…  │ when you get in.          │
│  Capturas   30 │ necesito que me…  VOZ  │ «necesito que me avises…» │
│  Subtítulos  8 │ ───────────────────────│ [▶ Escuchar] (⧉) (☆) │ (🗑)│
│  Favoritas  12 │ The quest giver…       │ ───────────────────────── │
│ CUADERNOS    + │ el que da la… CAPTURA  │ • "Avisar" casi nunca es… │
│  AFK Journey 41│                        │ • Tras "when"…            │
│  Sin cuaderno 3│                        │ [let me know] [get in]    │
│ ────────────── │                        │                           │
│  ⚙ Ajustes     │                        │                           │
└────────────────┴────────────────────────┴───────────────────────────┘
```

- **Barra de arriba:** una sola barra a lo ancho de la ventana, con `BrandMark` a la izquierda junto a los
  semáforos, y una línea `linea` debajo. Como en PrintVault, la columna lateral no parte la barra en dos (ver el
  comentario de `Columnas.swift` y `MarcaVentana.swift`).
- **Menú lateral** (170 pt, `fondoLateral`, línea a la derecha), hecho a mano y no con el estilo de lista del
  sistema:
  - `HISTORIAL`: Todo, Voz, Capturas, Subtítulos y Favoritas, cada uno con su conteo en SF Mono. Reemplazan al
    `Picker` segmentado y al botón de favoritas de la barra **(Claude)**. Hoy los dos filtros se combinan (Voz
    + solo favoritas); con este menú se elige uno a la vez. Si Edwin necesita la combinación, en la lista va un
    `FilterPills` de origen dentro de Favoritas; lo decide al ver la pantalla.
  - `CUADERNOS` con un `+` junto a la etiqueta para crear uno: cada cuaderno con su conteo de líneas guardadas, y
    «Sin cuaderno» al final, como ordena `NotebookList` hoy. Renombrar y borrar, en el menú contextual del
    cuaderno **(Claude)**. Renombrar es «Editar…»: una hoja con el nombre y «De qué trata», la misma que crea un
    cuaderno. Hoy los dos se editan en la cabecera del cuaderno, y «De qué trata» no es adorno:
    `NotebookStore.context(...)` lo manda al modelo en la lectura en vivo, así que tiene que seguir editándose
    **(Claude)**.
  - Ajustes, abajo y aparte, como hoy.
  - Elegido: fondo `seleccion` y barra de 2 px de `texto`, como `ListRow`.
- **Lista** (unos 320 pt, línea a la derecha): `SearchField` arriba y `ListRow` por frase.
  - Historial: título = el inglés (hasta dos líneas); línea gris = el español y la fecha en SF Mono; a la derecha,
    `Badge` del origen (`VOZ`, `CAPTURA`, `SUBTÍTULO`) y la estrella si es favorita.
  - Cuaderno: una fila por línea, con el inglés y, en gris, el español (o «sin traducir»). Arriba de la lista,
    junto al buscador, el interruptor de hoy «Ver todas las líneas» como `FilterPills` (`Guardadas` / `Todas`)
    **(Claude)**. «Sin cuaderno» funciona igual.
  - El menú contextual de hoy se queda (Escuchar, Copiar el inglés, Borrar…), con la confirmación de borrar.
- **Detalle** (el resto; margen de unos 28 × 34): la «cabecera de detalle» del tema.
  - Frase: etiqueta en SF Mono (`VOZ · 13 DIC 2026 · 14:32`), el inglés grande (unos 22 pt, seminegrita), el
    español debajo en `texto2`; acciones: `PrimaryButton` «Escuchar», `IconButton` copiar y favorita (con estado),
    separador vertical, `IconButton` borrar. Debajo, el contenido de la tarjeta: el porqué, el vocabulario y, en
    una captura, su vista intercalada o en bloques, reutilizando las vistas de §8.2.
  - Línea de cuaderno: lo mismo que muestra hoy `NotebookDetailView`: la línea de antes y la de después en
    `texto3`, el inglés grande con sus expresiones resaltadas (§8.2), el español y cada expresión con su
    significado. «Quitar» (dejar de guardarla) es un `OutlineButton`.
  - «Borrar cuaderno» y renombrar pasan al menú contextual del cuaderno en el menú lateral, con la misma
    confirmación de hoy; el botón «‹ Cuadernos» desaparece porque el menú lateral ya está a la vista.
  - Sin nada elegido: estado vacío de una línea.
- **Ajustes:** cuando se elige, la lista y el detalle se reemplazan por el layout «Ajustes y formularios» del
  tema: una columna (máximo unos 640 pt) de `Box` con `SectionLabel` (Clave de la API de Anthropic, Modelo, Lectura en
  vivo, Cuándo traducir, Audio, Voz, Subtítulos, Atajo, Bienvenida: las secciones de hoy), las filas como etiqueta a la izquierda y control a la derecha. Los
  controles siguen siendo los del sistema (`Picker`, `Toggle`, el grabador de atajos), que ya toman el acento del
  catálogo (§6). Desaparece el `Form` agrupado del sistema.
- **El aviso de configuración** (`SetupBanner`) es un `Banner` arriba del contenido, debajo de la barra.
- **Estados vacíos:** una línea en `texto3` («Tus frases aparecerán aquí.», «Nada con este filtro.», «Nada
  coincide con “…”.»).
- **Tamaño de la ventana:** Estudio abre a unos 1100 × 680 (hoy `WindowCoordinator` lo abre a 860 × 600) y
  recuerda su tamaño y posición. El mínimo de hoy (760 × 520) se queda. **El menú lateral no se pliega a
  íconos**, a diferencia del tema: casi todo lo que lleva son cuadernos que crea Edwin y, plegados, serían el
  mismo ícono repetido y sin el `+`. Al angostarse, cede la lista (mínimo unos 260 pt) y luego el detalle; no se
  apilan columnas porque la ventana no baja de 760 **(Claude)**.
- `StudioRouter` crece para guardar la vista elegida del menú (un filtro del historial o un cuaderno), la frase
  elegida y Ajustes. Abrir Estudio en el Historial o en Ajustes desde el menú emergente sigue funcionando.

## 9. Orden (Claude)

1. **Base:** la familia `parla` en el tema; `parla.icon` en Parla; `Theme.swift` nuevo; `AccentColor`; los
   componentes de §7; `ThemeTests` y la comparación con el tema.
2. **Panel flotante y tarjetas** (§8.1, §8.2): lo que Edwin ve más a menudo.
3. **Menú emergente, bienvenida, lectura en vivo, escucha y barra de confirmar** (§8.3–§8.5).
4. **Estudio** (§8.7): barra, menú lateral, lista, detalle, Ajustes.
5. Una pasada en oscuro y en claro junto a gcmon y PrintVault; `grep` de `serif`, `Material`, `.orange`, `.red`,
   `.green`, `.blue`, `.tint`, `accentColor` en `App/` para cazar lo que quede.

Cada paso deja la app compilando y los tests en verde. Entre pasos, la app puede verse mezclada; no se publica
(`make install`) hasta el paso 5.

## 10. Cómo se sabe que quedó

- `make test` pasa, con la comparación contra `../tema/tema.json` corriendo (no saltada) en la Mac de Edwin.
- El `grep` del paso 5 no encuentra nada fuera de `SubtitleOverlay` y `SelectionOverlay`.
- En oscuro y en claro, cada pantalla de §8 se ve como la galería del tema; Estudio, al lado de gcmon y de
  PrintVault, se ve de la misma familia.
- El naranja solo aparece en el ícono de la app y en la figura de la barra de Estudio.
- Todo lo de la anti-meta «perder algo que hoy funciona» se probó a mano.

## 11. Lo que se deja al constructor

- Test o script para la comparación con `tema.json` (§4), y si copia las fichas que no usa la Mac.
- Cómo conectar `parla.icon` en `project.yml`.
- Cómo armar la barra de arriba de Estudio (accesorio de la barra de título, como PrintVault, u otra forma) y el
  divisor de columnas.
- Los tamaños finos (botones de la cabecera del panel, márgenes del detalle) al verlos.
- Los nombres de los componentes y la carpeta donde viven.
- Cómo se ven las vistas en los tests: `ImageRenderer` en un test alojado (memoria «render-swiftui-to-png»).
