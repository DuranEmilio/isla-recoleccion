# Defensa · Mundo

La isla completa: terreno con malla propia, agua con shader propio, materiales con textura generada por código, árboles fractales y luces.

| Pieza | Archivo | Sección |
|---|---|---|
| Terreno (ArrayMesh) | `mundo/mundo.gd` | 1 |
| Shader del agua | `mundo/agua.gdshader` | 2 |
| Materiales: textura y brillo | `mundo/mundo.gd`, `mundo/mundo.tscn` | 3 |
| Árboles fractales | `mundo/arboles.gd` | 4 |
| Luces (sol, fogata, cielo) | `mundo/mundo.tscn` | 5 |

Nodos de `mundo/mundo.tscn`: `Terreno` (Malla + Forma), `Agua`, `Arboles`, `Sol`, `Fogata` (con `Brasa`), `Entorno`.

**Para verlo:** abre `mundo/pruebas/vista_terreno.tscn` y pulsa **F6** (vista aérea), o corre el juego con **F5**. El terreno y los árboles se generan con código al arrancar (`_ready`), así que en el visor del editor no aparecen: hay que correr la escena.

**Pruebas automáticas:**
```
godot --headless --path . --script res://mundo/pruebas/prueba_terreno.gd
godot --headless --path . --script res://mundo/pruebas/prueba_arboles.gd
```

**Rendimiento:** solo 4 mallas: terreno, agua, árboles (los 12 en una sola malla) y brasa. Cada una es una llamada de dibujo por pasada (las sombras agregan pasadas).

---

## 1. Terreno

### Qué hace
1. Una fórmula `altura(x, z)` dice qué tan alto está el suelo en cada punto.
2. Se arma una cuadrícula de N×N celdas sobre el cuadrado de 80×80 m; cada vértice sube a `y = altura(x, z)`.
3. Cada celda se parte en 2 triángulos (índices), se calculan las normales a mano y se pinta por altura.
4. Con esos mismos triángulos se crea la colisión (capa 1, `mundo`) para que el personaje camine encima.

### La forma de la isla: `altura(x, z)` (`mundo.gd:13-21`)
```
d² = (x² + z²) / RADIO²
altura = ALTURA_CENTRO · (1 − d²)  +  RELIEVE · sen(0.15·x) · sen(0.2·z)
         └──────── cúpula ───────┘     └────────── colinas ──────────┘
```
- **Cúpula** (paraboloide): `x² + z²` es la distancia al centro al cuadrado (Pitágoras). En el centro d² = 0 → altura 6 m; a 30 m (RADIO) d² = 1 → altura 0 (la playa); más lejos d² > 1 → altura negativa: queda bajo el mar.
- **Colinas**: el producto de dos senos hace un "tablero" de lomas y hoyos de ±2.5 m. Longitud de onda = 2π/frecuencia: 2π/0.15 ≈ 42 m en x y 2π/0.2 ≈ 31 m en z. También deforma la costa, que deja de ser un círculo.
- **Centro plano**: en (0, 0) sen(0) = 0, así que las colinas valen 0 y su pendiente también es 0; la cúpula tiene su punto más alto ahí. Resultado: altura(0, 0) = 6 m y suelo casi plano donde aparece el personaje.
- **Bordes bajo el agua**: en el borde (40 m) la cúpula vale 6·(1 − 40²/30²) ≈ −4.7 m y las colinas suman como mucho 2.5 m.
- Pendiente máxima en tierra ≈ 42°, menor que los 45° que sube un `CharacterBody3D` por defecto.
- Es una fórmula pura: funciona antes de `_ready` y la usan Personaje, Juego y los árboles para colocar cosas encima.

### Vértices (`mundo.gd:37-51`)
- `paso = LADO / N` = 80/80 = 1 m por celda.
- Hay **(N+1)×(N+1)** vértices (para N celdas en una fila se necesitan N+1 postes). Con N = 80: 81² = **6561**.
- Vértice (i, j): `x = −40 + i·paso`, `z = −40 + j·paso`, `y = altura(x, z)`. Se guarda en el índice `j·(N+1) + i`.

