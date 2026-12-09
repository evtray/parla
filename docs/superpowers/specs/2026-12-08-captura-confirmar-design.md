# Parla — confirmar la captura antes de enviarla: diseño

**Fecha:** 2026-12-08
**Estado:** aprobado por Edwin en la conversación
**Rama:** `feat/captura-confirmar`

## 1. Problema

Al soltar el ratón, la región se envía a Claude en el acto. Si el recuadro salió
mal o incluye texto que no se quería, ya no hay forma de pararlo: Esc solo sirve
antes de arrastrar, la tarjeta no se puede descartar y la captura mala acaba en
el historial (y cuesta).

## 2. Objetivo

Que nada se envíe hasta que Edwin lo confirme, y que rehacer la selección sea
tan rápido como volver a arrastrar.

**No es objetivo:** descartar una tarjeta ya enviada (la opción B que se
descartó), asas para redimensionar el recuadro, ni cambiar nada después de
confirmar.

**Anti-objetivo:** que confirmar cueste más de una tecla, o que la capa
desaparezca sin que Edwin lo pida.

## 3. Enfoques considerados

- **A. La capa de selección se queda abierta tras soltar (elegido).** El
  recuadro queda dibujado; Enter o «Traducir» lo envía, arrastrar otra vez lo
  reemplaza, Esc lo cancela todo. Reutiliza la capa de hoy.
- **B. Enviar al soltar y poder descartar después.** Más rápido, pero el error
  se ve cuando ya se pagó y ya está en camino. Edwin eligió A.
- **Ventana de vista previa aparte.** Un paso más y tapa la pantalla.
- **Asas para redimensionar.** Mucho código para poco: volver a arrastrar es
  igual de rápido.

## 4. Diseño

- Soltar el ratón ya no termina la selección. El recuadro sigue dibujado y
  aparece debajo (o encima, si no cabe debajo) una barra pequeña:

  ```
  ┌──────────────────────┐
  │   texto elegido      │
  └──────────────────────┘
   [Traducir ↩]  Cancelar esc  · arrastra para rehacer
  ```

- **Enter** (Return o el Enter del teclado numérico) o el botón **Traducir**
  confirman: la capa se va y la captura sigue exactamente como hoy.
- **Arrastrar otra vez** reemplaza el recuadro. Un clic sin arrastrar (menos de
  4 puntos, el umbral de hoy) conserva el recuadro que había.
- **Esc** cancela en cualquier momento: ni tarjeta, ni coste, ni mensaje, y el
  foco vuelve a la app de antes (como hoy). El enlace «Cancelar» hace lo mismo.
- **Enter sin recuadro** no hace nada.
- La barra no forma parte de la foto: la capa es una ventana de Parla y la foto
  ya excluye las ventanas de Parla; además se espera a que la capa se vaya.

**También la lectura en vivo:** elige su recuadro con la misma capa, y Edwin pidió que confirme igual.

**No cambia:** la capa solo cubre la pantalla del ratón; el atajo de prueba
`PARLA_CAPTURE_FILE` se salta la selección; todo lo que pasa tras confirmar.

## 5. Para quien lo construya

- La lógica (arrastrar, soltar, clic, Enter, Esc) va en una máquina de estados
  pura y probada; la ventana solo traduce eventos y dibuja.
- Textos exactos de la barra: «Traducir ↩», «Cancelar esc», «arrastra para
  rehacer».
- El aspecto de la barra (material, tamaños) queda a criterio de quien la
  construya, en línea con el panel flotante.
