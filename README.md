# Parla

App de macOS que escucha lo que dices en español, o lee lo que capturas de la
pantalla, y muestra, en una ventana flotante sobre cualquier aplicación, cómo se diría en inglés **y por qué se dice
así**.

El objetivo no es traducir: es aprender. Cada tarjeta explica en qué se diferencia
lo que dijiste de lo que el inglés exige — falsos amigos, preposición regida,
tiempo verbal, orden de palabras.

```
┌──────────────────────────────────────────────┐
│ «necesito que me avises cuando llegues»      │
│                                              │
│ I need you to let me know when you get in.   │
│                                              │
│ • "Avisar" casi nunca es "advise": eso       │
│   significa aconsejar. Aquí es "let me know".│
│ • Tras "when" con sentido de futuro, el      │
│   inglés usa presente: "when you get in".    │
│                                              │
│  let me know   get in                        │
└──────────────────────────────────────────────┘
```

## Cómo funciona

| Etapa | Dónde corre |
|---|---|
| Transcripción de voz | **En tu Mac.** `SpeechAnalyzer` (macOS 26), sin conexión |
| Traducción y explicación | API de Anthropic, con el modelo que elijas (Opus 5.5 por defecto) |
| Lectura de capturas | API de Anthropic: la imagen de la región que seleccionas |
| Subtítulos del sistema | **En tu Mac.** `SpeechAnalyzer` en inglés, la traducción de Apple y una voz de Apple, sin conexión |
| Consulta de lo seleccionado | API de Anthropic, al pulsar ⌃⌥E, una palabra de la tarjeta o al seleccionar en el inglés de Parla: el texto, su oración y las acepciones parecidas que ya guardaste |
| Revisión de la libreta | API de Anthropic, solo al pulsar «Revisar», el texto y su contexto, con los datos sensibles tapados |
| Historial | SQLite local vía SwiftData |

**Tu audio nunca sale del equipo.** Solo viaja el texto transcrito.

**Las capturas sí salen:** la imagen de la región que seleccionas viaja a la API.
No se guarda en tu Mac; al historial va solo el texto que Claude leyó en ella.

**Los subtítulos no salen:** el audio del sistema se transcribe, se traduce y se
lee en voz alta en tu Mac. En ese modo no se manda nada a la API.

**La libreta solo manda lo que escribes al pulsar «Revisar»** (o «Corrígelo ya»
sin revisión previa), y antes tapa en tu Mac correos, enlaces, teléfonos, números
largos y cadenas con forma de clave. El texto completo de cada nota se borra a
los 30 días; se quedan, sin límite, la frase donde estaba cada error, el error,
su corrección y su tema.

**De una consulta (⌃⌥E) sale lo que seleccionas y la oración donde está.** Si la
app no da la oración, Parla la busca leyendo un recuadro de la pantalla alrededor
del puntero: esa imagen se lee en tu Mac y no sale de él. Viaja solo la oración; si
el texto no tiene puntos, como en un terminal, hasta 300 letras de alrededor. No
consultes al lado de una contraseña o una clave a la vista.

## Requisitos

- macOS 26.4 o posterior
- Xcode 26 (solo para compilar)
- Una clave de API de Anthropic — se guarda en el Llavero, nunca en disco

## Uso

1. Abre Parla. Vive en la barra de menú, no en el Dock. La primera vez sale una
   bienvenida que te pide la clave de API (la comprueba antes de guardarla), los
   permisos de micrófono y de pantalla, y te enseña los atajos. Cualquier paso se
   puede saltar: lo que falte queda como aviso, con un botón para resolverlo.
2. El icono de la barra abre un menú emergente con los modos (Voz, Captura,
   Subtítulos y Lectura en vivo), la Libreta, sus atajos, los avisos y la última
   frase.
3. Pulsa Voz y habla en español.

**Estudio** (desde el menú emergente) reúne el historial, los cuadernos y los
ajustes. En el menú lateral están los filtros del historial (Todo, Voz,
Capturas, Subtítulos y Favoritas) y, debajo, Para estudiar y tus cuadernos: los creas con el
botón +, y con clic derecho los editas (Editar…) o los borras (Borrar…). Ajustes
queda abajo del todo. A la derecha ves la lista y, al elegir una frase, su
detalle: buscas, marcas frases con la estrella, las escuchas, copias el inglés o
las borras. En un cuaderno puedes ver todas las líneas o solo las guardadas, y
quitar una línea guardada. ⌘, abre Ajustes, donde eliges el modelo, el
micrófono, la salida de audio del Mac y los atajos.

