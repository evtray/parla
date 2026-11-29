# Parla — captura con formato: diseño

**Fecha:** 2026-11-28
**Estado:** borrador para revisión
**Rama:** `feat/captura-con-formato`

## 1. Problema

Cuando Edwin captura una región con estructura (listas, tablas, títulos,
párrafos separados), la tarjeta devuelve todo en un solo párrafo. El texto se
lee en la tarjeta, así que perder la estructura lo hace difícil de seguir: una
tabla aplanada deja de ser legible.

Hay dos causas:

- `CaptureSystemPrompt` pide `source` «tal cual» pero no dice que conserve
  saltos de línea, listas ni tablas, y como la respuesta es JSON el modelo lo
  aplana.
- `CaptureCardView` pinta `result` como un `Text` plano en `title3` negrita y
  `source` entre comillas, cortado a 3 líneas. Aunque llegaran saltos de línea,
  una tabla no se vería como tabla.

## 2. Objetivo

Que la tarjeta de una captura se parezca al original: párrafos separados,
títulos, listas (con viñeta o numeradas, con sangría) y tablas como cuadrícula.

**No es objetivo:** reproducir estilos visuales (colores, tipografías, negritas
del original más allá de lo que el Markdown inline ya da), imágenes, ni código.
Tampoco copiar al portapapeles con formato.

**Sería un fracaso aunque funcione:** que una frase corta (el caso más común)
se vea peor que hoy, que la voz lea en voz alta `|`, `#` o `-`, o que las
tarjetas viejas o sincronizadas dejen de mostrarse.

## 3. Enfoques considerados

- **A. Markdown en los textos, pintado por la tarjeta (elegido).** El modelo
  escribe `source` y `target` en Markdown que conserva la estructura. Un parser
  propio en ParlaCore lo parte en bloques y la tarjeta pinta cada uno. Los
  campos siguen siendo `String`: sin migración, sin tocar el esquema JSON ni el
  formato que sincroniza iCloud.
- **B. Bloques tipados en el JSON.** `target` pasa a ser una lista de bloques.
  Más predecible, pero cambia el esquema y las tarjetas guardadas, gasta más
  tokens y complica que `why` cite fragmentos. Descartado.
- **C. Solo saltos de línea.** Barato, pero una tabla sigue sin parecer tabla,
  que es justo el caso que motivó el cambio. Descartado.

Edwin eligió A.

## 4. Diseño

### 4.1 Prompt (`CaptureSystemPrompt`)

Una regla nueva: `source` y `target` conservan la estructura del original en
Markdown. Párrafos separados por línea en blanco; títulos con `#`/`##`; listas
con `-` o `1.` y sangría de dos espacios para anidar; tablas con la sintaxis de
tuberías (`| a | b |` + fila separadora). Si el original es una frase o un
párrafo, va sin Markdown, como hoy. `target` tiene la misma estructura que
`source`: misma cantidad de filas, columnas, ítems y títulos, cada uno
traducido o corregido. Se añade un ejemplo con una lista y otro con una tabla.

Las demás reglas no cambian (por ejemplo, `why` sigue citando fragmentos en
texto plano).

### 4.2 Parser (`ParlaCore`, nuevo `CardMarkdown`)

Convierte un `String` en `[Block]`:

- `paragraph(String)` — puede llevar Markdown inline (negrita, cursiva,
  enlaces), que la vista resuelve con `AttributedString(markdown:)`.
- `heading(level: Int, String)`
- `listItem(ordered: Bool, number: Int?, depth: Int, String)`
- `table(header: [String], rows: [[String]])` — filas con menos celdas se
  rellenan con vacías; filas con más se recortan.

Solo ese subconjunto; cualquier cosa que no reconozca es un párrafo. Un texto
sin Markdown da un solo `paragraph`, así que las tarjetas viejas se pintan
igual que hoy. Sin dependencias nuevas.

También expone `plainText(_:)`: el texto sin símbolos (celdas de una fila
unidas con «, », ítems y títulos como líneas), para la voz, la fila del
historial y la búsqueda.

### 4.3 Tarjeta (`CaptureCardView`)

- Una vista `MarkdownBlocks` pinta los bloques: títulos en negrita, ítems con
  viñeta o número y sangría por profundidad, tablas con `Grid` (cabecera en
  negrita, separadores finos) dentro de un `ScrollView(.horizontal)` si no cabe
  en el panel.
- `result`: si el parser devuelve un solo párrafo, se mantiene el `title3`
  negrita de hoy. Si hay estructura, se pinta en `body`.
- `source`: plegado sigue mostrando ~3 líneas de `plainText` en gris; al
  desplegarlo se ve con su estructura.
- Selección de texto habilitada en los bloques, como hoy.

### 4.4 Voz, historial y búsqueda

- El botón de escuchar manda `plainText(result)` (o `source`, según
  `EnglishSide`) al `Speaker`.
- `HistoryRow` muestra `plainText` en sus textos; la búsqueda de
  `HistorySection` también busca sobre `plainText`.
- Los cuadernos (`NotebookDetailView`) no se tocan: guardan líneas de la
  lectura en vivo, no tarjetas de captura.

### 4.5 Pruebas

- Tests de `CardMarkdown`: texto plano, párrafos, títulos, listas anidadas y
  numeradas, tabla normal, tabla con filas desiguales, tabla sin fila
  separadora (párrafo), mezcla, y `plainText` de cada caso.
- Dos capturas nuevas en `Core/Fixtures/capturas/fuentes/` (una lista y una
  tabla) para `make eval-capture`; el eval comprueba que `target` conserve el
  número de filas o ítems de `source`.

## 5. Decisiones que tomé yo (revisables)

- Parser propio en vez de `swift-markdown`: el subconjunto es pequeño y
  mantiene ParlaCore sin dependencias (sirve igual para la app de iPhone).
- Tablas con scroll horizontal en vez de apilar las filas como tarjetas.
- Celdas unidas con «, » al leer en voz alta una tabla.
- Solo capturas: las tarjetas de voz y la lectura en vivo no cambian.

## 6. Queda para quien lo construya

Espaciados, grosor de los separadores de la tabla y el ancho mínimo de
columna, siguiendo `Theme`.
