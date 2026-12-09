# Parla — práctica de escucha: diseño

**Fecha:** 2026-12-08
**Estado:** borrador para revisión
**Rama:** `feat/practica-de-escucha`

## 1. Problema

Edwin usa «Escuchar» (🔊 en la tarjeta de una captura) para estudiar textos
largos en inglés. Hoy el botón lee el texto entero de principio a fin, a
velocidad normal, sin controles: pulsarlo otra vez vuelve a empezar. No puede:

- repetir unas palabras o una frase concreta hasta que le suenen;
- saltar a la oración siguiente o volver a la anterior;
- pausar;
- cambiar la velocidad;
- elegir la voz. Tiene Zoe (Premium) y Ava (Premium) descargadas. La elección
  automática ya pone las premium primero, pero entre dos premium desempata por
  orden alfabético y siempre gana Ava.

Al revisar las voces salió una duda. Las voces de Siri
(`com.apple.siri.natural.*`: «Voice 4», «Voice 6», Carmen, Luisa) aparecen en
`AVSpeechSynthesisVoice.speechVoices()`, pero poder usarlas depende del
proceso que las pide:

- en un script ejecutado con `swift`, `AVSpeechSynthesisVoice(identifier:)` las
  crea y `write` da audio real;
- en un binario compilado aparte, devuelve `nil`.

Dentro de Parla, comprobado con `PARLA_PROBE_VOICES=1` el 2026-12-09:
`speechVoices()` da 185 voces y **ninguna de Siri** (un script da 198, cinco de
ellas de Siri). Así que Parla no puede usarlas y tampoco hay un error hoy:
`Speaker.bestVoice` nunca ve a Carmen, y los subtítulos en español suenan con
Paulina (`com.apple.voice.compact.es-MX.Paulina`). Zoe y Ava (Premium) y Ava
(Enhanced) se crean por su identificador y dan audio con `write`. Para el
español, la mejor voz que Parla puede usar es una compacta, hasta que Edwin
descargue una mejorada o premium en español.

Comprobado con un script aparte: Zoe (Premium) funciona con
`write(_:toBufferCallback:toMarkerCallback:)`, que es lo que usa Parla. Entrega
marcas de palabra y de oración con su desplazamiento en el audio. Sintetizar dos
oraciones tarda ~0,9 s en total, y el primer buffer llega antes.

## 2. Objetivo

Estudiar y practicar un texto largo de oído: elegir qué escuchar, repetirlo las
veces que haga falta y seguir adelante saltando la oración o subiendo la
velocidad, con la voz que Edwin prefiera.

**No es objetivo:**

- leer la selección de cualquier app (necesita Accesibilidad, que una app con
  sandbox no consigue fácil; macOS ya trae «Leer selección»);
- conservar listas y tablas en la ventana de escucha: se ven como líneas;
- controles para la voz de los subtítulos (pausar, saltar, velocidad): tiene
  que seguirle el paso al vídeo y se queda como está;
- guardar el audio, grabarse uno mismo o puntuar la pronunciación;
- definiciones al pulsar una palabra.

**Sería un fracaso aunque funcione:**

- que los subtítulos del sistema oigan la voz de Parla y la transcriban: el
  audio sigue generándose dentro de Parla con su propio `AVAudioEngine`, como
  hoy;
- que pulsar una oración o soltar una selección tarde en sonar lo bastante
  como para notarse (más de ~0,5 s con una voz premium);
- que el resaltado de la palabra vaya desfasado del audio;
- que la voz de los subtítulos empeore o deje de sonar.

## 3. Enfoques considerados

- **A. Controles en la tarjeta.** Una barra con ⏯, ⏮/⏭ por oración y
  velocidad. Pulsar una oración empieza a leer desde ahí. Conserva tablas y
  listas, pero SwiftUI no dice qué texto está seleccionado, así que no se
  pueden elegir palabras sueltas. Además, un texto largo no cabe cómodo en el
  panel flotante. No cubre «practicar ciertas palabras». Descartado.
- **B. Ventana de escucha (elegido).** 🔊 abre una ventana con el inglés en una
  vista de texto nativa (`NSTextView`). Seleccionar palabras las lee, 🔁 las
  repite, se resalta la palabra que suena y hay ⏮/⏭ por oración, ⏯,
  velocidad y voz. Pierde el formato de tablas y listas, y cuesta más.
- **C. Leer la selección de cualquier app con un atajo global.** Descartado:
  necesita el permiso de Accesibilidad y macOS ya lo hace con «Leer
  selección».

