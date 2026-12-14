# Vínculo con el acompañante (Personajes, fase 3)

El **vínculo** mide cuánto has estudiado con cada uno de los tres personajes
(Blair, Hunter y Alessandro). Es **solo estético**: no cambia el algoritmo de
repaso (FSRS), no da corazones, no multiplica la XP ni da ventajas de ningún
tipo. Se ve en la pestaña **Vínculo** de Personajes.

## Niveles

| Nivel | Nombre | Puntos acumulados |
|-------|--------|-------------------|
| I     | Reconocimiento | 0 |
| II    | Respeto | 100 |
| III   | Confianza | 300 |
| IV    | Lealtad | 600 |
| V     | Legado | 1000 |

Cada personaje lleva su propia cuenta. Todos empiezan en cero.

## Cómo se ganan los puntos

Solo cuenta actividad educativa real, y cada actividad cuenta **una sola vez**.
Los puntos van al acompañante que tenías activo cuando terminó la actividad.

| Actividad | Puntos | Qué cuenta |
|-----------|--------|------------|
| Sesión de estudio | 10 | Al menos 10 repasos seguidos (sin pausas de más de 30 min). Máximo 5 sesiones al día. |
| Meta diaria | 15 | Alcanzar la meta de repasos del día (nuevas + repasos). |
| Examen terminado | 20 | Un examen con al menos 5 preguntas respondidas. |
| Misión | 10 | Cumplir una misión diaria. |
| Simulacro clínico | 15 | Terminar un simulacro con al menos una respuesta. |

No cuentan: repasos deshechos, la práctica extra («cram»), los
reagendados y reinicios, ni actividad que llegó de otro dispositivo (esa ya
trae sus propios puntos por sincronización).

Todas las cifras están en un solo archivo:
`packages/repasa_core/lib/src/characters/bond_rules.dart`. Para ajustarlas
basta con cambiar ahí los valores; la pantalla y las pruebas leen de ese lugar.

## Cómo funciona por dentro

* `BondRepository.scan` revisa, cada pocos segundos después de estudiar, los
  repasos, exámenes, misiones y simulacros **de este dispositivo** y registra un
  evento por cada actividad nueva. La primera vez solo guarda el momento de
  inicio (`sync_meta.bond_since`): lo hecho antes no cuenta.
* El id del evento sale de su `source_key` (por ejemplo `exam:<id>`), así que la
  misma actividad nunca se cuenta dos veces, ni siquiera desde dos dispositivos.
* Los niveles no se guardan: se calculan sumando los puntos.
* La tabla local es `companion_bond_events` (esquema v8). Entra en la copia de
  seguridad y en la sincronización como las demás.

## Servidor (Supabase): SQL que debes ejecutar tú

Hay **una** migración nueva: `supabase/migrations/20261214000000_repasa_vinculo.sql`
(la misma que está en `vinculo_sql/1_EJECUTAR_vinculo.sql`).

1. Abre el editor SQL de Supabase y ejecuta `1_EJECUTAR_vinculo.sql`.
2. Ejecuta `2_VERIFICAR_vinculo.sql`: debe devolver una fila con todo en `true`.

Solo **agrega**: una tabla nueva con RLS (políticas SELECT, INSERT, UPDATE y
DELETE limitadas a `user_id = auth.uid()`) y nuevas versiones de `sync_push`,
`sync_pull` y `repasa_delete_my_data`. No cambia ni borra nada existente y se
puede ejecutar más de una vez.

Mientras no la ejecutes, la app funciona igual: los puntos se guardan en el
dispositivo y esperan, y la sincronización avisa de que el servidor aún no
tiene la tabla. Al ejecutarla, todo se sube solo.

## Cómo revertirlo

* **App:** volver a la etiqueta de restauración `pre-personajes-fase-3` (o
  revertir el commit de la fase).
* **Servidor:** no hace falta tocarlo para volver atrás; la tabla se queda sin
  usar. Si quisieras quitarla: `drop table public.companion_bond_events;` y
  volver a ejecutar la migración anterior de la inteligencia académica para
  restaurar las funciones `sync_push`, `sync_pull` y `repasa_delete_my_data`.
