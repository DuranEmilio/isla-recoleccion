# Uso de IA · Rol Juego

## 2026-11-29 · Juego · Obstáculos que recorren curvas Bézier y B-spline
- **Qué se preguntó:** El líder del equipo le pidió a un agente de IA (Claude) la pieza de curvas de la Unidad 2:
  - Evaluación propia, sin `Curve3D` ni `bezier_interpolate`, de la Bézier cúbica y de la B-spline cúbica uniforme en el plano XZ.
  - Un obstáculo `Area3D` (capa 4, máscara 2) que recorre la curva en bucle. El tipo se elige con un selector y los puntos de control son `@export`.
  - Velocidad independiente de los FPS, altura = terreno + desfase y señal `toco_jugador`.
  - Dibujo del recorrido que se pueda apagar.
  - 2 obstáculos en `juego.tscn`, uno de cada tipo.
  - Pruebas automáticas y este `DEFENSA.md`.
- **Qué respondió:** El código lo generó el agente de IA a partir de esas instrucciones:
  - `juego/curvas.gd`: Bézier con polinomios de Bernstein y B-spline con sus 4 funciones base. También versiones cerradas por tramos: la Bézier usa grupos de 3 puntos y la B-spline usa índices módulo n.
  - `juego/obstaculo.gd` y `juego/obstaculo.tscn`: esfera roja que avanza `t = fposmod(t + velocidad·delta, 1)` y queda a `altura(x, z) + desfase`. Dibuja la curva, el polígono y los puntos de control con `ImmediateMesh`.
  - `juego/juego.tscn`: `ObstaculoBezier` (6 puntos) y `ObstaculoBspline` (9 puntos).
  - `juego/pruebas/prueba_curvas.gd` y `juego/pruebas/prueba_obstaculos.tscn`.
  - `juego/DEFENSA.md`.
- **Qué se aceptó o rechazó:** Pendiente de revisión del estudiante.
- **Cómo se verificó:**
  - `godot --headless --path . --script res://juego/pruebas/prueba_curvas.gd` → 11 PASS, 0 fallos. Prueba que la Bézier da P0 en t = 0, P3 en t = 1 y (2, 3) en t = 0.5 (valor calculado a mano). También prueba que las bases de la B-spline suman 1 en u = 0, 0.25, 0.5, 0.75 y 1, que la B-spline es continua entre tramos y que las curvas cerradas terminan donde empiezan.
  - Se alteraron a propósito dos coeficientes de las fórmulas y la prueba marcó 6 FAIL. Después se restauraron.
  - `godot --headless --path . --quit-after 120` sin errores ni avisos.
  - Un script temporal cargó `main.tscn` y comprobó dos cosas: el obstáculo se mueve y, al poner al Personaje encima, se emite `toco_jugador`.
  - Se grabaron cuadros con `--write-movie` y se revisaron a ojo. En la vista desde arriba, la Bézier pasa por P0 y P3 y la B-spline no toca sus puntos. En `main.tscn`, las esferas siguen el relieve del terreno real.

## 2026-11-29 · Juego · Recolectables
- **Qué se preguntó:** El líder le pidió al agente de IA (Claude):
  - Al menos 10 `Area3D` (capa 3, máscara 2) sobre tierra, donde `altura(x, z) > 0.5`.
  - Posiciones deterministas y repartidas, algunas cerca del agua y ninguna en las zonas reservadas de `CONTRATOS.md`.
  - Que giren o floten usando delta, y que al tocarlas sumen puntos y desaparezcan.
- **Qué respondió:** El código lo generó el agente de IA:
  - `juego/recolectable.tscn` y `juego/recolectable.gd`: moneda que gira (`rotation.y += ω·delta`) y flota (`y = base + A·sen(2π·f·t)`). Al tocarla emite `recogido` y hace `queue_free()`.
  - En `juego/juego.gd`, la lista `posiciones` con 10 puntos escritos a mano y el ciclo que crea cada moneda a `altura(x, z) + 1`.
  - Las posiciones se eligieron calculando la altura de candidatos con la fórmula del Mundo. Dos se movieron para quedar a 3.5 m o más de los árboles del Mundo.