Edwin dejó el cómo en mis manos («haz la mejor») y fui con B. Lo aprobó
(«dale») junto con estos añadidos: selectores de voz en Ajustes, la misma
ventana desde el historial y la velocidad de los subtítulos sin tocar.

## 4. Diseño

### 4.1 Ventana de escucha

```
┌ Escuchar ─────────────────────────────────┐
│ Revenue grew by 12% this quarter.         │
│ [However, operating costs] rose faster    │ ← selección: suena solo esto
│ than ▓expected▓, which …                  │ ← palabra que suena
│                                           │
│  ⏮   ⏯   ⏭   🔁   0.75× ▾   Zoe ▾         │
└───────────────────────────────────────────┘
```

- **Una sola ventana**, reutilizada. Abrirla con otro texto para lo que suena y
  cambia el contenido. Es una `NSWindow` con contenido SwiftUI, creada por
  `WindowCoordinator` como Estudio, porque el panel flotante tiene que poder
  abrirla. Es una ventana normal, no flotante, y recuerda su tamaño y posición.
  Título: «Escuchar».
- **El texto** es el `spokenText` de la tarjeta (el lado en inglés, sin
  Markdown): párrafos y líneas como saltos de línea, con `Theme.english` a
  tamaño de lectura cómodo. Es de solo lectura pero seleccionable, y se
  desplaza solo para que la palabra que suena siempre esté a la vista.
- **Al abrirla desde 🔊** empieza a sonar desde el principio. Desde el
  historial también.

### 4.2 Interacción

| Gesto | Qué pasa |
|---|---|
| Clic sin arrastrar | Empieza a sonar desde el principio de la oración donde se pulsó. Espera ~250 ms antes de sonar: si llega un segundo clic, es un doble clic y no suena la oración. |
| Seleccionar (arrastrar, doble clic en una palabra…) | Al soltar el ratón suena solo la selección. Un doble clic en una palabra lee solo esa palabra. |
| ⏯ (o espacio) | Pausa y reanuda en el mismo punto. Al final del texto, vuelve a empezar. Con selección, reproduce la selección. |
| ⏮ (o ←) | Si la oración actual lleva más de ~1,5 s sonando, la repite desde su principio; si no, va a la anterior (como un reproductor de música). Con selección, la quita y va a la oración donde empieza. |
| ⏭ (o →) | Oración siguiente. Con selección, la quita y va a la oración siguiente a la que contiene su final. |
| 🔁 | Interruptor. Encendido, repite sin parar la unidad actual: la selección si la hay, si no, la oración que suena. Se apaga solo al cerrar la ventana. |
| Velocidad | Menú: 0.5×, 0.75×, 1×, 1.25×, 1.5×, 2×. Se guarda entre sesiones. Cambiarla mientras suena sigue desde la palabra actual a la nueva velocidad. |
| Voz | Menú con las voces del idioma del texto (§4.4). Es la misma preferencia que en Ajustes. Cambiarla mientras suena sigue desde la palabra actual. |
| Clic fuera de la selección | La quita y empieza a sonar desde esa oración. |

La palabra que suena se resalta con un fondo en `Theme.accent`. La selección
se ve con su color de sistema mientras suena.

### 4.3 Reproductor (`ListeningPlayer`, nuevo)

Aparte de `Speaker`. `Speaker` sigue sirviendo a los subtítulos con su cola;
el reproductor de la ventana necesita otro modelo.

- **Oraciones:** el texto se parte con `NLTokenizer(unit: .sentence)` en
  rangos UTF-16 (`NSRange`), las mismas coordenadas de `NSTextView`.
- **Qué se sintetiza:**
  - Para «desde aquí», del punto de inicio al final del texto en una sola
    `AVSpeechUtterance`, para que la prosodia fluya entre oraciones. Los
    buffers se programan en un `AVAudioPlayerNode` según llegan, así que
    empieza a sonar con el primero.
  - Para una selección o para 🔁, solo ese rango. Sus buffers se guardan y se
    vuelven a programar en cada vuelta, sin sintetizar otra vez.
- **Saltar, cambiar velocidad o voz:** se descarta lo pendiente y se sintetiza
  de nuevo desde el nuevo punto. Un contador de generación descarta los
  buffers viejos, como en `Speaker`.
- **Marcas:** `toMarkerCallback` da las marcas de palabra y de oración, con su
  rango dentro de la subcadena sintetizada y su desplazamiento en el audio. Se
  traducen a rangos del texto completo. La palabra actual sale de comparar la
  posición del reproductor (`playerTime(forNodeTime:)`) con esos
  desplazamientos.
