# Formato de importación de preguntas (Centro de Evaluación)

Repasa importa preguntas de opción múltiple desde un archivo JSON en UTF-8.
Antes de guardar nada muestra una **vista previa** con las preguntas válidas,
las inválidas (con el motivo), las duplicadas y los avisos. Solo se guarda
al confirmar.

Se abre desde **Exámenes → Centro de Evaluación → Importar JSON** (o desde el
Archivo del Distrito).

## Versión 1 (recomendada)

```json
{
  "schema_version": 1,
  "cases": [
    {
      "id": "caso-1",
      "title": "Caso de prueba 1",
      "description": "Texto de prueba",
      "history": "",
      "physical_exam": "",
      "vital_signs": "",
      "labs": "",
      "images": "",
      "specialty": "Especialidad de prueba",
      "topic": "Tema de prueba"
    }
  ],
  "questions": [
    {
      "id": "p1",
      "case_id": "caso-1",
      "stem": "Pregunta de prueba 1",
      "options": { "A": "Opción uno", "B": "Opción dos", "C": "Opción tres", "D": "Opción cuatro" },
      "answer": "B",
      "explanation": "Explicación de prueba",
      "justification": "",
      "distractor_explanations": { "A": "Por qué la A no", "C": "Por qué la C no" },
      "clinical_pearl": "",
      "references": [
        { "text": "Referencia de prueba (formato Vancouver)", "doi": "", "pmid": "", "url": "", "year": 2024 }
      ],
      "specialty": "Especialidad de prueba",
      "subject": "",
      "topic": "Tema de prueba",
      "subtopic": "",
      "difficulty": "dificil",
      "cognitive_level": "aplicacion",
      "tags": ["etiqueta-de-prueba"],
      "deck": "Mazo de prueba",
      "review_status": "pending"
    }
  ]
}
```

Los datos de este ejemplo son ficticios. Usa tus propias preguntas y tus
propias fuentes: Repasa no inventa ni verifica el contenido.

### Campos de cada pregunta

| Campo | Obligatorio | Valores |
|---|---|---|
| `stem` | sí | Enunciado (texto no vacío). Admite el formato de Repasa: `**negrita**`, `*cursiva*`, colores, títulos, recuadros, listas, tablas, fórmulas y alineación (ver [formato-texto.md](formato-texto.md)). |
| `options` | sí | 4 o 5 opciones no vacías y sin repetir. Puede ser un objeto `{"A": "…", "B": "…"}`, una lista de textos (se nombran A, B, C…) o una lista de `{"key": "A", "text": "…"}`. |
| `answer` | sí | Clave de la opción correcta (`A`–`E`, sin importar mayúsculas). |
| `id` | no | Identificador en el archivo; solo sirve para señalar errores en la vista previa. |
| `case_id` | no | `id` de un caso de la lista `cases` del mismo archivo. |
| `explanation`, `justification`, `clinical_pearl` | no | Texto. |
| `distractor_explanations` | no | Objeto clave → por qué esa opción es incorrecta. Las claves que no existen se ignoran con un aviso. |
| `references` | no | Lista de objetos con `text` (Vancouver), `doi`, `pmid`, `url` y `year` (número), o lista de textos. |
| `specialty`, `subject`, `topic`, `subtopic` | no | Texto (máximo 200 caracteres cada uno). |
| `difficulty` | no | `muy_facil`, `facil`, `media`, `dificil`, `muy_dificil` o un número del 1 al 5. |
| `cognitive_level` | no | `recuerdo`, `comprension`, `aplicacion`, `analisis`, `evaluacion`, un número del 1 al 5 o un romano de I a V. |
| `tags` | no | Lista de etiquetas o texto separado por espacios o comas. |
| `deck` | no | Nombre o ruta del mazo (`Padre::Hijo`). Si no existe, la vista previa pregunta si crearlo, usar otro mazo o importar sin mazo. |
| `review_status` | no | `pending` (por defecto) o `reviewed`. |

### Campos de cada caso

`id` y `title` son obligatorios. `description`, `history`, `physical_exam`,
`vital_signs`, `labs`, `images`, `specialty` y `topic` son opcionales. Solo
se crean los casos que usa alguna pregunta importada.

### Imágenes

Las imágenes no viajan dentro del JSON. Si una opción trae `"image"`, se
muestra un aviso: añádelas después en el editor de la pregunta.

## Lista simple antigua

También se acepta una lista sin `schema_version`:

```json
[
  {
    "question": "Pregunta de prueba 1",
    "options": ["Opción uno", "Opción dos", "Opción tres", "Opción cuatro"],
    "answer": "Opción tres",
    "source": "Fuente de prueba"
  }
]
```

`question` (o `stem`), `options` y `answer` (clave o texto de la opción
correcta) son obligatorios. `source` se guarda como una referencia.

## Validación

Una pregunta es **inválida** (no se importa) si:

- el enunciado está vacío;
- no tiene 4 o 5 opciones, alguna está vacía o dos opciones son iguales
  (sin distinguir mayúsculas ni acentos);
- falta la respuesta o no coincide con ninguna opción;
- `difficulty` o `cognitive_level` tienen un valor que no se reconoce;
- `case_id` no está en `cases`;
- supera los límites de tamaño (enunciado 20 000 caracteres, cada opción
  5 000, explicación 20 000).

Una pregunta es **duplicada** si su enunciado y sus opciones (sin importar el
orden de las opciones, las mayúsculas, los acentos ni los espacios) son los
de una pregunta que ya está en el banco o de otra pregunta del mismo archivo.
Por defecto no se importan; la vista previa permite importarlas igualmente.

El archivo completo se rechaza si no es JSON válido, si `schema_version` no
es `1`, si falta la lista `questions` o si trae más de 5 000 preguntas.
