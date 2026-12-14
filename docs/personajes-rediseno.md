# Rediseño de Personajes (fases 1 a 5)

Pantalla de **Personajes** con tres personajes (Blair `jei`, Hunter `h` y
Alessandro `adam`) y cuatro secciones. Inspeccionar un personaje no lo elige:
el acompañante solo cambia con «Elegir acompañante».

| Fase | Contenido |
|------|-----------|
| 1 | Pestaña Academia (tres tarjetas iguales y expediente) y pestaña Diálogos |
| 2 | Teléfono con carrusel, Personalizar con vista previa y confirmación, foco con teclado y mando |
| 3 | Pestaña Vínculo (niveles I a V) con su tabla en Supabase — ver `vinculo.md` |
| 4 | Pestaña Beneficios (insignias y marcos del retrato) y animaciones — ver `beneficios.md` |
| 5 | Revisión de todo el código contra las APIs reales, capturas y documentación |

## Reglas que no cambian

* Nada de esto toca el repaso (FSRS), los corazones, la XP ni la dificultad.
  Los tres personajes son igual de válidos para estudiar.
* Los diálogos de los personajes son literales (no se inventan frases).
* Solo se muestran recompensas que existen de verdad.
* El único SQL del rediseño es `supabase/migrations/20261214000000_repasa_vinculo.sql`
  (fase 3). Lo ejecuta el usuario; la app funciona igual si aún no se ejecutó.

## Cómo se prueba

* `packages/repasa_core/test/bond_test.dart`: reglas, detección de actividad,
  sincronización y migración del esquema local (v8).
* `supabase/tests/repasa_vinculo_test.sql`: RLS, una actividad = un evento,
  aislamiento entre usuarios, borrado de datos (se ejecuta en PostgreSQL real con
  `tools/test_supabase_local.py`).
* `app/test/personajes_test.dart`, `personajes_fase2_test.dart`,
  `vinculo_test.dart`, `beneficios_test.dart`: pantalla, carrusel, editor,
  teclado, pestañas, tamaños de 320 a 1920 px y sin desbordes.
* `app/test/personajes_capturas_test.dart`: capturas PNG (solo si existe la
  variable `REPASA_CAPTURAS`; la define el `.bat`).

## Pendiente (no incluido a propósito)

* Probar con un mando físico y en Safari de iPhone/iPad (solo se probó con
  teclado y foco simulado).
* Aviso de «subiste de nivel» fuera de Personajes (requiere guardar el último
  nivel visto).
* Ilustraciones alternativas, títulos honoríficos y frases especiales: no hay
  contenido real que desbloquear todavía.
* Textos más largos de la ficha de Blair y Alessandro, si el usuario los entrega.
