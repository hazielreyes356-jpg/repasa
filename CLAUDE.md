# REPASA — Reglas para Claude

App de flashcards en Flutter (FSRS, Supabase offline-first, tema "Academia del Distrito").
Repo público: hazielreyes356-jpg/repasa. Responder siempre en español, con pasos simples.

## Prioridades (en orden)
1. No perder datos.
2. Proteger datos (RLS, credenciales).
3. Mantener FSRS intacto.
4. No romper lo que funciona.
5. Funciones reales y probadas.
6. Pulido.

## Reglas
- No modificar FSRS, el scheduler, los estados de tarjeta ni las revisiones.
- Toda tabla nueva lleva RLS con políticas SELECT, INSERT, UPDATE y DELETE condicionadas a `user_id = auth.uid()`. La base de datos debe impedir ligar un registro a un mazo, tarjeta, pregunta o sesión de otro usuario.
- Los buckets de Storage son privados. La `service_role` key nunca va en el cliente ni en el repo.
- El repo es público: no subir secretos. Las vulnerabilidades no corregidas se reportan en el chat, no en archivos del repo.
- Migraciones SQL: Claude no las ejecuta. Entrega el SQL, el orden y cómo verificarlo. No afirmar que una migración se ejecutó si no consta. Los cambios de esquema solo pueden añadir; las migraciones van versionadas.
- No hacer force push ni borrar ramas. Una rama por fase, con etiqueta de restauración antes de empezar.
- Antes de cada fase, presentar el plan y esperar el OK. No hacer commit, push ni publicar sin autorización.
- Una fase solo se cierra con el análisis sin avisos nuevos, las pruebas en verde y la CI revisada.
- Los exámenes no escriben en FSRS ni quitan vidas. Los modos de examen no se llaman Entrenamiento, Arena ni Vasallaje. Las recompensas son idempotentes.
- No generar contenido médico; los datos de prueba deben verse falsos.
- Ser honesto: separar lo probado, lo no probado y lo que necesita un dispositivo.
- Corazones: Entrenamiento 7, Arena 5, Vasallaje 3.
- Los diálogos de personajes (Blair id `jei`, Hunter id `h`, Alessandro id `adam`) son literales: no inventar frases.
- Conservar el sistema de controles de mando (PR #3: asignaciones por defecto, preferencias, protecciones anti-pulsación; ver `docs/CONTROLES.md`).

## Informe al cerrar cada fase (8 puntos)
1. Qué se hizo y qué quedó fuera.
2. Archivos y dependencias.
3. Migraciones SQL en orden y cómo verificarlas.
4. Pruebas ejecutadas, resultados y pendientes.
5. Estado real de la CI.
6. Cómo probarlo a mano en Windows y en iPhone/iPad.
7. Cómo revertirlo.
8. Siguiente paso.

## Orden de fases
Terminar Fase 2B (parte 1; luego parte 2: sugerencias y estadísticas anónimas) y después Fase 7.