### Triángulos e índices (`mundo.gd:53-65`)
```
a = (i, j)      b = (i+1, j)          a = j·(N+1) + i,  b = a + 1
c = (i, j+1)    d = (i+1, j+1)        c = a + (N+1),    d = c + 1
```
Dos triángulos por celda: **(a, b, d)** y **(a, d, c)** → **2·N²** triángulos = **12 800**.
Con `ARRAY_INDEX` cada vértice se guarda una sola vez y los triángulos lo reutilizan por su número.

**Orden de enrollado (winding)**: Godot toma como cara de **frente** la que, vista desde la cámara, recorre sus vértices en sentido **horario**; la de atrás no se dibuja (*back-face culling*). Vistos desde arriba (+x a la derecha, +z hacia abajo), a→b→d y a→d→c van en sentido horario: las caras miran hacia arriba.

### Normales (`mundo.gd:67-82`)
- Por triángulo (p0, p1, p2): **n = (p2 − p0) × (p1 − p0)** (producto cruz), perpendicular al triángulo. Con el enrollado horario sale hacia arriba. Ejemplo plano: (0,0,1) × (1,0,0) = (0,1,0).
- Su largo es el doble del área del triángulo: al **sumarla** a sus 3 vértices los triángulos grandes pesan más.
- Al final cada suma se **normaliza** (largo 1): la normal del vértice es el promedio de las caras que lo tocan y la luz se ve suave.

### Color por altura (`mundo.gd:98-105`)
- `smoothstep(a, b, y)` vale 0 si y ≤ a, 1 si y ≥ b, y sube suave en medio. `lerp(c1, c2, t) = c1·(1 − t) + c2·t`.
- Arena → pasto entre 0.5 y 2 m; pasto → roca entre 6.2 y 7.2 m.

### Malla y colisión
- `mundo.gd:84-94`: los arrays crudos (vértices, normales, colores, UVs, índices) van en un `Array` de tamaño `Mesh.ARRAY_MAX` y `add_surface_from_arrays(PRIMITIVE_TRIANGLES, ...)` crea la superficie.
- `mundo.gd:24-28`: `_ready` pone la malla en `Terreno/Malla` y crea la colisión con `create_trimesh_shape()`. El `StaticBody3D` `Terreno` está en la capa 1.

### Hechizo Mutador: terreno
**Resolución N** (`mundo.gd:5`): vértices = (N+1)², triángulos = 2·N².

| N | vértices | triángulos | qué se espera ver |
|---|---|---|---|
| 10 | 121 | 200 | celdas de 8 m: isla facetada |
| 20 | 441 | 800 | se notan los triángulos |
| 40 | 1681 | 3200 | casi igual que 80 |
| 80 | 6561 | 12 800 | actual (celdas de 1 m) |
| 160 | 25 921 | 51 200 | igual de suave, 4 veces más trabajo |

- **Más alta** (`mundo.gd:6`): `ALTURA_CENTRO = 10.0` → centro a 10 m, laderas de ≈ 48° (el personaje ya no sube algunas).
- **Más ancha** (`mundo.gd:7`): `RADIO = 34.0` → más tierra. Con `RADIO = 35` el borde sale del agua y la prueba marca FAIL.
- **Colinas** (`mundo.gd:8` y `:20`): `RELIEVE = 0.0` → cúpula lisa y costa circular; frecuencias mayores → colinas más pequeñas y numerosas.
- **Invertir los índices** (`mundo.gd:65`): `[a, d, b, a, c, d]`. Visto desde arriba **la isla desaparece** (culling), las normales salen hacia abajo y la colisión se voltea (en la prueba el rayo ya no choca).
- **Sin normales** (`mundo.gd:88`, comentar la línea): la malla se dibuja, pero el sombreado ya no sigue la inclinación y aparecen rayas finas.

---

## 2. Shader del agua (`mundo/agua.gdshader`)

### Qué hace
El agua es un plano de 2000×2000 m con **nuestro shader**. Las ondas se animan con `TIME` y la luz se dibuja en **bandas** (estilo caricatura): con `bandas = 2` el agua solo tiene 2 tonos iluminados. Además hace destellos donde el sol se refleja hacia la cámara.

