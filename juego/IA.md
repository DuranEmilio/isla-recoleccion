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