La escucha es una sesión que enciendes y apagas: no se queda escuchando de fondo.
El panel muestra las tres frases más recientes, la nueva arriba; el resto pasa al
historial, que es buscable.

### Al vuelo o en lote

En Ajustes › **Cuándo traducir** eliges entre dos formas de trabajar:

- **Cada frase al vuelo.** La tarjeta sale unos segundos después de hablar. Una
  petición a la API por frase.
- **Acumular y traducir cuando yo lo pida.** Las frases se quedan en una cola y
  no se manda nada hasta que pulsas «Traducir». Apagar la escucha tampoco manda
  nada: la cola sobrevive.

El lote no solo gasta menos. Como el modelo ve la sesión entera de una vez,
añade un bloque de **patrones**: los errores que repites, con cuántas frases de
cuántas, que es justo lo que no se ve mirando las tarjetas de una en una.

Los lotes de más de 20 frases se parten en varias peticiones. Si una se cae, sus
frases vuelven a la cola con el motivo a la vista y el botón de traducir hace de
reintento; el resto del lote llega igual.

### Capturar la pantalla

Pulsa **⌃⌥C** (o Captura en el menú emergente) y arrastra un
rectángulo sobre el texto, como con ⌘⇧4. Esc cancela sin gastar nada. Parla
decide qué hacer con lo que ve:

- **Español** → cómo se dice en inglés y por qué, igual que con la voz.
- **Inglés que escribiste tú** (una caja de redacción, tus burbujas en un chat,
  un correo que estás redactando) → la versión corregida y qué estaba mal.
- **Inglés de otra persona** → qué significa y qué tiene de no evidente.

Si se equivoca de caso, «¿No era eso?» en la tarjeta vuelve a mandar la misma
imagen con el caso que elijas.

La tarjeta enseña el **original** y el resultado en dos bloques; el porqué va
plegado debajo, con cuántas explicaciones trae. La captura nueva llega abierta
y las anteriores se pliegan en una línea (el caso, el principio del original y
la hora): un clic la abre otra vez, sin recorrer textos largos. El panel guarda
las diez últimas capturas, además de las frases de voz. La ✕ de una tarjeta la
quita del panel; sigue en el historial.

El selector de la cabecera cambia entre **Bloques** (el original entero y,
debajo, el resultado entero) e **Intercalado**: cada oración del original con
su traducción justo debajo, también dentro de las listas y celda a celda en las
tablas. La elección vale para todas las capturas del panel y se recuerda. Si en
un párrafo el original y la traducción no tienen las mismas oraciones, ese
párrafo se ve entero bajo entero; si no tienen la misma forma (otro número de
ítems o de filas), la tarjeta se queda en Bloques y lo dice. Funciona también
con las capturas anteriores: se empareja en el Mac, sin volver a llamar a la API.

La primera vez macOS pide el permiso de **Grabación de pantalla**. Después de
darlo hay que cerrar Parla y volver a abrirla. Como cada compilación firmada ad
hoc es una app nueva para macOS, tras cada `make install` hay que volver a darlo.

La selección es una capa propia, no la de ⌘⇧4: dentro del sandbox,
`screencapture -i` termina sin mostrar la cruz. La región se captura con
ScreenCaptureKit.

### Consultar lo seleccionado

Selecciona una palabra, un trozo o una oración en inglés en cualquier app y pulsa
**⌃⌥E**. En el panel sale una tarjeta que lo explica *en esa oración*, sin
quitarte de la app donde estás:

- **Una palabra o un bloque** → qué significa ahí. Si seleccionas «get» en
  «get back to you», explica el bloque entero y te lo dice.
- **Un verbo conjugado** → su infinitivo, el tiempo con su equivalente en
  español y sus formas.
- **Un patrón** (*look forward to + -ing*) → la fórmula y por qué va así.
- **Una oración** → su traducción y qué hace cada parte. Pulsa una palabra o una
  parte para consultarla.

En los textos de Parla no hace falta el atajo. En el inglés de una captura
(Bloques o Intercalado) y en el del historial:

