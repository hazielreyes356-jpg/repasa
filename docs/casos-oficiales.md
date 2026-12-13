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
