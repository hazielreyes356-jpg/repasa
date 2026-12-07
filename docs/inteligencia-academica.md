# Inteligencia académica (Centro de Evaluación, Fase 4)

Pantallas: **Informe de rendimiento** (`/evaluacion/informe`) y **Archivo de errores** (`/evaluacion/errores`).
Código: `packages/repasa_core/lib/src/evaluation/insights.dart`.

Todo se calcula en el dispositivo con los exámenes **terminados**. Los abandonados y los que siguen en curso no
cuentan. Nada de esto escribe en FSRS, en las tarjetas ni en el modo supervivencia.

Lo único que se guarda es lo que escribe el estudiante: la nota y el tipo de error de cada pregunta fallada. Va en la
tabla `exam_error_notes`, que se sincroniza.

## Cómo se cuenta

- **Respuesta**: una pregunta presentada en un examen terminado. Con retroalimentación inmediata (Tutoría,
  Reconquista) cuenta el primer intento, igual que en la nota del examen.
- **Porcentaje de aciertos**: aciertos ÷ preguntas presentadas × 100. Las preguntas en blanco cuentan en el total,
  igual que en la nota del examen. Junto a cada porcentaje se muestran los aciertos y el total.
- **Muestra insuficiente**: si una fila tiene menos preguntas que el mínimo, se muestran solo los conteos y no el
  porcentaje. El mínimo es 10 por omisión y se cambia en el informe (de 1 a 50). Se guarda en el ajuste sincronizado
  `exam_insights`.
- **Varias etiquetas**: una pregunta con varias etiquetas cuenta **una vez en cada etiqueta**. Por eso la suma de las
  filas «por etiqueta» puede superar el total de respuestas. Una pregunta sin etiquetas cuenta en «Sin etiqueta».
- **Tema y subtema** se muestran con su ruta («Especialidad › Tema», «Tema › Subtema»). Así dos temas con el mismo
  nombre en especialidades distintas no se mezclan.
- **Misma pregunta en varios exámenes**: se identifica por su id en el banco o, si se generó desde una tarjeta, por la
  tarjeta. Es la misma regla que usa la Reconquista.

## Indicadores

| Indicador | Definición |
|---|---|
| Exámenes terminados | Exámenes con estado «terminado». |
| Contestadas / únicas | Respuestas no vacías, con repeticiones, frente a preguntas distintas contestadas al menos una vez. |
| Promedio | Media de las notas de los exámenes; cada examen pesa igual. |
| Mejor resultado | El examen con la nota más alta, con su número de preguntas. |
| Precisión reciente | Aciertos ÷ contestadas en los últimos 3 exámenes. |
| Tiempo promedio | Tiempo medio por pregunta contestada. |
| Temas por reforzar | Temas con al menos una pregunta del archivo de errores sin recuperar. |

## Clasificación por confianza (orientativa)

| Respuesta | Confianza | Clasificación |
|---|---|---|
| Correcta | Alta (Seguro, Completamente seguro) | Consolidado |
| Correcta | Baja (Al azar, Con dudas) | Frágil |
| Incorrecta | Baja | Desconocimiento reconocido |
| Incorrecta | Alta | Posible concepto erróneo (va primero en las recomendaciones) |

Las respuestas en blanco y las que no tienen confianza registrada no se clasifican.

## Archivo de errores

Entra cada pregunta respondida **mal** al menos una vez. Las dejadas en blanco no cuentan como error.

Cada entrada guarda:

- la pregunta tal como se presentó en el último error, con tu respuesta y la correcta;
- las fechas del primer y del último error;
- cuántas veces la fallaste y cuántas veces se te presentó;
- el último intento y la confianza que marcaste en el último error.

**Estados:**

- **Pendiente**: ningún acierto desde el último error.
- **En recuperación**: un acierto desde el último error.
- **Recuperado**: aciertos en **2 exámenes distintos seguidos** después del último error. Una respuesta incorrecta o
  en blanco reinicia la cuenta. Dos aciertos en el mismo examen cuentan una vez.

**Tipo de error**: lo elige el estudiante; la app nunca lo asigna. Los tipos son:

- falta de conocimiento;
- confusión de conceptos;
- interpretación;
- cálculo;
- lectura incompleta;
- distracción;
- razonamiento diagnóstico;
- error terapéutico;
- respuesta al azar.

La nota admite hasta 5000 caracteres. Si se borran la nota y el tipo, la fila queda como borrada (lápida) para que el
cambio llegue a los demás dispositivos.

El id de la nota se deriva de la pregunta (UUID versión 8 con SHA-256). Así, dos dispositivos que anotan sin conexión
la misma pregunta escriben la misma fila y gana la última escritura.

## Recomendaciones (reglas fijas)

No usan IA generativa ni presentan predicciones como certezas. Cada una dice por qué aparece, con los datos que la
sostienen, y trae un botón que abre la configuración de la sesión propuesta. El estudiante puede ajustarla antes de
empezar.

1. **Posible concepto erróneo**: preguntas cuya **última** respuesta fue incorrecta con confianza alta. Propone la
   Reconquista «falladas estando seguro».
2. **Errores por recuperar**: preguntas cuya última respuesta fue incorrecta. Solo aparece si hay más de las ya
   cubiertas por la regla 1. Propone la Reconquista «falladas».
3. **Reforzar una especialidad**: en los últimos 3 exámenes, menos del 60 % de aciertos con al menos el mínimo de
   preguntas. Aparecen como máximo 3, de la peor a la mejor. Propone una Tutoría solo con preguntas del banco de esa
   especialidad.
4. **Aciertos frágiles**: 3 o más preguntas cuya última respuesta fue correcta con confianza baja. Propone la
   Reconquista «acertadas con dudas».
5. **Primer diagnóstico**: solo si aún no hay exámenes terminados. Propone el Censo del Distrito.

Las reglas 1, 2 y 4 usan la misma selección que la Reconquista. Por eso la sesión propuesta trae exactamente esas
preguntas.

## Comparaciones

- **Contra el examen anterior**: los dos últimos exámenes terminados.
- **Misma especialidad**: exámenes de una sola especialidad, ya sea por su filtro o porque todas sus preguntas eran de
  ella.
- **Preguntas nuevas frente a repetidas**: una respuesta es «repetida» si la pregunta ya salió en un examen terminado
  anterior.

Se advierte que dos exámenes **no son del todo comparables** si:

- son de modalidades distintas;
- tienen filtros distintos;
- solo uno tuvo retroalimentación inmediata;
- solo uno tuvo límite de tiempo;
- uno tiene más del doble de preguntas que el otro;
- alguno tiene menos preguntas que el mínimo.

## Gráficas

Hay cuatro, dibujadas sin paquetes externos (`CustomPaint` y barras de progreso), así que funcionan igual en web, iOS,
Android y Windows:

- evolución de la nota;
- rendimiento por especialidad;
- confianza frente a precisión;
- errores recurrentes (preguntas falladas dos o más veces).

No hay datos de ejemplo: sin exámenes terminados el informe lo dice y solo propone el diagnóstico.