- **Pausa:** `player.pause()` / `player.play()`. La síntesis puede seguir de
  fondo.
- **Velocidad:** `utterance.rate = AVSpeechUtteranceDefaultSpeechRate × factor`,
  acotado a `AVSpeechUtteranceMinimumSpeechRate…MaximumSpeechRate`. La escala
  de `rate` no es lineal: quien lo construya calibra los seis pasos para que
  suenen aproximadamente a lo que dice la etiqueta.
- **Idioma:** lo decide quien abre la ventana, no la ventana. El lado en inglés
  de una tarjeta es inglés por definición: así se evita que `NLLanguageRecognizer`
  se equivoque con textos cortos («Bravo!» sale portugués, «Taxi!» rumano). La
  única excepción son las capturas de «entender»: su original puede estar en
  otro idioma (francés, por ejemplo), así que solo ahí se detecta con
  `Speaker.language(of:)`. Si el idioma detectado no tiene voces que se puedan
  usar, se lee en inglés.
- **Voz:** la guardada para ese idioma (§4.4) o, si no hay, la automática.
- **Primera vez de una voz:** el primer buffer de una voz tarda 1,8–2,4 s la
  primera vez que se usa desde que arranca la app. Después llega en ~15 ms. Al
  abrir la ventana se empieza a leer en el acto, y eso ya calienta la voz. El
  límite de ~0,5 s de §2 vale con la voz ya caliente. Cambiar a una voz que no
  se ha usado aún puede tardar esos ~2 s una vez.
- **Micrófono:** mientras la ventana suena, el modo Voz no le pasa al
  transcriptor el audio del micrófono, y lo vuelve a pasar al pausar o parar. Sin
  esto, por altavoces el micrófono oye el inglés de la voz, sin cancelación de
  eco: el transcriptor de español lo convierte en frases sin sentido, que se
  vuelven tarjetas y, en modo al vuelo, peticiones pagadas a Claude en cada
  vuelta de 🔁. Lo que Edwin diga mientras suena la voz se pierde. Quien lo
  construya decide si se descartan los buffers o se cambian por silencio,
  según lo que tolere el transcriptor.
- **Concurrencia:** igual que `Speaker`. Es `@MainActor`, con cierres
  `@Sendable` para los callbacks del sintetizador y del reproductor. Con
  Swift 6 estricto.
- **Convivencia con los subtítulos:** no se cortan entre sí, como hoy entre
  `captureSpeaker` y `subtitleSpeaker`.

La lógica pura va en tipos sin AVFoundation para poder probarla: partir en
oraciones, qué oración contiene un desplazamiento, la regla de ⏮ (reiniciar
o ir a la anterior), qué unidad repite 🔁, traducir marcas de la subcadena al
texto completo y qué palabra suena en un instante dado.

### 4.4 Voces

- **Primero, comprobar en Parla** si las voces de Siri se pueden crear (§1).
  Hecho: dentro de Parla no aparecen. `Speaker` pasa a escribir en el log el
  identificador de la voz elegida, no solo su idioma.
- **Catálogo de voces** (nuevo, en la app): las voces de un idioma que se
  pueden usar de verdad. Quita las de broma (`isNoveltyVoice`) y las que
  `AVSpeechSynthesisVoice(identifier:)` no puede crear en este proceso. Nunca
  filtra por el prefijo del identificador: si las de Siri funcionan dentro de
  Parla, se ofrecen, con su nombre y «Siri», por ejemplo «Voice 4 (Siri) —
  EE. UU.». Si se escondieran funcionando, los subtítulos bajarían de Carmen a
  una voz compacta. Las ordena
  con premium y mejoradas primero, luego el acento preferido (EE. UU. en
  inglés, latinoamericano en español), y luego el nombre. Cada una se etiqueta
  con su nombre del sistema, que ya incluye «(Premium)» o «(Enhanced)», y el
  acento: «Zoe (Premium) — EE. UU.».
- **`Speaker.bestVoice`** deja de elegir voces que no se pueden crear. Si en
  Parla las de Siri fallan, el español de los subtítulos vuelve a sonar con una
  voz en español.
- **Preferencias nuevas:**
  - `voiceIDs: [String: String]`, la voz elegida por idioma, con el código de
    dos letras como clave. Sin entrada para un idioma es «Automática»: la
    elección de hoy, sin voces que no se puedan crear. Un identificador guardado
    que ya no existe (voz borrada) también cuenta como «Automática».
  - Ajustes enseña inglés y español. El menú de voz de la ventana guarda en el
    idioma del texto, así que una captura en francés recuerda su voz francesa.
  - `listeningSpeed`, que por defecto es 1×.
