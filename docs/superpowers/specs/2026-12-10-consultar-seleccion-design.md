# Parla — consultar lo seleccionado: diseño

**Fecha:** 2026-12-10
**Estado:** borrador para revisión
**Rama:** `feat/consultar-seleccion`

## 1. Para qué

En el trabajo, Edwin lee documentación en inglés y lee a
Claude, que le responde siempre en inglés (Claude Code dentro de Orca, y la
app de Claude). Al leer se atasca de tres maneras:

1. **Una palabra que no conoce**, o que tiene varios significados y no sabe
   cuál es el de aquí.
2. **Un patrón que no entiende**: por qué ciertas palabras van juntas así
   («look forward **to seeing**», «good **at**», «depend **on**»).
3. **Un verbo**: quiere saber cuál es el infinitivo, en qué tiempo está y cómo
   se conjuga.

Quiere seleccionar eso donde lo está leyendo, verlo explicado y guardarlo para
estudiarlo después.

La investigación previa (sin versionar)
fija el criterio: a quien está aprendiendo, lo que más ayuda es una glosa **en español** de la
**acepción que la palabra tiene en esa oración**, guardar **el bloque** de
varias palabras («get back to») y no la palabra suelta, y notas de gramática
**explícitas y cortas** (una regla, el ejemplo de la oración, el contraste con
el español). Las listas de sinónimos estorban.

## 2. Objetivos

- Un atajo global (**⌃⌥E**, cambiable en Ajustes) que toma lo seleccionado en
  la app de delante, sea cual sea, y abre en el panel de Parla una **tarjeta de
  consulta** en pocos segundos.
- La tarjeta explica según lo seleccionado (ver 4.3): una palabra o bloque en
  su contexto, un verbo con su conjugación, un patrón, o una oración entera.
- Un botón **Guardar** que lleva lo consultado a una lista nueva de Estudio,
  **Para estudiar**, con la oración de donde salió.

**No es objetivo:**

- El repaso diario de lo guardado (tarjetas, intervalos, recordar antes de ver
  la respuesta). Es el proyecto siguiente, aparte; este solo guarda bien los
  datos que ese repaso va a necesitar.
- Una burbuja junto al texto: Edwin eligió la tarjeta en el panel.
- Consultar texto en español (ver 4.6).
- Un diccionario sin conexión ni listas de frecuencia con licencia.

**Sería un fracaso aunque funcione:**

- Que Parla le robe el foco a la app en la que Edwin lee o escribe.
- Que el atajo le cambie el portapapeles: lo que tenía copiado tiene que seguir
  ahí después.
- Que la tarjeta dé con seguridad un significado equivocado, o que suelte un
  ensayo largo de gramática. Quien está aprendiendo no puede detectar el error y se cansa con
  el texto largo.
- Que cada consulta se guarde sola: la lista se llenaría de ruido.

## 3. Enfoques considerados

- **A. Capturar con ⌃⌥C y seleccionar en la tarjeta.** Sirve con cualquier
  cosa visible, pero son dos pasos y cada consulta manda una imagen.
- **B. Copiar (⌘C) y pulsar un atajo que lee el portapapeles.** No necesita
  permisos y funciona en todas partes, pero son dos pulsaciones.
- **C. Seleccionar y pulsar un solo atajo: Parla lee la selección por su
  cuenta (elegido).** Un paso menos. Necesita el permiso de **Accesibilidad**,
  y algunas apps (Electron, terminales) no comparten su selección: para ellas
  Parla copia por su cuenta (4.1).

Edwin eligió C. **B es el plan de reserva**: si la prueba del primer paso
demuestra que el sandbox impide leer la selección o simular ⌘C, el atajo pasa a
leer el portapapeles y Edwin copia antes de pulsarlo. Todo lo demás del diseño
sirve igual.

## 4. Diseño

### 4.1 Tomar la selección

Al pulsar el atajo, en este orden:

1. **Accesibilidad.** Se pide a la app de delante su elemento con foco y su
   `AXSelectedText`. Si además da `AXValue` y `AXSelectedTextRange`, se saca
   **la oración que contiene la selección** como contexto. En páginas web
   (Safari, Chrome, la app de Claude) la selección se expone con marcadores de
   texto (`AXSelectedTextMarkerRange`): se pide el párrafo que la contiene y de
   ahí se saca la oración. A las apps Electron (Orca, Claude, VS Code) se les
   activa antes `AXManualAccessibility`, que hace que Chromium exponga su árbol
   de accesibilidad.
