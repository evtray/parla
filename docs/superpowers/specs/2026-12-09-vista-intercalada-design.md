# Parla — vista intercalada de las capturas: diseño

**Fecha:** 2026-12-09
**Estado:** borrador para revisión
**Rama:** `feat/vista-intercalada`

## 1. Para qué

En una captura larga, Edwin lee el original en inglés y, para ver cómo se
traduce una oración, tiene que bajar hasta el bloque de la traducción y buscar
la parte que le toca. Quiere un segundo modo de vista en el que cada oración
lleve su traducción justo debajo, en vez de esperar a que termine el párrafo.

El modo de hoy (Bloques: original arriba, resultado abajo) se queda; el
intercalado es una alternativa que se elige en la tarjeta.

## 2. Objetivos

- Modo **Intercalado**: cada oración del original con su traducción debajo,
  también dentro de los ítems de una lista y en los títulos.
- Un selector **Bloques | Intercalado** en la tarjeta abierta. La elección vale
  para todas las capturas del panel y se recuerda entre sesiones.
- Funciona también con las capturas que ya están en el panel o que vuelven a
  pedirse con «¿No era eso?», sin volver a llamar a la API.

**No es objetivo:** el historial (sus filas muestran texto plano, sin bloques),
las tarjetas de voz, la ventana Escuchar, ni seleccionar texto para ver qué
significa (es el siguiente paso, aparte).

**Sería un fracaso aunque funcione:** que debajo de una oración salga la
traducción de otra. Si Parla no está segura de qué va con qué, enseña el
párrafo entero debajo del párrafo entero; nunca empareja a ciegas.

## 3. Enfoques considerados

- **A. Parla parte las oraciones en el Mac (elegido).** Se parten el original
  y el resultado en oraciones dentro de cada bloque y se emparejan en orden. No
  cambia el esquema JSON ni lo guardado, no cuesta tokens ni espera, y sirve
  para las capturas anteriores. Si en un bloque no coincide el número de
  oraciones, ese bloque va entero bajo entero.
- **B. Claude devuelve los pares.** Siempre alineados, pero cada respuesta lleva
  el texto dos veces (≈ el doble de salida y más espera) y solo sirve para
  capturas nuevas: las viejas necesitarían A de todos modos. Descartado por
  ahora; se puede añadir si A cae a menudo al párrafo entero.
- **C. Pedir la alineación al cambiar de modo.** Una llamada más cada vez y
  una espera al pulsar el selector. Descartado.

Edwin eligió A.

## 4. Diseño

### 4.1 Emparejar (`ParlaCore`, nuevo)

Una función pura que recibe `source` y `result` (el Markdown de la tarjeta) y
devuelve los bloques emparejados:

1. Parte los dos textos con `CardMarkdown.parse`.
2. Si los dos dan la misma secuencia de bloques (mismo número, mismo tipo,
   misma profundidad en los ítems, misma forma en las tablas), los empareja
   uno a uno. Si no, no hay intercalado posible para esa tarjeta: la vista
   enseña Bloques y un aviso discreto de que esta captura no se pudo
   intercalar.
3. Dentro de cada párrafo, título o ítem emparejado, parte los dos textos en
   oraciones con `NLTokenizer(unit: .sentence)`, el mismo que usa
   `ListeningScript`. Con el mismo número de oraciones, empareja oración con
   oración; si no, ese bloque es un único par (el texto entero bajo el texto
   entero).
4. En una tabla emparejada, cada celda lleva su traducción debajo.

Sin dependencias nuevas: `NaturalLanguage` ya se usa en ParlaCore.

### 4.2 Prompt (`CaptureSystemPrompt`)

Una regla nueva en ESTRUCTURA para `understand` y `translate`: dentro de cada
párrafo o ítem, `target` tiene las mismas oraciones que `source`, en el mismo
orden; no junta dos en una ni parte una en dos.

`correct` queda fuera: corregir a veces exige partir una oración (el ejemplo
del prompt convierte una coma en un punto). Ahí el intercalado cae al párrafo
entero cuando no coinciden, y es lo correcto.

### 4.3 Tarjeta (`CaptureCardView`)

- El selector va en la tarjeta abierta. La elección se guarda en
  `Preferences` y cambia todas las tarjetas de captura del panel a la vez.
- En Intercalado, en lugar de los bloques «Original» y el resultado: cada par
  con el original arriba (en serif si es inglés, como en Bloques) y la
  traducción debajo, en un color distinto y algo menos peso. Entre par y par,
  un poco de aire; los ítems conservan su viñeta y su sangría.
- El porqué, el vocabulario y «¿No era eso?» no cambian.
- La selección de texto sigue habilitada.

### 4.4 Pruebas

Tests del emparejado: mismas oraciones; un bloque con distinto número de
oraciones (solo ese cae al párrafo entero); estructuras distintas (no hay
intercalado); listas anidadas y numeradas; títulos; tabla; negritas dentro de
una oración; signos del español (`¿?`, `¡!`, `«»`); horas y números con punto
(`04:15`, `3.5`) que no parten la oración.

`make eval-capture` cuenta, para `understand` y `translate`, cuántos bloques
casan oración a oración: así se ve si la regla del prompt basta o hace falta B.

## 5. Decisiones que tomé yo (revisables)

- Si las estructuras no casan, la tarjeta se queda en Bloques con un aviso, en
  vez de intentar emparejar a medias.
- El selector afecta a todas las capturas del panel, no a una sola.
- `correct` no lleva la regla de «mismas oraciones».

## 6. Queda para quien lo construya

- Dónde exactamente va el selector para que quepa en el ancho mínimo del panel
  (320 pt): en la cabecera si cabe, o como icono.
- Qué hacer si una oración cortaría una negrita (`**…**`) en dos: por ejemplo,
  tratar ese bloque como un único par.
- El color de la traducción, siguiendo `Theme`.