- **Ajustes › Voz** (sección nueva):
  - Picker «Inglés» y picker «Español (subtítulos)», cada uno con «Automática»
    y el catálogo, y un botón «Probar» que lee una frase corta con esa voz.
  - Una línea que explica dónde descargar más voces, con un botón que abre
    Ajustes del Sistema › Accesibilidad › Contenido leído.
- **Subtítulos:** usan la voz de español elegida. Un cambio se nota a partir de
  la siguiente frase. Su velocidad (1,15×) no cambia.

### 4.5 Entradas

- **Panel:** 🔊 en `CaptureCardView` abre la ventana con el texto de la tarjeta
  y empieza a sonar. `AppState.hear(_:)` pasa a hacer eso, y `captureSpeaker`
  desaparece. En el árbol de trabajo hay cambios sin confirmar que pliegan las
  capturas anteriores del panel (`HeaderButton`, `onDismiss`). Mantienen
  `onHear` → `state.hear`, y este trabajo se construye encima de ellos.
- **Historial:** «Escuchar» en el menú contextual de cada fila, encima de
  «Copiar el inglés». Lee `plainEnglishText`. Vale para todas las filas, no
  solo las capturas: voz y subtítulos también tienen un lado en inglés.

### 4.6 Pruebas

- **Tests unitarios de la lógica pura (§4.3):** texto de una oración y de
  varias; varios párrafos; un clic en el espacio entre oraciones; ⏮ antes y
  después del umbral; ⏮ en la primera oración; ⏭ en la última; 🔁 con
  selección y sin ella; marcas con desplazamiento a mitad del texto; texto con
  emojis o acentos (para comprobar los rangos UTF-16).
- **Tests del catálogo de voces** con `VoiceOption` inventados, como los de
  `SpeakerTests`: orden, filtros y qué pasa con un identificador guardado que
  ya no existe. `bestVoice` nunca devuelve una voz que no se puede crear.
- **Tests de `Preferences`:** las preferencias nuevas y sus valores por defecto.
- **Tests del idioma:** el lado en inglés se lee siempre en inglés. Una captura
  de «entender» se detecta, y si el idioma detectado no tiene voces, cae a
  inglés.
- **Prueba en la app real** (ver la memoria sobre probar apps GUI en este Mac:
  `osascript` no puede enviar teclas, así que se usan los hooks de
  `DebugHooks`): abrir la ventana desde una captura, comprobar que suena con
  Zoe, que el resaltado avanza y que ⏭ salta.

## 5. Decisiones que tomé yo (revisables)

- Ventana normal, no flotante, y una sola reutilizada.
- Clic = desde esa oración; soltar una selección = suena en el acto, sin
  pulsar ⏯.
- ⏮ repite la oración actual si lleva más de ~1,5 s; si no, va a la anterior.
- Pasos de velocidad 0.5×–2× en un menú, no un deslizador.
- Velocidad con `utterance.rate` (resintetiza) y no con `AVAudioUnitTimePitch`:
  a velocidad baja suena más natural, y eso importa para aprender.
- Sintetizar desde el punto de inicio hasta el final en una sola utterance, y
  no oración por oración: evita cortes entre oraciones.
- Resaltar solo la palabra, no la oración entera.
- «Escuchar» en todas las filas del historial, no solo en las capturas.
- Selector de voz también en la ventana, además de en Ajustes.
- 🔁 se apaga al cerrar la ventana; la velocidad y la voz se guardan.
- Un clic espera ~250 ms antes de sonar, para no oír el principio de la
  oración en un doble clic.
- La voz se guarda por idioma, no solo para inglés y español.
- El idioma lo da el lado en inglés de la tarjeta; solo se detecta en las
  capturas de «entender».
- Las voces de Siri se ofrecen si funcionan dentro de Parla, y nunca se
  esconden por su identificador.
- Mientras suena la ventana, el modo Voz no le pasa el micrófono al
  transcriptor.

## 6. Queda para quien lo construya

- Calibrar los pasos de velocidad (§4.3).
- Detectar «soltar el ratón» en `NSTextView` (subclase con `mouseUp` o
  comprobando `NSEvent.pressedMouseButtons`), para no leer a mitad de un
  arrastre.
- Cómo se resalta con TextKit 2 (atributos de renderizado de
  `NSTextLayoutManager`) sin tocar el texto.
- Que espacio, ← y → lleguen a la ventana y no muevan el cursor de la vista de
  texto.
- Tamaños, espaciados e iconos de la barra, siguiendo `Theme`.
- La frase de «Probar» de cada idioma.