No mueve vértices: el plano tiene solo 4 esquinas y subdividir 2000 m costaría mucho. Las ondas cambian la **normal** en cada pixel, y como la luz depende de la normal, la luz es la que se mueve.

### `vertex()` (`agua.gdshader:17-21`): se ejecuta una vez por vértice
- `pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz`: pasa el vértice de coordenadas locales de la malla a coordenadas del mundo (multiplicar por la matriz del modelo: posición, rotación y escala del nodo). Se guarda en un `varying`, que la GPU interpola para cada pixel. Así las ondas dependen del lugar del mundo y no de la malla.

### `fragment()` (`agua.gdshader:23-39`): se ejecuta una vez por pixel
1. `f = k·p − ω·t` (líneas 26-27): la **fase** de una onda viajera. `k` (K1, K2) es la dirección y la frecuencia espacial (longitud de onda = 2π/|k| ≈ 15-16 m); ω (1.2 y 0.9) es la rapidez. Al crecer `TIME` la cresta avanza en la dirección de k.
2. La superficie sería `h = A·sen(f1) + A·sen(f2)`. Su **gradiente** (línea 30) es `∇h = A·k1·cos(f1) + A·k2·cos(f2)` (la derivada de sen es cos y la regla de la cadena saca k).
3. Línea 33: a más de 40 m las ondas se aplanan poco a poco (hasta 180 m), porque una onda más chica que un pixel parpadea (aliasing).
4. Línea 35: la normal de una superficie `y = h(x, z)` es `(−∂h/∂x, 1, −∂h/∂z)` normalizada.
5. Línea 37: Godot calcula la luz en **espacio de vista** (cámara), así que la normal se multiplica por `VIEW_MATRIX` (con w = 0 porque es una dirección, no un punto).
6. Línea 38: `ALBEDO` es el color base del agua.

### `light()` (`agua.gdshader:42-56`): se ejecuta una vez por pixel **y por cada luz** (sol y fogata)
1. Línea 45: **Lambert**: `intensidad = max(N·L, 0) · ATTENUATION`. N·L es el coseno del ángulo entre la normal y la dirección hacia la luz: 1 si la luz pega de frente, 0 si pega de lado. `ATTENUATION` trae la sombra (y, en la fogata, la distancia).
2. Línea 48: **bandas**: `banda = ceil(intensidad · bandas) / bandas`. Redondea hacia arriba a múltiplos de 1/bandas:
   - `bandas = 2` → niveles 0, 0.5, 1 (dos bandas de luz).
   - `bandas = 4` → niveles 0, 0.25, 0.5, 0.75, 1 (cuatro bandas).
3. Línea 50: suma la luz difusa. `LIGHT_COLOR` ya trae color × energía × π; se divide entre π como hace Godot. Godot luego la multiplica por `ALBEDO`.
4. Líneas 53-55: **destello Blinn-Phong**. `H = normalize(L + V)` es el vector a medio camino entre la luz y la cámara; si la normal coincide con H el rayo rebota hacia el ojo. `pow(N·H, 200)` solo es grande muy cerca de esa coincidencia; `step(0.5, …)` lo convierte en una mancha de borde duro (caricatura).

Verificado en capturas con el renderer Compatibility: 2 bandas → 2 tonos de azul; 4 bandas → 4 tonos; destellos blancos hacia el sol; el agua cambia entre cuadros (se mueve).

### Hechizo Mutador: shader
- **«Pasa tu shader de dos bandas de luz a cuatro»**: en `agua.gdshader:6` cambia `= 2` por `= 4`. O en el editor: `Mundo/Agua` → Inspector → *Surface Material Override → 0 → Shader Parameters → Bandas* = 4. Se ve: en vez de 2 tonos de azul aparecen 4; las fronteras entre tonos son más y más finas. Con valores muy grandes (8) el agua se ve casi suave, porque los escalones de 1/bandas se vuelven pequeños.
- **Olas más fuertes**: `altura_ola` (línea 8) de 1.0 a 2.0 → normales más inclinadas, más zonas oscuras y más bandas visibles. Con 0 el agua queda de un solo tono.
- **Más rápido**: cambia 1.2 y 0.9 (líneas 26-27) por números mayores. Signo contrario → las ondas viajan al revés.
- **Sin destello**: `brillo = 0.0` (línea 9).
- **Color**: `color_agua` (línea 7).