2. **Copiar por su cuenta.** Si lo anterior no da texto: se guarda el
   contenido entero del portapapeles (todos sus tipos), se envía ⌘C a la app de
   delante, se espera a que cambie `changeCount` (con un límite de tiempo
   corto), se lee el texto y **se devuelve el portapapeles como estaba**, aunque
   no llegue nada. Por este camino no hay contexto: solo lo seleccionado.
3. **Nada.** Sin texto, la tarjeta lo dice: «No veo texto seleccionado».

**Contexto leyendo la pantalla.** Si hay texto pero no contexto (lo normal en
Orca, que es un terminal dentro de Electron, y en todo lo que llegue por ⌘C),
Parla busca la oración en la pantalla:

- Captura un recuadro alrededor del puntero (quien acaba de seleccionar con el
  ratón lo tiene encima), ajustado a la pantalla y sin las ventanas de Parla.
- Lo lee en el Mac con Vision, como `TextReader` de la lectura en vivo, pero
  conservando cada línea con su posición.
- Busca lo seleccionado en esas líneas, sin distinguir mayúsculas ni espacios.
  Si sale más de una vez, se queda con la más cercana al puntero.
- Une esa línea con las vecinas del mismo bloque (mismo margen izquierdo y
  separación normal), porque en un terminal una oración ocupa varias líneas, y
  de ahí saca la oración que contiene la selección.
- Si no la encuentra, o si falta el permiso de Grabación de pantalla, sigue sin
  contexto (la tarjeta pide seleccionar la oración entera). No se pide el
  permiso solo para esto: es el mismo de ⌃⌥C.

La imagen no sale del Mac; a la API solo va la oración encontrada.

Edwin eligió leer la pantalla frente a la alternativa de pedirle siempre que
seleccione la oración entera: lee sobre todo en Orca y su problema principal
son las palabras con varios significados, que sin contexto no se resuelve.

**Permiso.** La primera vez, si Parla no tiene Accesibilidad, la tarjeta lo
explica con un botón que abre el panel correcto de Ajustes del Sistema (y se
lanza la petición del sistema). Parla está firmada con el equipo de
desarrollo, no ad hoc, así que el permiso debería sobrevivir a cada
`make install`; hay que comprobarlo.

**Primer paso de la implementación: una prueba en el sandbox.** Parla corre
con App Sandbox. Antes de construir nada más, hay que comprobar en el Mac de
Edwin que, con el permiso dado, la app firmada y con sandbox puede (a) leer
`AXSelectedText` de otra app y (b) enviar ⌘C con `CGEvent`, y anotar en qué
apps (Orca, Claude, Chrome, Safari) llega también el contexto. Se usa lo que
funcione: si solo funciona (a), no hay copia por su cuenta; si solo (b), se
copia siempre; si fallan las dos, plan B (sección 3).

### 4.2 Qué se manda a Claude

Una petición de texto, sin imagen: lo seleccionado y, si lo hay, la oración de
contexto. Usa el modelo elegido en Ajustes y la respuesta llega en JSON con
esquema (`output_format: json_schema`), igual que las capturas.

### 4.3 Qué devuelve: cuatro casos

Claude decide el caso:

- **word**: una palabra o un bloque de varias palabras. Si la selección es
  parte de un bloque mayor que solo tiene sentido entero (seleccionó «get» en
  «get back to you»), **explica y guarda el bloque**, y lo dice.
- **verb**: un verbo conjugado («went», «has been working»).
- **pattern**: una estructura («look forward to + -ing», «want someone to»,
  «good at»).
- **sentence**: una oración entera o más.

Campos, según el caso (el esquema exacto lo fija el plan):

| Campo | Qué es |
|---|---|
| `unit` | Lo que se explica: la selección o el bloque que la contiene |
| `kind` | word, verb, pattern o sentence |
| `meaning` | Glosa en español **de la acepción de esta oración**, de 1 a 6 palabras |
| `meanings` | Solo sin contexto: hasta 3 acepciones comunes, la más frecuente primero |
| `sentenceTranslation` | La oración de contexto en español natural |
| `inTranslation` | El trozo de `sentenceTranslation` que corresponde a `unit`, para resaltarlo |
| `verb` | Infinitivo y su español, tiempo verbal (nombre en español) y el tiempo español que le corresponde, las 5 formas (base, -s, pasado, participio, -ing), si es irregular |
| `pattern` | La fórmula con hueco («look forward to + -ing») y una nota de 40 palabras como mucho: la regla, el ejemplo de la oración y el contraste con el español |
| `parts` | Solo en sentence: de 3 a 6 trozos de la oración con su español |
| `warning` | Opcional, 25 palabras como mucho: falso amigo o trampa típica del hispanohablante («no es "regresar" aquí») |
| `level` | Nivel MCER estimado de esa acepción (A1…C2) |