- **Qué se aceptó o rechazó:** Pendiente de revisión del estudiante.
- **Cómo se verificó:**
  - `prueba_juego.gd` revisa que hay 10 monedas, que todas tienen `altura > 0.5` y que están fuera de las zonas reservadas.
  - También revisa que una moneda tocada desaparece y suma un punto.
  - Se grabaron cuadros con `--write-movie` y se revisaron a ojo: las monedas se ven sobre el terreno.

## 2026-11-29 · Juego · HUD con primitivas y color HSV
- **Qué se preguntó:** Un HUD 2D en un `Control` con `_draw()`, usando `draw_polygon`, `draw_line` y `draw_string` (`ThemeDB.fallback_font`), sin Labels ni temas. Debía cumplir esto:
  - Mostrar puntaje (x/10) y tiempo restante.
  - Usar colores de un modelo con nombre.
  - Dibujarse todo bajo una `Transform2D` explícita.
  - Que el color del tiempo pase de verde a rojo interpolando el tono H en HSV.
- **Qué respondió:** El código lo generó el agente de IA en `juego/hud.gd`:
  - Colores con `Color.from_hsv`.
  - `color_tiempo(f)`, que calcula H = lerp(0, 1/3, f).
  - Una matriz `Transform2D(columna x, columna y, origen)` con `draw_set_transform_matrix` para el panel. La pantalla final usa otras dos matrices: la identidad y una con el origen en el centro.
  - Rectángulos dibujados como polígonos de 4 vértices y contornos con 4 líneas.
- **Qué se aceptó o rechazó:** Pendiente de revisión del estudiante.
- **Cómo se verificó:**
  - `prueba_juego.gd` comprueba que `color_tiempo` da H = 1/3 (verde) con el tiempo lleno, H = 1/6 (amarillo) a la mitad y H = 0 (rojo) en 0.
  - Se invirtió a propósito la interpolación y la prueba marcó FAIL. Después se restauró.
  - Se grabaron cuadros del juego con `--write-movie`: el panel de puntos y tiempo con la barra naranja a 20 s, y las pantallas de «PERDISTE» y «¡GANASTE!». Se revisaron a ojo.

## 2026-11-29 · Juego · Estados del juego
- **Qué se preguntó:** Una máquina de estados simple (enum + match) con estas reglas:
  - JUGANDO pasa a GANASTE al recoger 10/10.
  - JUGANDO pasa a PERDISTE si se acaba el tiempo, si llega `toco_jugador` o si el jugador cae al agua (y < −0.5).
  - Al terminar, pausar el árbol y mostrar una pantalla con «R o Enter para reiniciar».
  - Reiniciar como dice el contrato.
  - Evitar que los obstáculos sigan moviéndose en pausa.
  - Tiempo límite como `@export`.
- **Qué respondió:** El código lo generó el agente de IA en `juego/juego.gd`:
  - `enum Estado` y un `match` en `_process`: cada rama es un estado y cada `if` es una transición.
  - `terminar()` pausa el árbol y `reiniciar()` quita la pausa y recarga la escena.
  - `Juego` quedó en `PROCESS_MODE_ALWAYS` para poder leer R / Enter en pausa. Para que no se sigan moviendo, `obstaculo.tscn` y `recolectable.tscn` se fijaron en PAUSABLE en su propia raíz.
  - `tiempo_limite = 60 s`: la ruta mínima mide ≈ 170 m, y a 6 m/s son ≈ 28 s.
  - El diagrama de estados está en `DEFENSA.md`.
- **Qué se aceptó o rechazó:** Pendiente de revisión del estudiante.
- **Cómo se verificó:**
  - `godot --headless --path . --script res://juego/pruebas/prueba_juego.gd` → 22 PASS, 0 fallos. Cubre:
    - 9/10 sigue JUGANDO y 10/10 lleva a GANASTE con pausa.
    - Tiempo 0, `toco_jugador` y caer al agua llevan a PERDISTE.
    - Sin eventos sigue JUGANDO.
    - En pausa los obstáculos no se mueven.
  - Se quitó a propósito el PAUSABLE del obstáculo y se desactivó la condición del obstáculo: la prueba marcó FAIL en ambos casos. Después se restauró todo.
  - Un script temporal cargó `main.tscn`, forzó PERDISTE, simuló la acción `reiniciar` y comprobó que la escena se recarga en JUGANDO, sin pausa y con 10 monedas.
  - `godot --headless --path . --quit-after 120` sin errores ni avisos.
