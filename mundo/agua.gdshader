// Agua: ondas animadas con TIME e iluminación por bandas (estilo caricatura).
// No mueve vértices (el plano mide 2000 m y casi no tiene vértices): las ondas
// solo cambian la NORMAL en cada pixel, y eso basta para que la luz se mueva.
shader_type spatial;

uniform int bandas : hint_range(1, 8) = 2;                        // niveles de luz
uniform vec3 color_agua : source_color = vec3(0.12, 0.38, 0.62);
uniform float altura_ola = 1.0;                                    // amplitud A de cada onda (m)
uniform float brillo = 0.6;                                        // intensidad del destello del sol

// Dirección y frecuencia de cada onda: vector k, con |k| = 2π / longitud de onda.
const vec2 K1 = vec2(0.35, 0.20);   // longitud ≈ 2π/0.40 ≈ 16 m
const vec2 K2 = vec2(-0.15, 0.40);  // longitud ≈ 2π/0.43 ≈ 15 m

varying vec3 pos_mundo;  // posición en el mundo, de vertex() a fragment()

void vertex() {
	// MODEL_MATRIX lleva el vértice de coordenadas locales de la malla a coordenadas del mundo.
	// Así las ondas dependen de (x, z) del mundo y no de cómo está hecha la malla.
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_mundo.xz;
	// Fase de cada onda viajera: f = k·p − ω·t. Al crecer TIME la cresta avanza en la dirección de k.
	float f1 = dot(K1, p) - 1.2 * TIME;
	float f2 = dot(K2, p) - 0.9 * TIME;
	// Superficie h = A·sen(f1) + A·sen(f2). Su gradiente (pendiente en x y en z) es
	// ∇h = A·k1·cos(f1) + A·k2·cos(f2)   (derivada del seno = coseno, regla de la cadena).
	vec2 pendiente = altura_ola * (K1 * cos(f1) + K2 * cos(f2));
	// A lo lejos las ondas miden menos de un pixel y parpadean: se apagan entre 40 y 180 m.
	// VERTEX aquí es la posición respecto a la cámara, así que su largo es la distancia.
	pendiente *= 1.0 - smoothstep(40.0, 180.0, length(VERTEX));
	// Normal de la superficie y = h(x, z): n = (−∂h/∂x, 1, −∂h/∂z), normalizada.
	vec3 normal_mundo = normalize(vec3(-pendiente.x, 1.0, -pendiente.y));
	// Godot ilumina en espacio de vista: VIEW_MATRIX pasa la normal del mundo a la cámara (w = 0: es dirección).
	NORMAL = normalize((VIEW_MATRIX * vec4(normal_mundo, 0.0)).xyz);
	ALBEDO = color_agua;
}

// Se llama una vez por pixel y por cada luz (sol, fogata). Sustituye la iluminación de Godot.
void light() {
	// Lambert: cuánta luz llega = cos(ángulo entre normal y luz) = N·L, por la atenuación
	// (distancia a la luz y sombra; para el sol solo la sombra).
	float intensidad = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	// Bandas: redondea hacia arriba a múltiplos de 1/bandas. Con 2 → 0, 0.5 o 1; con 4 → 0, 0.25, 0.5, 0.75 o 1.
	float n = float(bandas);
	float banda = ceil(intensidad * n) / n;
	// LIGHT_COLOR trae color × energía × π; se divide entre π como hace Godot. Godot luego multiplica por ALBEDO.
	DIFFUSE_LIGHT += banda * LIGHT_COLOR / PI;
	// Destello (Blinn-Phong): H es el vector medio entre la luz y la cámara. Si la normal casi
	// coincide con H, la luz rebota hacia el ojo. step() lo vuelve una mancha de borde duro.
	vec3 h = normalize(LIGHT + VIEW);
	float especular = pow(max(dot(NORMAL, h), 0.0), 200.0) * ATTENUATION;
	SPECULAR_LIGHT += step(0.5, especular) * brillo * LIGHT_COLOR / PI;
}
