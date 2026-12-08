# Formato del texto (Fase 1C)

Repasa guarda el texto de tarjetas, preguntas y explicaciones en un formato
propio, parecido a Markdown, y lo dibuja con widgets nativos. **Nunca se
interpreta HTML ni se ejecuta código.** La barra del editor escribe las marcas
por ti; también puedes escribirlas a mano.

## Lo que ya existía

`**negrita**`, `*cursiva*`, `__subrayado__`, `==resaltado==`, `x^2^`,
`H~2~O`, `$fórmula$`, `$$fórmula en bloque$$`, listas (`- `, `1. `), tablas
(`| a | b |`), imágenes (`![texto::pie](media:ID)`) y omisiones
(`{{c1::respuesta::pista}}`).

## Colores

`{rojo: texto}`. Paleta fija de 9 colores:

| Se escribe | Color |
|---|---|
| `negro` | negro |
| `blanco` | blanco |
| `rojo` | rojo |
| `carmesi` (o `carmesí`) | rojo carmesí, más profundo |
| `naranja` | naranja |
| `verde` | verde militar |
| `azul` | azul índigo |
| `morado` | morado |
| `gris` | gris |

- Mayúsculas, acentos y espacios dan igual: `{ Carmesí :texto}` funciona.
- Se pueden combinar con otros estilos y anidar: `{rojo: **muy** importante}`,
  `{azul: a {rojo: b} c}`, `{{c1::{rojo: respuesta}}}`.
- Un color no cruza líneas. Si seleccionas varias líneas y eliges un color,
  el editor colorea cada línea por separado (sin tocar viñetas ni títulos).
- Cada color tiene un tono para fondos claros y otro para fondos oscuros; la
  app usa el que mejor se lee sobre el tema actual. El negro y el blanco no
  cambian de tono: si no se leen sobre el fondo (negro en tema oscuro, blanco
  en tema claro), la app les pone un fondo de contraste.
- Un nombre que no está en la paleta (`{amarillo: x}`) se queda como texto.

## Títulos

`# Título` y `## Subtítulo`, al inicio de la línea y con un espacio después.
`#etiqueta` (sin espacio) y `### tres` siguen siendo texto.

## Recuadros

Las líneas seguidas que empiezan con `>` forman un recuadro. Dentro puede ir
cualquier otro formato (listas, colores, imágenes).

| Primera línea | Recuadro |
|---|---|
| `> texto` | simple |
| `> [!perla] texto` | Perla clínica (dorado, con ícono) |
| `> [!ojo] texto` | Ojo / error común (rojo, con ícono) |
| `> [!mnemo] texto` | Mnemotecnia (morado, con ícono) |

**Caso especial:** una línea como `> 38 °C` o `>38` (un número después de `>`)
sigue siendo texto, porque en medicina `>` suele significar «mayor que». Para
un recuadro simple que empiece con un número escribe `> [!nota] 38 °C` (el
botón del editor lo hace solo).

## Línea separadora

`---` (tres guiones o más) sola en su línea.

## Alineación

```
::: centro
Texto centrado.
Puede tener varios párrafos.
:::
```

Opciones: `izquierda`, `centro` (o `centrado`), `derecha` y `justificado`.

- Alinea párrafos, títulos, imágenes, listas, tablas y el texto de los
  recuadros. Con `izquierda` o `justificado` una lista ocupa todo el ancho y
  sus números o viñetas quedan en columna a la izquierda; con `justificado`
  además su texto se justifica.
- En las caras de las tarjetas el texto sale **centrado** por defecto; ahí
  `::: izquierda` sirve para poner un bloque a la izquierda. En preguntas y
  explicaciones el texto sale a la izquierda por defecto.
- Si falta el `:::` de cierre, la alineación llega hasta el final del campo.
- El botón del editor envuelve las líneas seleccionadas; si ya estaban en un
  bloque alineado, solo cambia la alineación (o la quita).

## Escribir las marcas como texto

Pon `\` delante: `\# no es título`, `\> no es recuadro`, `\---`,
`\::: centro`, `\{rojo: no es color\}`.

## Compatibilidad

- No cambia la base de datos ni la sincronización: el texto se guarda tal
  cual.
- Las versiones anteriores de la app (anteriores a la 0.18.0) muestran las
  marcas nuevas como texto (por ejemplo, «{rojo: texto}»), sin perder nada.
- En el texto que ya tenías, una línea que empezaba con `# `, `> ` (sin
  número), `---` o `::: ` seguida de una alineación ahora se ve como título,
  recuadro, línea o bloque alineado. El texto guardado no cambia.
- Al importar HTML (CSV de Anki), los títulos, citas, líneas horizontales,
  colores y la alineación centrada, a la derecha o justificada se convierten
  a este formato. Los colores van al tono más parecido de la paleta; el negro,
  el blanco y los grises casi negros o casi blancos se toman como color
  normal, y la alineación a la izquierda se ignora. El texto importado que
  parezca una marca (`# `, `> `, `---`, `:::`, llaves) se escapa para que siga
  siendo texto.