---

## 3. Materiales: textura y brillo

### Textura generada por código (`mundo.gd:108-121`)
- `Image.create(64, 64, …)` crea una imagen vacía de 64×64 pixeles. Cada pixel recibe un gris al azar entre 0.8 y 1 (`RandomNumberGenerator` con semilla fija = siempre la misma textura). Es "ruido blanco": parece grano de arena o pasto.
- `generate_mipmaps()` crea copias reducidas (32×32, 16×16, …). De lejos la GPU usa la pequeña y el grano no parpadea.
- `ImageTexture.create_from_image(imagen)` la convierte en textura para la GPU.
- No se usa `NoiseTexture2D` porque se genera en hilos y la exportación web es sin hilos.

### UVs (`mundo.gd:50-51` y `:90`)
- Las UV dicen qué punto de la textura (de 0 a 1) le toca a cada vértice. `UV = (x, z) / 4`: la textura cubre 4 m y, como el material repite la textura, se vuelve a empezar cada 4 m.
- Se guardan en `ARRAY_TEX_UV` junto a vértices, normales y colores.

### Cómo se combina con los colores (`mundo.gd:29-30` y `mundo.tscn`, `Mat_terreno`)
El `StandardMaterial3D` del terreno tiene `vertex_color_use_as_albedo`: el color final = **color del vértice × textura**. La arena, el pasto y la roca siguen saliendo de la altura, y la textura los oscurece de 0 a 20 % pixel por pixel.

### Brillo: qué hace cada parámetro
| Parámetro | Qué hace | Terreno | Árboles | Agua |
|---|---|---|---|---|
| `roughness` (rugosidad) | 0 = espejo, el reflejo del sol es un punto fuerte; 1 = mate, el reflejo se reparte y casi no se ve | 0.9 (tierra mate) | 1.0 | lo hace el shader |
| `specular` (`metallic_specular`) | Cuánto reflejo directo tiene un material no metálico (por defecto 0.5) | 0.3 (poco brillo) | 0.2 | `brillo = 0.6` en el shader |
| `metallic` | 0 = no metal (difunde su color); 1 = metal (casi no difunde, refleja el entorno teñido de su color) | 0 | 0 | — |

`emission` (en la `Brasa` de la fogata): color que el objeto emite por sí mismo aunque no le llegue luz; naranja con energía 2.

Nada en la isla es metal, por eso `metallic = 0`. El agua es lo más brillante: su destello lo calcula `light()`.

### Hechizo Mutador: materiales
- **Grano más fuerte**: en `mundo.gd:117` cambia `0.8` por `0.5` → el suelo se ve más manchado.
- **Grano más fino o más grande**: `METROS_POR_TEXTURA` (`mundo.gd:9`) = 1 → la textura se repite cada metro (grano 4 veces más fino); 16 → grano grande.
- **Brillo**: en `mundo.tscn`, `Terreno/Malla` → *Material Override* → *Roughness* = 0.1 y *Specular* = 1 → se esperan reflejos fuertes del sol en las laderas que miran hacia él (el suelo se ve como plástico mojado). *Metallic* = 1 → el suelo se oscurece y refleja el cielo (se espera; un metal no difunde la luz).

---

## 4. Árboles fractales (`mundo/arboles.gd`)

### Qué hace
12 árboles generados con una **regla recursiva**: cada rama es una pirámide y de su punta salen `HIJOS` = 3 ramas más cortas, que a su vez hacen lo mismo, hasta llegar a `niveles`. Las ramas del último nivel son las hojas (verdes y anchas).

