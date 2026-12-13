# Casos oficiales del Distrito (Fase 2B, parte 1)

Catálogo de casos clínicos que publica la cuenta administradora y que cualquier
usuario con sesión puede copiar a su propio banco de preguntas.

## Cómo funciona
- **Catálogo:** tabla `official_cases` (borrador / publicado / retirado). La leen
  las cuentas con sesión (solo publicados); solo la escribe un administrador.
- **Copia al banco:** cada usuario recibe una copia en `exam_cases` y
  `exam_questions` (origen `official`). Los exámenes, el archivo de errores y la
  sincronización funcionan igual que con casos propios.
- **Casos por etapas:** el examen revela la información por etapas con
  «Continuar el caso». Las respuestas de una etapa ya cerrada no se cambian.
- **Publicar desde el banco / copiar al banco:** en Casos del Distrito →
  Administrar casos oficiales (solo administradores).
- **Imágenes:** bucket privado `repasa-official` (leen cuentas con sesión; solo
  escribe un administrador).
- Los exámenes no escriben en FSRS ni quitan vidas. Esta fase no toca FSRS.

## Seguridad
- Excepción aprobada (7 dic 2026) a «cada fila es de su dueño»: el catálogo
  oficial es de lectura general para cuentas con sesión. Todas las demás tablas
  siguen limitadas a `user_id = auth.uid()`.
- Quién es administrador lo decide la base de datos
  (`repasa_private.app_admins`, sin acceso desde la app), nunca el cliente.
- La `service_role` key no se usa en la app ni en el repo.

## Instalar y verificar (lo ejecutas tú en el editor SQL de Supabase)
1. Ejecutar `supabase/migrations/20261208000000_repasa_casos_oficiales.sql`
   (requiere las migraciones anteriores; es re-ejecutable y solo agrega).
2. Hacerte administrador (cambia el correo):
   `insert into repasa_private.app_admins (user_id) select id from auth.users where email = 'TU_CORREO' on conflict do nothing;`
3. Verificar: `psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_casos_oficiales_test.sql` (datos ficticios; revisa que no marque FALLO).
4. En la app: sesión iniciada → Casos del Distrito. Debe aparecer
   «Administrar casos oficiales» solo en tu cuenta.

## Revertir
Los cambios son aditivos. Para dejar de usarlo basta no publicar casos; no hay
que borrar nada. Etiqueta de restauración del código: `pre-fase-2b`.

# Sugerencias y estadísticas anónimas (Fase 2B, parte 2 · versión 0.20.0)

## Qué hace
- **Usuarios** (Casos del Distrito, botón de la bombilla): pedir un caso nuevo,
  enviar un caso completo escrito en su banco (sin imágenes por ahora) y ver
  «Mis sugerencias» con su estado (Enviada / En revisión / Aceptada /
  Rechazada) y la respuesta. En cada caso oficial: «Sugerir una mejora».
  Mientras está «Enviada» la pueden corregir o retirar.
- **Administrador** (Administrar casos oficiales): bandeja de sugerencias con
  filtro por estado; cambiar el estado y responder. Al aceptar un caso completo
  puede copiarlo a su banco como caso editable; nada se publica solo.
- **Estadísticas anónimas** (solo administrador): por pregunta oficial,
  personas, respuestas, % de aciertos y la opción incorrecta más elegida.
  Nunca quién respondió; con menos de 5 personas no hay números.
- Todo es en línea: sin conexión la app lo dice y no guarda nada para después.

## Seguridad (la decide la base de datos)
- Tabla `case_suggestions` con RLS en SELECT, INSERT, UPDATE y DELETE: cada
  usuario ve solo las suyas y solo las cambia o borra mientras están
  «Enviada»; el administrador ve todas.
- Un disparador impide que un usuario cambie el estado o la respuesta, que
  alguien cambie el autor, y que el administrador cambie lo que escribió el
  usuario. Límites de longitud y máximo 10 sugerencias cada 24 horas.
- `repasa_official_stats()` es `security definer`, rechaza a quien no es
  administrador y solo devuelve totales.
- El administrador sí puede ver datos de cualquier usuario desde el panel de
  Supabase (la clave de servicio no respeta RLS); la app no lo hace.

## Instalar y verificar (lo ejecutas tú en el editor SQL de Supabase)
1. Ejecutar `supabase/migrations/20261213000000_repasa_sugerencias.sql`
   (requiere la de casos oficiales; es re-ejecutable y solo agrega).
2. Verificar: `select count(*) from public.case_suggestions;` debe dar 0 sin
   error, y `select count(*) from pg_proc where proname = 'repasa_official_stats';`
   debe dar 1. (En el editor SQL no hay sesión de la app, así que llamar a las
   estadísticas ahí da «solo el administrador»: es lo esperado.) Prueba completa:
   `supabase/tests/repasa_sugerencias_test.sql` (datos ficticios).

## Revertir
Aditivo. Etiqueta de restauración del código: `pre-fase-2b-parte2`.