- **Doble clic** en una palabra la explica justo debajo de su oración, sin mover
  lo que estás leyendo ni abrir otra tarjeta.
- **Arrastrar** sobre varias palabras explica ese trozo. Se marcan enteras: no
  hace falta atinarle al borde. Con un clic al principio y ⇧ clic al final es
  lo mismo.
- **Triple clic** explica la oración entera.

Hay una explicación a la vista cada vez: elegir otra cosa la cambia y la ✕ la
quita.

Parla lee la selección de las otras apps con el permiso de **Accesibilidad**, que macOS pide la
primera vez; si Parla no sale en la lista de Ajustes del Sistema, añádela con
«+». En las apps que no dan su texto así, copia la selección un instante y deja
tu portapapeles como estaba. Si no consigue ver la oración, enseña los
significados más frecuentes para que elijas.

No manda nada si no hay texto seleccionado o si pasa de 600 letras; tampoco si
está claramente en español (con una o dos palabras sueltas no siempre se
distingue). Para esos textos está la captura.

**Guardar** lo lleva a **Para estudiar**, en Estudio, con su oración y su
traducción. Si ya tenías esa acepción, te ofrece añadir la oración como otro
ejemplo en vez de repetirla. Con clic derecho la escuchas o la borras. Las
consultas que no guardas no quedan en el historial.

#### Repasar lo guardado

Desde el día siguiente, lo que guardaste vuelve en el panel: una línea, **🔁
Repaso**, encima de lo que hayas pedido. Al pulsarla sale la oración con la
palabra marcada. Intenta recordar qué significa, pulsa **Ver respuesta** y di
cómo fue:

- **La sabía**: vuelve a los 3 días, y luego a los 7, 16, 35, 75 y 150.
- **Me costó**: vuelve antes de lo que le tocaría.
- **No me acordé**: sale otra vez en el mismo repaso, hasta que la recuerdes, y
  el plazo baja a la mitad.

Cada día entran como mucho 6 nuevas y 30 en total. Si dejas de repasar unos
días no se acumula todo de golpe: primero vuelve lo atrasado, y las nuevas
esperan. La ✕ lo deja por hoy; el menú de la barra lo sigue ofreciendo en
**Repasar lo guardado**. No usa internet ni gasta tokens.

### Escuchar

🔊 en la tarjeta de una captura abre la ventana **Escuchar** con su inglés y
empieza a leerlo, con la palabra que suena resaltada. Sirve para practicar un
texto de oído:

- **Un clic** empieza a leer desde esa oración.
- **Seleccionar** unas palabras (arrastrando, o con doble clic en una) lee solo
  la selección.
- **⏮ / ⏭**, o **← / →**, van por oraciones; ⏮ repite la oración si ya lleva
  un rato sonando. **Espacio** pausa y reanuda.
- **🔁** repite sin parar la selección, o la oración que suena, con una pausa
  corta entre vueltas.
- **Velocidad** de 0.5× a 2×; se recuerda. A 0.5× suena a ~0.56×: las voces de
  Apple no van más despacio.
- **La voz** se elige en Ajustes › Voz (también desde la ventana). Las premium
  como Zoe suenan mucho mejor.

También se abre desde el historial: clic derecho en una fila › Escuchar. Si el
modo Voz está encendido, no oye la ventana mientras suena.

### Subtítulos de lo que suena

Pulsa **⌃⌥S** (o Subtítulos en el menú emergente) mientras ves un
video en inglés. Abajo de la pantalla aparece la traducción al español mientras
hablan, encima de cualquier app y también a pantalla completa. Los clics la
atraviesan y se oculta en los silencios. Además, una voz en español lee cada
frase en cuanto termina.

- **Va al día:** mientras la voz habla, espera como mucho una frase, la más
  reciente. En una conversación rápida se salta alguna, que sigue en la banda y
  en el historial.
- **La voz** es la que elijas en Ajustes › Voz › Español; en «Automática», la
  mejor latinoamericana de tu Mac. Las mejoradas y premium suenan más naturales
  y se descargan gratis desde ese mismo ajuste. Se apaga en Ajustes › Subtítulos.
- **Traduce cualquier voz que suene:** un video, una llamada o una canción. Para
  que no lo haga, apágalo con ⌃⌥S.