### La regla: `rama(origen, direccion, largo, nivel)` (`arboles.gd:40-54`)
1. `fin = origen + direccion · largo` (línea 41): la punta de la rama.
2. **Caso base** (líneas 42-45): si `nivel == niveles` dibuja una hoja y termina. Sin caso base la recursión nunca acabaría.
3. Dibuja la rama café (línea 46).
4. `lateral = direccion × FORWARD` (línea 48): producto cruz → un eje perpendicular a la rama.
5. Para cada hija k (líneas 50-54): primero inclina la dirección `ABERTURA` (0.6 rad ≈ 34°) girándola alrededor de `lateral`, y luego la gira alrededor de la rama madre `giro + k·360°/HIJOS`: las 3 hijas quedan repartidas cada 120°, como un paraguas. Cada hija mide `REDUCCION` = 70 % de su madre y llama a `rama(fin, hija, largo · 0.7, nivel + 1)`.
6. `giro` sale de un `RandomNumberGenerator` con semilla fija (`arboles.gd:29`): los árboles se ven distintos entre sí pero salen iguales en cada corrida (deterministas).

### Cuántas ramas hay
Con b hijas por rama (b = `HIJOS` = 3):
- Nivel 0: 1 (el tronco). Nivel 1: b. Nivel 2: b·b = b². **Nivel k: b^k**, porque cada rama del nivel anterior se multiplica por b.
- **Total** con niveles 0..n: 1 + b + b² + … + bⁿ = **(b^(n+1) − 1)/(b − 1)** (serie geométrica).

| niveles (n) | ramas en el último nivel (bⁿ) | ramas por árbol | 12 árboles | triángulos (×4) |
|---|---|---|---|---|
| 2 | 9 | 13 | 156 | 624 |
| **3 (actual)** | 27 | 40 | 480 | 1920 |
| 4 | 81 | 121 | 1452 | 5808 |
| 5 | 243 | 364 | 4368 | 17 472 |

La prueba `prueba_arboles.gd` cuenta los vértices de la malla para n = 0..4 y verifica que coinciden con la fórmula.

### Geometría: `piramide()` y `triangulo()` (`arboles.gd:58-78`)
- Cada rama es un **tetraedro**: una base triangular y una punta. `u` y `v` (líneas 61-62) son dos vectores perpendiculares a la rama (productos cruz); las 3 esquinas de la base están en `base + radio·(u·cos θ + v·sen θ)` con θ = 0°, 120°, 240° (un círculo).
- 4 triángulos por rama: 3 caras hasta la punta + la base. Cada uno con normal plana `(c − a) × (b − a)`, el mismo producto cruz y el mismo sentido horario que el terreno.
- Todo va a un solo `SurfaceTool` → **una sola malla para los 12 árboles** (una llamada de dibujo), no un nodo por rama.

### Dónde están
`POSICIONES` (`arboles.gd:14-18`): 12 puntos (x, z) elegidos a mano, sobre tierra y fuera de las zonas reservadas del contrato (recorridos de obstáculos y 4 m alrededor del inicio). La altura sale de `altura(x, z)` del Mundo (línea 34); el tronco empieza 0.2 m bajo el suelo para no flotar en laderas. Sin colisión por ahora.

### Hechizo Mutador: árboles
- **«Agrega un nivel más a tu regla fractal»**: selecciona `Mundo/Arboles` → Inspector → **Niveles** de 3 a 4 (o `arboles.gd:5`) y corre la escena. Se ve: copas mucho más llenas. Ramas por árbol: de 40 a 121. **Por qué crece tanto**: el nuevo nivel agrega b⁴ = 81 ramas, una por cada hija de las 27 hojas anteriores (27·3). Cada nivel multiplica por 3 las ramas del último nivel: el crecimiento es **exponencial**, no lineal.
- **Más hijas**: `HIJOS = 2` (línea 7) → árbol binario: (2^(n+1) − 1)/1 = 15 ramas con n = 3.
- **Más abierto o más cerrado**: `ABERTURA` (línea 8): 0.3 → árbol estrecho (ciprés); 1.0 → copa muy abierta.
- **Ramas más largas**: `REDUCCION` (línea 9) de 0.7 a 0.85.
- **Otros árboles**: cambia la semilla (línea 29) → otros giros, misma cantidad de ramas.

---

## 5. Luces (`mundo/mundo.tscn`)

