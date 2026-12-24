# La libreta de Tilde pasa a Parla (diseño)

Fecha: 2026-12-17. Estado: borrador para que Edwin lo apruebe (revisado por un constructor).

Documento base: `2026-12-16-tilde-libreta-design.md` (copiado a este repo). Allí
está **cómo funciona la libreta** (§6.1–6.3, §6.4b), su privacidad (§5) y cómo
se sabe que funciona (§9). Este documento solo dice qué cambia al meterla en
Parla; lo que no menciona sigue igual que allí.

## 1. Por qué

Tilde (repo `~/Work/Free/language`) es una app de barra de menú solo para la
libreta: Edwin escribe en español, Claude marca los errores con una pista sin la
respuesta, él los arregla y luego ve el porqué. Funciona (entrega A en `main`,
pruebas 1–9 bien, 68 tests), pero Edwin no cree que valga la pena una app
aparte para esto: Parla ya es su app para aprender, con clave, modelo,
historial y Estudio. La libreta pasa a ser un modo más de Parla y Tilde se
retira.

## 2. Objetivos, no-objetivos y anti-objetivos

**Objetivos**
- La libreta, con el mismo comportamiento que en Tilde, dentro de Parla.
- Abrirla rápido: una casilla en el menú emergente y un atajo global.
- Una sola app: una clave, un modelo, un Estudio.

**No-objetivos (por ahora)**
- La entrega B de Tilde (Hoy, temas, práctica, progreso). Irá a Parla después,
  con su propio diseño.
- Corregir inglés escrito en la libreta. Sigue siendo solo español.
- Llevar los datos de Tilde (un día de notas): Parla empieza de cero.
- Sincronizar la libreta con iCloud. Esa rama (`feat/sync-icloud`) no está en
  `main`; aquí solo se deja todo listo para que pueda entrar.

**Anti-objetivos (sería un fracaso aunque funcione)**
- Que abrir la libreta en Parla sea más lento o más incómodo que en Tilde.
- Que la libreta tape o cambie lo que Parla ya hace (Voz, Captura, Subtítulos,
  Lectura en vivo, Cuadernos).
- Que el texto de la libreta acabe en logs o en algún sitio fuera de la base.

## 3. Enfoques considerados

1. **Mover el código de Tilde a Parla** (elegido). La lógica (tapar datos,
   sesión de la nota, petición a Claude, subrayado local) pasa a `ParlaCore`
   con sus tests; la ventana y la integración, a la app.
2. **Que Parla abra la app Tilde.** Seguirían siendo dos apps: va contra el
   porqué.
3. **Compartir el Core de Tilde como paquete.** Tilde se retira, así que no hay
   con quién compartirlo; Parla ya copia código en vez de compartirlo.

Abrirla, elegido por Edwin entre dos:
- **Casilla «Libreta» en el menú emergente + atajo** (elegido): un solo icono.
- Un segundo icono en la barra solo para la libreta: un clic, pero dos iconos.

## 4. Qué cambia respecto a Tilde

### 4.1 Abrirla y cerrarla

- **Menú emergente:** una casilla «Libreta» a lo ancho, debajo de la rejilla de
  2×2 de modos (Voz, Captura, Subtítulos, Lectura en vivo), con el mismo estilo
  de casilla y su atajo debajo. Pulsarla cierra el menú emergente y abre la
  libreta.
- **Atajo global:** ⌃⌥⌘T (el de Tilde), cambiable en Ajustes junto a los demás
  atajos. Abre la libreta; si ya está abierta, la cierra.
- **Dónde sale:** colgada bajo el icono de Parla, centrada y dentro de la
  pantalla (como en Tilde, `PadPlacement`). Si Parla no sabe dónde está su icono
  (p. ej. tras la muesca), sale donde estuvo la última vez. Recuerda el tamaño,
  no el sitio.
- **No se esconde al cambiar de app**: Edwin lee el mensaje que contesta y
  escribe al lado. Se cierra con Esc (salvo con un diálogo abierto o a media
  tilde), con la ✕, con el atajo o con la casilla. Cerrarla solo la esconde: la
  nota sigue ahí.
- Abrir Parla otra vez desde Spotlight con la app ya en marcha: Parla decide hoy
  qué pasa; no se cambia.

### 4.2 La ventana

- Mismo contenido que en Tilde: el texto a la izquierda, los errores a la
  derecha, la barra de abajo (Revisar ⌘↩ con indicador, Corrígelo ya, Copiar
  ⌘⇧C, Nueva ⌘N, estado, Historial).
- Con el estilo de Parla (`Theme`, `UI/Style`): colores, botones, superficies.
- **Colores de las marcas** (elegido por Edwin): cuatro colores nuevos, uno por
  categoría (desliz, ortografía, puntuación, redacción), que se **añaden al tema
  compartido** `~/Work/Free/tema/tema.json` y se copian a `ThemeTokens` de Parla
  como cualquier otro. Solo se añaden: las otras apps del tema no cambian. Cada
  color tiene versión clara y oscura, se lee como subrayado y como fondo suave
  de la marca elegida, y las cuatro se distinguen entre sí. Siguen el reparto de
  Tilde (naranja, rojo, azul, morado), ajustado al tema.
- La ventana de texto conserva lo que Tilde aprendió: TextKit 1, toda la ayuda de
  texto de macOS apagada (ortografía, autocorrección, predicción, Writing Tools…)
  y los atajos de edición (⌘C/⌘V/⌘X/⌘A/⌘Z) que llegan aunque la app no enseñe
  menú Edición. Si Parla ya resuelve esto último, se usa lo suyo.

