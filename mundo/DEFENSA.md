# Defensa · Mundo · Terreno

## Qué hace la pieza
Construye la isla: un terreno hecho con **nuestra propia malla** (`ArrayMesh`), no con una primitiva de Godot.
1. Una fórmula `altura(x, z)` dice qué tan alto está el suelo en cada punto.
2. Se arma una cuadrícula de N×N celdas sobre el cuadrado de 80×80 m; cada vértice sube a `y = altura(x, z)`.
3. Cada celda se parte en 2 triángulos (índices), se calculan las normales a mano y se pinta por altura.
4. Con esos mismos triángulos se crea la colisión (capa 1, `mundo`) para que el personaje camine encima.
5. Además: un plano de agua en y = 0, el sol con sombras y el cielo.

Archivos: `mundo/mundo.gd` (todo el código), `mundo/mundo.tscn` (nodos: Terreno, Agua, Sol, Entorno).
Para verlo: abre `mundo/pruebas/vista_terreno.tscn` y pulsa **F6** (vista aérea), o corre el juego con **F5**.
Prueba automática: `godot --headless --path . --script res://mundo/pruebas/prueba_terreno.gd`.

## La matemática

### 1. La forma de la isla — `altura(x, z)` (`mundo.gd:12-20`)
```
d² = (x² + z²) / RADIO²
altura = ALTURA_CENTRO · (1 − d²)  +  RELIEVE · sen(0.15·x) · sen(0.2·z)
         └──────── cúpula ───────┘     └────────── colinas ──────────┘
```
- **Cúpula** (paraboloide): `x² + z²` es la distancia al centro al cuadrado (Pitágoras). En el centro d² = 0 → altura 6 m; a 30 m (RADIO) d² = 1 → altura 0 (la playa); más lejos d² > 1 → altura negativa: queda bajo el mar. Por eso la isla es alta en el centro y baja hacia el agua.
- **Colinas**: el producto de dos senos hace un "tablero" de lomas y hoyos de ±2.5 m. Longitud de onda = 2π/frecuencia: 2π/0.15 ≈ 42 m en x y 2π/0.2 ≈ 31 m en z. También deforma la costa, que deja de ser un círculo.
- **Centro plano**: en (0, 0) sen(0) = 0, así que las colinas valen 0 y su pendiente también es 0; la cúpula tiene su punto más alto ahí (pendiente 0). Resultado: altura(0, 0) = 6 m y suelo casi plano donde aparece el personaje.
- **Bordes bajo el agua**: en el borde (40 m) la cúpula vale 6·(1 − 40²/30²) ≈ −4.7 m y las colinas suman como mucho 2.5 m, así que el borde queda bajo el agua (la prueba lo revisa en todo el borde).
- Pendiente máxima en tierra ≈ 42°, menor que los 45° que sube un `CharacterBody3D` por defecto.
- Es una fórmula pura: funciona antes de `_ready` y la usan Personaje y Juego para colocar cosas encima.

### 2. Vértices (`mundo.gd:32-43`)
- `paso = LADO / N` = 80/80 = 1 m por celda.
- Hay **(N+1)×(N+1)** vértices (para N celdas en una fila se necesitan N+1 postes). Con N = 80: 81² = **6561**.
- Vértice (i, j): `x = −40 + i·paso`, `z = −40 + j·paso`, `y = altura(x, z)`. Se guarda en el índice `j·(N+1) + i` (fila por fila).

### 3. Triángulos e índices (`mundo.gd:45-57`)
Cada celda tiene 4 esquinas:
```
a = (i, j)      b = (i+1, j)          a = j·(N+1) + i,  b = a + 1
c = (i, j+1)    d = (i+1, j+1)        c = a + (N+1),    d = c + 1
```
Dos triángulos por celda: **(a, b, d)** y **(a, d, c)** → **2·N²** triángulos = **12 800** (y 6·N² índices).
Con `ARRAY_INDEX` cada vértice se guarda una sola vez y los triángulos lo reutilizan por su número.

**Orden de enrollado (winding)**: Godot toma como cara de **frente** la que, vista desde la cámara, recorre sus vértices en sentido **horario**; la de atrás no se dibuja (*back-face culling*). Vistos desde arriba (+x a la derecha, +z hacia abajo), a→b→d y a→d→c van en sentido horario, así que las caras miran hacia arriba. Verificado: si se invierte el orden, la isla desaparece vista desde arriba (ver Hechizo Mutador).

### 4. Normales (`mundo.gd:59-74`)
La normal dice hacia dónde "mira" la superficie; la luz la usa para decidir qué tan iluminado está cada punto.
- Por triángulo (p0, p1, p2): **n = (p2 − p0) × (p1 − p0)** (producto cruz). El producto cruz de dos lados es perpendicular a los dos, o sea, al triángulo. Con este orden y el enrollado horario sale hacia arriba (y > 0). Ejemplo plano: (0,0,1) × (1,0,0) = (0,1,0).
- Su largo es el doble del área del triángulo, así que al **sumarla** a sus 3 vértices los triángulos grandes pesan más.
- Al final cada suma se **normaliza** (largo 1). Resultado: la normal de cada vértice es el promedio de las caras que lo tocan, y la luz se ve suave en vez de facetada.
- No se usa `SurfaceTool.generate_normals()`: se calculan a mano.

### 5. Color por altura (`mundo.gd:89-96`)
- `smoothstep(a, b, y)` vale 0 si y ≤ a, 1 si y ≥ b, y sube suave en medio.
- `lerp(c1, c2, t)` mezcla colores: `c1·(1 − t) + c2·t`.
- Arena → pasto entre 0.5 y 2 m; pasto → roca entre 6.2 y 7.2 m (solo las cimas). El color va en `ARRAY_COLOR` y el material del terreno (`vertex_color_use_as_albedo`) lo usa como color base.

