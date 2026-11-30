# Contratos entre roles

Cómo se conectan las piezas de Mundo, Personaje y Juego sin pisarse.

## Reglas
- **Cada rol edita solo su carpeta** (`mundo/`, `personaje/`, `juego/`).
- `project.godot`, `main.tscn`, `main.gd` y este archivo los edita **solo el líder**. Si necesitas algo de otro rol o un cambio aquí, pídelo en tu reporte; no lo edites.
- Renderer **Compatibility** (obligatorio para exportar a web). Todo shader, luz y sombra debe funcionar ahí.
- 1 unidad = 1 metro. Y apunta hacia arriba.
- GDScript con tipos y comentarios en español. **Simple y explicable**: cada línea se defiende en vivo.

## Escena principal (`main.tscn`)
```
Main (Node3D, main.gd)
├── Mundo      ← res://mundo/mundo.tscn
├── Personaje  ← res://personaje/personaje.tscn
└── Juego      ← res://juego/juego.tscn
```
`main.gd` coloca al Personaje en (0, altura(0, 0), 0) al arrancar.

## Mundo
- Raíz `Node3D` en el grupo `mundo`.
- `func altura(x: float, z: float) -> float`: altura Y del terreno en (x, z). Debe funcionar antes de `_ready` (es una fórmula, no una consulta a la malla).
- La isla cabe en un cuadrado de 80×80 centrado en el origen. Nivel del agua: y = 0. Donde `altura > 0` hay tierra.
- En (0, 0) hay tierra firme: ahí empieza el Personaje.
- Colisión del terreno en la capa 1 (`mundo`).
- La escena incluye las luces y el entorno (cielo, ambiente).

## Personaje
- Raíz `CharacterBody3D` en el grupo `jugador`. Capa 2 (`jugador`), máscara 1 (`mundo`).
- Origen en los pies.
- Incluye su propia `Camera3D` en perspectiva que lo sigue.
- Usa las acciones `mover_adelante`, `mover_atras`, `mover_izquierda`, `mover_derecha` y `saltar`.
- No necesita saber del estado del juego: cuando termina, Juego pausa el árbol y el Personaje se detiene solo.

## Juego
- Raíz `Node`. Estados: jugando, ganaste, perdiste.
- Recolectables: `Area3D` en la capa 3 con máscara 2; detectan `body_entered` de cuerpos en el grupo `jugador`.
- Obstáculos: capa 4 con máscara 2; detectan al jugador igual. Recorren una curva Bézier o B-spline evaluada con código propio.
- Coloca los objetos sobre el terreno con `get_tree().get_first_node_in_group("mundo").altura(x, z)`.
- Lee la posición del jugador con `get_tree().get_first_node_in_group("jugador").global_position` (p. ej. para detectar la caída al agua: y < −0.5).
- Zonas reservadas: recorridos de los obstáculos en x∈[−19, −5], z∈[−16, −4] y x∈[5, 20], z∈[−20, −4], y un radio de 4 m alrededor del inicio (0, 0). Ni los árboles de Mundo ni los recolectables van ahí.
- Al terminar: `get_tree().paused = true`. El HUD y las pantallas usan `process_mode = PROCESS_MODE_ALWAYS`.
- Reiniciar con la acción `reiniciar`: `get_tree().paused = false` y `get_tree().reload_current_scene()`.

## Teclas (acciones en `project.godot`)
| Acción | Teclas |
|---|---|
| `mover_adelante` | W, ↑ |
| `mover_atras` | S, ↓ |
| `mover_izquierda` | A, ← |
| `mover_derecha` | D, → |
| `saltar` | Espacio |
| `reiniciar` | R, Enter |

## Capas de colisión
| Capa | Nombre |
|---|---|
| 1 | `mundo` |
| 2 | `jugador` |
| 3 | `recolectables` |
| 4 | `obstaculos` |

## Qué entrega cada pieza
1. El código, dentro de la carpeta del rol. Las escenas y scripts de prueba van en `<rol>/pruebas/` (no se exportan).
2. Que el proyecto arranque sin errores: `godot --headless --path . --quit-after 120`.
3. El `<rol>/DEFENSA.md`, actualizado: qué hace la pieza, la matemática con tus palabras y cómo hacer, paso a paso, los cambios en vivo probables (Hechizo Mutador).
4. Una entrada en `<rol>/IA.md`, con el formato de la raíz `IA.md`.