Cada luz aporta algo distinto; en `light()` del agua se ve que se suman (una llamada por luz).

### Sol: `DirectionalLight3D` (nodo `Sol`)
- Una luz **direccional** está "infinitamente lejos": todos sus rayos son **paralelos**. Solo importa su rotación, no su posición.
- Rotación actual: **X = −35°, Y = 60°** → el sol está a 35° sobre el horizonte; la luz viaja en la dirección (−0.71, −0.57, −0.41): viene del lado +x y un poco de +z. Color blanco, energía 1.
- **Sombras por shadow map**: Godot dibuja la escena desde el punto de vista del sol y guarda en una textura (el *shadow map*) qué tan lejos está lo primero que toca cada rayo. Al dibujar un pixel, si hay algo más cercano al sol que él en esa textura, está en sombra.
- Largo de la sombra en suelo plano = altura del objeto / tan(elevación). Con 35°: un árbol de 5 m proyecta ≈ 5/0.70 ≈ 7 m de sombra.

### Fogata: `OmniLight3D` (nodo `Fogata`, en (−11, 9), entre dos árboles)
- Una luz **omni** es un **punto** que alumbra en todas direcciones. Color naranja (1, 0.55, 0.25), energía 4, alcance (`omni_range`) 10 m, con sombra.
- **Decae con la distancia** d: Godot usa `atenuación = (1 − (d/alcance)⁴)² / d`. Cerca es fuerte, se debilita como 1/d y llega a 0 exacto a los 10 m.
- Su sombra es un shadow map en todas direcciones (cubo): los troncos cercanos proyectan sombras que salen **radiales** desde la fogata, no paralelas como las del sol.
- `mundo.gd:32` la coloca 1 m sobre `altura(x, z)`. `Brasa` es una esfera con emisión naranja para que se vea de dónde sale la luz (no proyecta sombra).
- De día se nota como un resplandor cálido sobre el pasto; con el sol apagado es la única luz directa y se ve el círculo de luz que se apaga hacia los 10 m.

### Luz ambiente del cielo (`Entorno` → `Environment`)
- *Ambient Light → Source = Sky*: el cielo procedural ilumina todo un poco y desde todas direcciones. Es **relleno sin dirección**: no hace sombras ni depende de la normal.
- Por eso las sombras del sol son azul verdoso y no negras: ahí no llega el sol, solo el cielo.

### Hechizo Mutador: luces
- **«Cambia el color y la dirección de la luz principal y di cómo cambia la sombra»**: selecciona `Mundo/Sol` → Inspector.
  - **Dirección**: *Node3D → Transform → Rotation*.
    - **X** = −(elevación). `−70` → sol alto: sombras cortas (≈ 0.36 × altura) y casi debajo de los objetos. `−15` → atardecer: sombras largas (≈ 3.7 × altura) y laderas contrarias al sol muy oscuras. Con X positivo la luz apunta hacia arriba: nada recibe sol.
    - **Y** = hacia dónde va la luz (rumbo). Al cambiarla las sombras giran alrededor de los árboles; la sombra siempre apunta en el sentido en que viaja la luz.
  - **Color**: *Light → Color*. Ej. naranja (1, 0.6, 0.3): las caras iluminadas se tiñen de naranja; las sombras **no** cambian de color, porque una sombra es donde no llega el sol: ahí solo queda el ambiente azulado del cielo. Con X = −15 da un atardecer. El agua también cambia: sus bandas usan `LIGHT_COLOR`.
  - **Energía**: *Light → Energy*: más alta → más contraste entre luz y sombra.
  - **Sin sombras**: desmarca *Shadow → Enabled*: los árboles y el personaje dejan de proyectar sombra.
- **Fogata**: `Mundo/Fogata` → *Omni → Range* (alcance) de 10 a 20 → el círculo de luz crece; *Energy* 4 → 10 → más intenso; *Color* a azul → luz fría. Para verla sola, oculta el `Sol` (ojo en el árbol de escena).
- **Ambiente**: `Mundo/Entorno` → *Environment → Ambient Light → Energy* de 1 a 0 → las sombras se vuelven casi negras (sin relleno); a 2 → todo se ve más lavado.
