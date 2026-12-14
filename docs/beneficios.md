# Beneficios del vínculo (Personajes, fase 4)

La pestaña **Beneficios** de Personajes muestra las recompensas **cosméticas**
que se desbloquean al subir el vínculo con cada personaje (ver `vinculo.md`).
Solo existen las recompensas que están implementadas de verdad: no hay
desbloqueables de relleno.

**No cambian nada de estudio:** ni el repaso (FSRS), ni los intervalos, ni los
corazones, ni la dificultad de supervivencia, ni la XP. Los tres personajes son
igual de válidos para estudiar. (La maqueta de ejemplo mostraba
"+10 % de concentración, +5 % de XP y +1 corazón": eso **no** se implementó, a
propósito.)

## Qué hay

| Recompensa | Nivel | Dónde se ve |
|------------|-------|-------------|
| Insignia de Reconocimiento (medallón I) | I (de partida) | Pestañas Vínculo y Beneficios |
| Insignia de Respeto (II) | II · 100 pts | Pestañas Vínculo y Beneficios, y en la tarjeta del personaje |
| Insignia de Confianza (III) | III · 300 pts | Ídem |
| Insignia de Lealtad (IV) | IV · 600 pts | Ídem |
| Insignia de Legado (V, con resplandor) | V · 1000 pts | Ídem |
| Marco de Confianza | III · 300 pts | Esquinas doradas en el retrato de la tarjeta |
| Marco de Lealtad | IV · 600 pts | Suma una línea interior dorada |
| Marco de Legado | V · 1000 pts | Suma un resplandor dorado |

Todo se dibuja por código (medallones y marcos): no se agregó ninguna imagen
nueva ni texto de personajes. Cada personaje usa su propio nivel, así que la
tarjeta de Blair puede tener marco y la de Hunter no.

## Animaciones

Todas duran entre 150 y 350 ms y respetan "reducir movimiento":

* La barra de avance del vínculo se llena al cambiar.
* Al subir de nivel con la pantalla abierta, la insignia nueva aparece con un
  acercamiento breve.
* Las recompensas desbloqueadas aparecen con un fundido breve al abrir la pestaña.
* Cambiar de pestaña hace un fundido suave (ya existía).

## Lo que queda fuera (a propósito)

* **Nuevos diálogos y frases especiales:** no se inventan; los diálogos de los
  personajes son los textos aprobados.
* **Ilustraciones alternativas, retratos y títulos honoríficos:** no hay
  contenido real que desbloquear todavía; se agregarán cuando existan.
* **Aviso de "subiste de nivel" fuera de Personajes:** habría que guardar cuál
  fue el último nivel visto; no se hizo en esta fase.

## Cómo revertirlo

Volver a la etiqueta `pre-personajes-fase-4` (o revertir el commit de la fase).
No hay cambios de base de datos ni de SQL en esta fase.
