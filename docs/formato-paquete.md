# Paquete de contenido de Repasa (.zip)

Sirve para **compartir** tarjetas, preguntas e imágenes. No es una copia de
seguridad: **nunca** lleva tu progreso (FSRS, historial, XP, exámenes hechos)
ni datos de tu cuenta. Las tarjetas importadas empiezan como nuevas.

- Exportar un mazo (con sus submazos): menú del mazo → **Compartir como
  paquete (.zip)**. Incluye las preguntas del Archivo del Distrito ligadas a
  esos mazos.
- Exportar todo: **Ajustes → Exportar todo el contenido como paquete**
  (también las preguntas sin mazo).
- Importar: **Ajustes → Importar paquete** o **Importar CSV → Importar
  paquete**. Antes de guardar nada muestra una vista previa.

La copia completa **con progreso** es otra cosa: Ajustes → Crear copia de
seguridad completa / Restaurar copia de seguridad.

## Contenido (versión 1)

```
manifest.json     formato, versión, título, fecha, conteos, la lista de
                  archivos con su tamaño y SHA-256, y las imágenes
                  (id original → archivo)
flashcards.json   mazos (rutas «Padre::Hijo») y notas
questions.json    preguntas y casos en el formato de importación v1
                  (ver formato-importacion.md)
media/<sha256>.<ext>   imágenes (png, jpg, gif, webp, bmp)
```

Cada nota de `flashcards.json` tiene solo `type` (`basica`, `reversible` o
`cloze`), `deck`, `fields` y `tags`.

## Al importar

- Las rutas se validan: nada con `..`, rutas absolutas, `\`, unidades de
  disco ni enlaces. Si aparece una, el paquete se rechaza completo.
- Límites: 200 MB el .zip, 500 MB descomprimido, 5,000 archivos, 8 MB por
  imagen y 50 MB por JSON.
- Cada archivo debe estar declarado en `manifest.json` y coincidir con su
  tamaño y su SHA-256. Cada imagen se revisa por su contenido real, no por la
  extensión, y pasa la misma validación que una imagen pegada en el editor.
- Nunca se ejecuta nada.
- Si ya tienes un mazo con la misma ruta (sin distinguir mayúsculas), las
  tarjetas nuevas entran ahí. Las tarjetas repetidas (mismo tipo y mismo
  campo principal) y las preguntas repetidas se saltan. Las imágenes
  idénticas a una que ya tienes se reutilizan.
- Archivos ajenos al paquete que agregan algunos sistemas al comprimir (por
  ejemplo `__MACOSX/`) se ignoran con un aviso.