### 6. Malla, colisión, agua y luz
- `mundo.gd:76-85`: los 4 arrays crudos (vértices, normales, colores, índices) van en un `Array` de tamaño `Mesh.ARRAY_MAX`, cada uno en su posición, y `add_surface_from_arrays(PRIMITIVE_TRIANGLES, ...)` crea la superficie.
- `mundo.gd:23-27`: `_ready` pone la malla en `Terreno/Malla` y crea la colisión con `create_trimesh_shape()` (los mismos triángulos). El `StaticBody3D` `Terreno` está en la capa 1 (`mundo`, valor por defecto).
- `mundo.tscn`: `Agua` es un `PlaneMesh` de 2000×2000 m en y = 0 (cubre hasta el horizonte). `Entorno` es un `WorldEnvironment` con cielo procedural, que también da la luz ambiente (por eso las sombras no son negras).

### 7. El sol (`mundo.tscn`, nodo `Sol`)
- `DirectionalLight3D`: luz muy lejana, todos los rayos paralelos. Solo importa su **rotación**, no su posición.
- Rotación actual: **X = −35°, Y = 60°** → el sol está a 35° sobre el horizonte y la luz viaja en la dirección (−0.71, −0.57, −0.41): viene del lado +x (derecha de la cámara inicial) y un poco de +z.
- Color **blanco** (1, 1, 1), energía 1, **sombras activas** (`shadow_enabled`).
- Largo de la sombra en suelo plano = altura del objeto / tan(elevación). Con 35°: un personaje de 2 m proyecta ≈ 2/0.70 ≈ 2.9 m de sombra.

## Hechizo Mutador (cambios en vivo)

### Cambiar la resolución N (`mundo.gd:5`)
Cambia `const N: int = 80` y ejecuta. Vértices = (N+1)², triángulos = 2·N²:

| N | vértices | triángulos | qué se espera ver |
|---|---|---|---|
| 10 | 121 | 200 | celdas de 8 m: isla facetada, costa en picos |
| 20 | 441 | 800 | se notan los triángulos |
| 40 | 1681 | 3200 | casi igual que 80 |
| 80 | 6561 | 12 800 | actual (celdas de 1 m) |
| 160 | 25 921 | 51 200 | igual de suave, 4 veces más trabajo |

La forma no cambia (la da la fórmula); solo cambia cuántos puntos la muestrean. Corre la prueba: imprime los conteos.

### Isla más alta (`mundo.gd:6`)
`ALTURA_CENTRO = 10.0` → centro a 10 m, más cimas de roca, laderas más empinadas (≈ 48°: el personaje ya no sube algunas). El borde sigue bajo el agua.

### Isla más ancha (`mundo.gd:7`)
`RADIO = 34.0` → la costa se aleja (más tierra). Límite: con `RADIO = 35` el borde del cuadrado sale del agua y la prueba marca FAIL en «todo el borde... bajo el agua», porque a 40 m la cúpula ya no baja lo suficiente.

### Más o menos colinas (`mundo.gd:8` y `:19`)
`RELIEVE = 0.0` → cúpula lisa y costa circular. `RELIEVE = 5.0` → colinas de ±5 m, pendientes ≈ 54°. Subir las frecuencias (0.15, 0.2) → colinas más pequeñas y numerosas (longitud de onda = 2π/frecuencia).

### Invertir el orden de los índices (`mundo.gd:57`)
Cambia `[a, b, d, a, d, c]` por `[a, d, b, a, c, d]`. Observado:
- Vista desde arriba **la isla desaparece**: solo se ve el agua (y alguna silueta oscura). Los triángulos ahora son antihorarios vistos desde arriba → Godot los toma como caras traseras y no los dibuja (culling).
- Las normales salen hacia abajo (el producto cruz cambia de signo al cambiar el orden).
- La colisión también se voltea: en la prueba el rayo que baja desde arriba ya no choca (FAIL), así que espera que el personaje caiga a través del suelo.

### No calcular normales (`mundo.gd:80`)
Comenta `arrays[Mesh.ARRAY_NORMAL] = normales`. Observado: la malla se sigue dibujando, pero el sombreado ya no sigue la inclinación de las laderas y aparecen rayas finas sobre el terreno; solo las sombras proyectadas dan pista del relieve. La luz necesita la normal para saber qué tan de frente le pega a cada punto (brillo ∝ cos del ángulo entre la normal y la dirección de la luz).

### Cambiar color y dirección del sol
En el editor: selecciona `Mundo/Sol` (en `mundo.tscn`) → Inspector.
- **Dirección**: `Node3D > Transform > Rotation`.
  - **X** = −(elevación). `−70` → sol alto: sombras cortas (≈ 0.36 × altura) y debajo de los objetos. `−15` → atardecer: sombras largas (≈ 3.7 × altura) y laderas contrarias al sol muy oscuras. Si X es positivo la luz apunta hacia arriba: todo queda sin luz directa.
  - **Y** = hacia dónde se gira la luz (rumbo). Al cambiarla las sombras giran alrededor de los objetos; la sombra siempre apunta en el sentido en que viaja la luz.
- **Color**: `Light3D > Light > Color`. Ej. naranja (1, 0.6, 0.3): las caras iluminadas se tiñen de naranja; las sombras **no** cambian de color, porque una sombra es donde no llega el sol: ahí solo queda la luz ambiente azulada del cielo. Ponerlo junto con X = −15 da un atardecer creíble.
- **Energía**: `Light > Energy` (1 = actual): más alta, más contraste entre luz y sombra.
- Sin sombras: desmarca `Shadow > Enabled`.