Todo pasa en tu Mac: no hay coste ni hace falta conexión. Cada frase queda en el
Historial con su inglés original; el filtro «Subtítulos» las separa de lo demás.

Usa el mismo permiso de Grabación de pantalla que las capturas. Si faltan los
idiomas de traducción, Parla te lleva a Ajustes del Sistema › General › Idioma y
región › Idiomas de traducción. Encender los subtítulos apaga la escucha del
micrófono, y al revés.

### La libreta

- Una línea opcional de **contexto** sobre el texto (a quién va, qué quieres decir) viaja con él. Con un contexto formal, Claude marca lo demasiado informal (tema «registro»). Se guarda con la nota y se borra a los 30 días, como el texto.
- La lista de errores enseña solo los de la última revisión; los de antes quedan en Estudio › Libreta.

Para escribir mejor en español. Pulsa **⌃⌥⌘T** (o Libreta en el menú emergente):
la libreta sale bajo el icono de Parla, con el cursor listo. Escribe y pulsa
**Revisar** (⌘↩). Claude marca cada error con un color por tipo (desliz,
ortografía, puntuación, redacción) y una pista **sin la respuesta**: lo arreglas
tú y entonces ves el porqué. Si no te sale, «Ver respuesta»; si no era error, «No
es error» (y, si es una palabra, al diccionario o a lo informal aceptado).

- **Corrígelo ya** aplica todo lo pendiente de una vez; un ⌘Z lo deshace.
- **Copiar** (⌘⇧C) deja el texto listo para pegarlo donde lo necesites.
- **Nueva** (⌘N) empieza otra nota; la anterior queda en Estudio › Libreta si la
  revisaste o la copiaste.
- No se esconde al cambiar de app: puedes leer el mensaje que contestas y
  escribir al lado. Se cierra con Esc, con la ✕, con el atajo o con la casilla.
- Mientras escribes, sin red, se subrayan con puntos palabras desconocidas,
  letras coladas y palabras repetidas.
- Usa la clave de Parla y **su propio modelo** (Ajustes › Libreta › Revisar con;
  Opus 5.5 por defecto): Haiku traduce bien pero se salta faltas claras. Ahí
  mismo están el diccionario, lo informal aceptado y «Borrar las notas de la
  libreta».

## Compilar

```bash
make test      # 282 tests de Core, sin abrir Xcode
make test-app  # 312 tests del target de la app, alojados en Parla.app
make eval-capture  # manda Core/Fixtures/capturas a la API y cuenta aciertos del caso
make run       # compila y lanza
make install   # deja la app en /Applications
make release   # dist/Parla-X.Y.Z.zip
```

`make eval-capture` necesita `PARLA_API_KEY` y gasta tokens: unas 8 peticiones.
Para añadir una captura real, guárdala en `Core/Fixtures/capturas/` con el caso
esperado al principio del nombre (`correct-09-mi-correo.png`). Las de muestra se
regeneran desde HTML con `Core/Fixtures/capturas/render.sh`.

El proyecto de Xcode se genera desde `project.yml` con
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`), así
que no está versionado: `make` lo regenera solo.

### Distribución

`make release` firma la app **ad-hoc**, que es todo lo que permite una máquina sin
certificado Developer ID. Consecuencia: funciona en el Mac donde se compiló, pero
en cualquier otro Gatekeeper la bloqueará. Para abrirla ahí, la primera vez:
clic derecho → Abrir, o `xattr -dr com.apple.quarantine Parla.app`.

Para distribuirla sin advertencias hacen falta un certificado *Developer ID
Application* (Apple Developer Program) y notarizarla con `notarytool`.

## Estructura

```
Core/     paquete SPM sin UI: segmentador de frases, cliente de la API,
          parser SSE. Solo importa Foundation, se prueba en 0,2 s.
App/      target de Xcode: audio, transcripción, panel flotante, persistencia.
docs/     el diseño y el plan de implementación con los que se construyó.
```

La frontera entre ambos es el protocolo `Explainer` y el tipo `Card`. Todo lo que
tiene lógica de verdad vive en `Core` y se prueba sin abrir Xcode.

## Depuración

```bash
# Log en vivo
log stream --predicate 'subsystem == "app.schoolaid.Parla"' --info