### 4.3 Clave, modelo y gasto

- **Clave:** la de Parla (Llavero, servicio de Parla). Sin clave, «Revisar» lo
  dice y lleva a Ajustes, como los demás modos.
- **Modelo:** uno propio de la libreta (`Preferences.libretaModel`, por defecto
  Opus 5.5), elegido en Ajustes › Libreta. *Cambiado el 2026-12-17 con Edwin:* al
  principio era el modelo principal de Parla, pero Edwin traduce con Haiku 5.5 y
  Haiku devolvió «sin errores» en una frase con «amgos» y «mi amigos». La petición sigue como en Tilde: sin *streaming*, salida JSON con
  esquema, `effort` bajo, *system prompt* con caché.
- **Sin tope de gasto mensual** (Tilde tenía 10 USD): Parla no tiene tope en
  ningún modo y una revisión solo sale al pulsar «Revisar». Se quita también el
  registro de gasto.

### 4.4 Estudio

- **Sección nueva «Libreta»** en la barra lateral: las notas por día, cada una
  con sus errores y su estado (lo que en Tilde era «Historial»). El botón
  «Historial» de la libreta abre esta sección.
- **Ajustes:** un apartado «Libreta» con el diccionario personal (añadir y
  quitar palabras) y la lista de informal aceptado. El atajo va con los demás.
- **Borrar:** un «Borrar las notas de la libreta» en ese apartado, que borra
  notas, errores y diccionario. No toca nada más de Parla.
- **Retención:** como en Tilde, el texto completo de cada nota se borra a los 30
  días; quedan la frase con error, la corrección, el tema y los contadores.

### 4.5 Datos

- Modelos nuevos de SwiftData en el contenedor único de Parla (`Persistence`):
  nota, error y palabra del diccionario, con lo mismo que guardaba Tilde.
- **Listos para CloudKit**, con las reglas de `feat/sync-icloud`: todo atributo
  con valor por defecto, relaciones a muchos opcionales y con inversa, nada de
  `@Attribute(.unique)`, y el orden en un campo `position` si importa.
- Añadirlos no debe romper la base que ya existe: una prueba abre una base de
  Parla sin ellos y comprueba que las tarjetas siguen ahí.

### 4.6 Bienvenida y README

- La bienvenida de Parla menciona la libreta y su atajo junto a los demás.
- El README explica la libreta: qué es, qué se manda a Claude (solo al pulsar
  «Revisar», con los datos sensibles tapados) y que no sale nada más.

### 4.7 Tilde

- Cuando la libreta funcione en Parla y Edwin dé el visto bueno: se quita Tilde
  de `/Applications` y de los ítems de inicio si estuviera. El repo `~/Work/Free/language` se queda como
  historia, sin borrar nada.
- La clave de Tilde en el Llavero (servicio `com.evtray.Tilde`) se puede borrar
  a mano; Parla no la toca.

## 5. Restricciones

- macOS 26.4, Swift 6 con concurrencia estricta, XcodeGen, sandbox (sin
  permisos nuevos: la libreta solo necesita red, que Parla ya tiene).
- `make test` (Core) y `make test-app` (app) en verde; los 68 tests de Tilde
  pasan a `ParlaCore` con lo que haga falta para encajar (nombres, módulo).
- El texto de la libreta nunca va a logs; solo a la base.
- Se trabaja en la rama `feat/libreta`, desde `main`, en su propio worktree. No
  se tocan `feat/sync-icloud` ni las otras ramas.
- La única excepción fuera de Parla: añadir los cuatro colores de las marcas a
  `~/Work/Free/tema` (§4.2), en un commit propio allí.
- Nada se sube: sin remoto que tocar, commits locales.

## 6. Decisiones mías (tras la revisión del diseño)

- El corrector del sistema (`SystemLexicon`, que usa AppKit) se queda en la app,
  no en `ParlaCore`: así el Core sigue compilando para el iPhone. El Core solo
  ve el protocolo `Lexicon`, como en Tilde.
- La línea «Revisiones de hoy» del menú de Tilde no pasa a Parla.
- La casilla «Libreta» se ve encendida mientras la libreta está abierta, como
  las demás casillas con su modo activo.
- Con el tope se van su prueba y el registro de gasto.

## 7. Lo que queda al constructor

- Nombres de tipos y archivos en Parla, y si algo de Tilde ya existe en Parla
  (validador de clave, cliente HTTP, constructor de peticiones) se reutiliza lo
  de Parla en vez de duplicarlo.
- Cómo sabe Parla dónde está su icono con `MenuBarExtra` (el marco de la ventana
  del menú emergente al pulsar la casilla, la ventana del ítem de estado, u otra
  forma), dentro de lo que pide §4.1.
- El diseño visual exacto de la casilla, la ventana y la sección de Estudio,
  dentro del estilo de Parla.
- El orden de las tareas del plan.

## 8. Cambios tras las pruebas con Edwin (2026-12-17)

- **Contexto:** una línea opcional sobre el texto («a un cliente, formal; quiero
  decir que…»). Va tapada como el texto, en `<contexto>` aparte de `<texto>`, y
  se guarda con la nota (se borra a los 30 días). Con un contexto formal Claude
  marca lo demasiado informal con el tema nuevo `registro`, que la lista de
  informal aceptado no tapa. Elegido por Edwin entre: una línea (elegida), dos
  campos (a quién / qué quiero decir) o fichas de tono más una línea.
- **La lista enseña solo la última revisión:** lo de antes sigue en la nota y en
  Estudio, pero no se lista ni se marca, para no confundir.