Un verbo dentro de un patrón o de una oración trae también su `verb`, y una
oración trae los verbos que tenga. En una oración va como mucho una nota de
gramática.

**Comprobación local.** Si hay `sentenceTranslation` e `inTranslation`, Parla
comprueba en el Mac que `inTranslation` aparece de verdad en la traducción
antes de resaltarlo. Si no aparece, no resalta: es la señal de que Claude
pudo elegir mal la acepción.

### 4.4 La tarjeta

Va en el panel, con las capturas, y se comporta como ellas: llega abierta,
las anteriores se pliegan en una línea, ✕ la quita. Título «📖 Consulta» y,
plegada, la unidad y su glosa.

```
word, con contexto                  verb
┌──────────────────────────────┐    ┌──────────────────────────────┐
│ ⌄ 📖 get back to    A2  🔊 ✕ │    │ ⌄ 📖 went           A1  🔊 ✕ │
│ = responderle a alguien      │    │ went → go (ir)               │
│ «...we will get back to you» │    │ Pasado simple → «fue / iba»  │
│ «...te responderemos...»     │    │ go · goes · went · gone ·    │
│ ⚠ No es «regresar» aquí      │    │ going   ⚠ irregular          │
│               [ Guardar ]    │    │               [ Guardar ]    │
└──────────────────────────────┘    └──────────────────────────────┘

pattern                             sentence
┌──────────────────────────────┐    ┌──────────────────────────────┐
│ look forward to + -ing       │    │ I'll look into it tomorrow.  │
│ = tener ganas de algo        │    │ Lo reviso mañana.            │
│ «to» aquí es preposición,    │    │ I'll · lo haré (will)        │
│ no parte del verbo: va -ing. │    │ look into · revisar          │
│ En español: «tengo ganas de  │    │ tomorrow · mañana            │
│ verte», con infinitivo.      │    │ Verbo: look → futuro (will)  │
│               [ Guardar ]    │    │               [ Guardar ]    │
└──────────────────────────────┘    └──────────────────────────────┘
```

- La oración de contexto se ve con la unidad marcada, y su traducción con
  `inTranslation` marcado.
- Sin contexto, en vez de la oración van las `meanings` y una línea: «Para el
  significado exacto, selecciona la oración entera».
- En una tarjeta **sentence**, cada palabra y cada trozo de `parts` se pueden
  pulsar: abren una consulta nueva de esa unidad con la oración como
  contexto, sin volver a la otra app. (El panel nunca toma el foco; pulsar es
  más fiable ahí que seleccionar con el ratón.)
- 🔊 lee la unidad con la voz de inglés elegida.
- Mientras llega la respuesta, la tarjeta enseña lo seleccionado y un
  indicador, como las capturas.

### 4.5 Guardar y «Para estudiar»

**Guardar** crea un registro nuevo en SwiftData con lo que el repaso futuro va
a necesitar:

- la unidad, su caso y su glosa;
- su **forma base** (`lemma`), que da Claude: «go» para «went», «get back to»
  para «got back to», la fórmula para un patrón;
- la oración de contexto y su traducción, si las hubo;
- el verbo (infinitivo, tiempo, formas), el patrón y su nota, el aviso;
- el nivel estimado;
- la fecha y el nombre de la app de donde salió.

**Qué es «lo mismo».** La glosa cambia un poco en cada llamada («responderle»,
«responder»), así que no sirve para comparar. Al consultar, Parla manda con la
petición las glosas ya guardadas de esa forma base (si las hay), y Claude
indica si la acepción de ahora es una de ellas. Si lo es, el botón dice «Ya
guardada · añadir este ejemplo»: la oración nueva se suma a ese registro como
otro ejemplo (encontrarla en otro contexto ayuda a retenerla). Si no, es un
registro nuevo: cada acepción cuenta como una palabra nueva.

**Sin contexto** no hay una glosa única: cada una de las `meanings` lleva su
propio Guardar, y el registro se guarda sin oración.

**Una oración** se guarda entera, con su traducción, sus `parts` y sus verbos
dentro del mismo registro.

En Estudio aparece una sección nueva, **Para estudiar**, junto a Historial y
Cuadernos: la lista de lo guardado, lo más reciente arriba, cada fila con la
unidad, la glosa y la oración con la unidad marcada. Se puede borrar con clic
derecho y escuchar con 🔊. El repaso llegará en el proyecto siguiente.