# O lanzar desde la terminal con el log en stderr
PARLA_STDERR_LOG=1 PARLA_AUTOSTART=1 /Applications/Parla.app/Contents/MacOS/Parla
```

`PARLA_AUTOSTART=1` enciende la escucha al arrancar, útil para probar sin clicar.
Otras variables para probar sin ratón:

- `PARLA_OPEN_MENU=1` abre el menú emergente al cabo de `PARLA_CLICK_AFTER`
  segundos (4 por defecto) y escribe en el log qué ventanas quedaron y si la app
  se activó.
- `PARLA_SNAPSHOT_AFTER=3,8` guarda a los 3 s y a los 8 s una imagen de cada
  ventana visible de Parla en
  `~/Library/Containers/app.schoolaid.Parla/Data/tmp/parla-snapshots/`. Sirve
  porque las capturas de pantalla de fuera no ven una app de la barra de menús;
  las superficies de cristal salen en blanco.
- `PARLA_APPEARANCE=dark` (o `light`) fuerza la apariencia de la app, para
  revisar los dos modos sin tocar los ajustes del sistema.
- `PARLA_SUBTITLES_AUTOSTART=1` enciende los subtítulos al arrancar. Para
  probarlos sin un video, reproduce un audio desde una app con ventana (por
  ejemplo, abriendo un `.m4a` en el navegador): el audio de `say` en la terminal
  no se captura de forma fiable.
- `PARLA_CAPTURE_FILE=/ruta.png` salta la selección de región y usa ese archivo.
  La ruta tiene que estar dentro del contenedor del sandbox
  (`~/Library/Containers/app.schoolaid.Parla/Data/tmp/`). Con `PARLA_OPEN_MENU=1`
  se abre el menú emergente y basta pulsar Captura.
- `PARLA_LOOKUP_TEXT="went"` consulta ese texto como si estuviera seleccionado,
  y `PARLA_LOOKUP_CONTEXT="She went home."` le pone su oración. Gasta tokens.
- `PARLA_PROBE_AUDIO=1` lista los dispositivos de audio con su UID y comprueba
  que se puede escribir la salida del sistema (escribe la que ya está puesta).
- `PARLA_LISTEN_TEXT="…"` abre la ventana «Escuchar» con ese texto en inglés y
  empieza a leerlo. Con `PARLA_LISTEN_MUTED=1` suena sin volumen: el log
  (`escucha: …`) dice qué se sintetiza y cuándo termina.
- `PARLA_PROBE_VOICES=1` dice qué voces ve Parla (cuántas, cuántas de Siri y
  las de español) y, para cada voz inglesa o española mejorada o premium, si se
  puede crear por su identificador y cuánto audio da. Dentro de la app no
  aparecen las voces de Siri, aunque un script con `swift` sí las ve.
- Una preferencia se puede cambiar para un solo arranque, sin tocar las
  guardadas, pasándola como argumento: `Parla -model claude-sonnet-5-5
  -inputDeviceUID <uid>`.
- `PARLA_API_KEY=sk-…` usa esa clave y no toca el Llavero. Cada compilación
  firmada ad hoc es una app nueva para el Llavero, que pide contraseña y
  bloquea el hilo principal hasta que respondes; con esto se evita.

### Si no transcribe nada

El panel avisa cuando el dispositivo de entrada no entrega audio. La causa más
común es un auricular Bluetooth: macOS lo mantiene en modo A2DP (solo salida) y su
micrófono no produce ni un buffer. Elige otro micrófono en Ajustes › Audio; vale
para la siguiente vez que enciendas la escucha.

## Ajustes que querrás tocar

`UtteranceSegmenter.Config.silenceGap` (0,9 s) decide cuándo termina una frase. Si
te corta a la mitad, súbelo; si tarda en reaccionar, bájalo. Está en un solo sitio
a propósito.

`ClaudeRequestBuilder.chunkSize` (20) es cuántas frases caben en una petición de
lote. Subirlo ahorra peticiones pero arriesga que la respuesta no quepa en
`batchMaxTokens` y el modelo corte una tarjeta a la mitad.

## Licencia

[MIT](LICENSE). Parla usa [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts),
de Sindre Sorhus, también con licencia MIT: si distribuyes la app, incluye su
aviso de copyright.

Parla usa la API de Anthropic con la clave de cada usuario. No es un producto
oficial de Anthropic.