Las consultas **no** van al Historial: se quedan en el panel como las
capturas, y solo lo guardado persiste.

### 4.6 Casos límite

- **Selección en español:** la tarjeta dice «Esto está en español» y sugiere
  ⌃⌥C; no se manda nada a la API.
- **Selección larga** (más de unas 600 letras): no se manda; la tarjeta pide
  seleccionar menos y recuerda que para textos largos está ⌃⌥C.
- **Código o texto sin lenguaje:** Claude lo dice («No hay nada que explicar
  aquí»), como el `skip` de las capturas.
- **Error de red o de la API:** como en las capturas, con Reintentar.
- **Sin clave de API:** el aviso de siempre.

### 4.7 Convivencia con la sincronización por iCloud

La rama `feat/sync-icloud-impl` (sin fusionar, espera el visto bueno de Edwin)
cambia cómo se abre la base de datos y el identificador de la app, y exige
modelos compatibles con CloudKit. Esta función se construye sobre `main`, con
el modelo nuevo ya compatible: sin atributos únicos (lo duplicado se evita con
la regla de 4.5, no con la base de datos), todos los atributos con valor por
defecto y relaciones opcionales con inversa. Si la sincronización entra
después, la lista se sincroniza con lo demás. El cambio de identificador hará
que macOS pida otra vez el permiso de Accesibilidad una sola vez.

### 4.8 Privacidad

A la API va lo seleccionado y, si la hubo, la oración de alrededor. Nada más
de la otra app: ni la pantalla ni el resto del documento. El recuadro que se
lee para buscar la oración se procesa en el Mac y se descarta. El README lo dice en
«Cómo funciona».

### 4.9 Doble clic en los textos de Parla (2026-12-27)

⌃⌥E no sirve dentro del panel: nunca toma el foco, así que el atajo lee la app
de detrás. En el inglés de una captura (Bloques e Intercalado) y del historial,
el doble clic consulta la palabra con su oración como contexto, y el triple, la
oración. El español no responde.

Edwin eligió que la explicación salga **debajo de la oración**, y no como una
tarjeta nueva arriba del panel (que además pliega la captura que se está
leyendo): los ojos no se mueven del sitio. Hay una sola a la vez, no entra en la
lista del panel y se guarda igual que las demás. Lo que no se manda (sin clave,
muy largo, en español) también se dice ahí, porque en Estudio el panel no se ve.

El inglés pasa de `Text` a un `NSTextView` (`EnglishText`), como en «Escuchar»:
SwiftUI no dice qué palabra se pulsó.

**Arrastrar (2026-12-28).** Edwin quería tres palabras y solo le salían una o la
oración: el trozo pedía doble clic *sin soltar* y arrastrar, y nadie lo adivina.
Ahora un arrastre normal marca palabras enteras y consulta al soltar. Una sola
letra es la mano que tiembla y no cuenta. Al apretar se quita lo marcado: tras
unos 0,2 s quieto sobre una palabra marcada, macOS la tomaba para moverla en vez
de seleccionar.

## 5. Pruebas

- **Core:** sacar la oración que contiene un rango dentro de un texto; sacarla
  de líneas leídas con posición (la selección partida entre dos líneas, dos
  apariciones y gana la cercana al puntero, la selección que no está); el
  prompt nuevo dice lo que este diseño pide (glosa de la acepción del
  contexto, bloque antes que palabra, nota de 40 palabras como mucho);
  decodificar los cuatro casos desde JSON; la comprobación de
  `inTranslation`.
- **App:** guardar y no duplicar; la sección Para estudiar; la tarjeta en sus
  cuatro casos, revisada con el render a PNG; el portapapeles se devuelve
  intacto, con un portapapeles falso.
- **Con Edwin delante:** la prueba del sandbox (4.1), y el atajo en Orca, en la
  app de Claude, en Chrome y en Safari. Desde la terminal no se pueden simular
  selecciones ni pulsaciones en este Mac, así que hace falta un gancho por
  variable de entorno que dispare una consulta con un texto dado.

## 6. Lo que queda al constructor

El esquema JSON exacto y el texto del prompt; el límite de tiempo del ⌘C; el
tamaño del recuadro que se lee y el criterio exacto para unir líneas vecinas;
el tamaño de la oración de contexto cuando el texto no tiene puntos; cómo se parte en palabras pulsables una tarjeta sentence; el diseño
visual fino dentro del estilo actual de las tarjetas; el icono de Para
estudiar.
