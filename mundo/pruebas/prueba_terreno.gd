extends SceneTree
# Prueba del terreno. Correr con:
#   godot --headless --path . --script res://mundo/pruebas/prueba_terreno.gd
# Imprime PASS/FAIL por cada comprobación y sale con código 1 si alguna falla.

const Mundo = preload("res://mundo/mundo.gd")

var fallas: int = 0


func comprobar(nombre: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + nombre)
	if not ok:
		fallas += 1


func _initialize() -> void:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	root.add_child(mundo)
	await process_frame  # da tiempo a que corra _ready: construye la malla y la colisión
	var n: int = Mundo.N
	var mitad: float = Mundo.LADO / 2.0

	comprobar("altura(0, 0) > 0 (tierra donde aparece el personaje)", mundo.altura(0.0, 0.0) > 0.0)

	# Todo el borde del cuadrado (esquinas incluidas) queda bajo el agua (y < 0).
	var borde_seco: int = 0
	for k in n + 1:
		var t: float = -mitad + k * Mundo.LADO / n
		for p: Vector2 in [Vector2(-mitad, t), Vector2(mitad, t), Vector2(t, -mitad), Vector2(t, mitad)]:
			if mundo.altura(p.x, p.y) >= 0.0:
				borde_seco += 1
	comprobar("todo el borde, con las esquinas (±40, ±40), está bajo el agua", borde_seco == 0)

	var arrays: Array = mundo.get_node("Terreno/Malla").mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normales: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	comprobar("vértices = (N+1)² = %d (hay %d)" % [(n + 1) * (n + 1), vertices.size()], vertices.size() == (n + 1) * (n + 1))
	comprobar("triángulos = 2·N² = %d (hay %d)" % [2 * n * n, indices.size() / 3.0], indices.size() == 6 * n * n)

	var malas: int = 0
	for v: Vector3 in normales:
		if absf(v.length() - 1.0) > 0.001 or v.y <= 0.0:
			malas += 1
	comprobar("normales unitarias y con y > 0 (caras hacia arriba)", normales.size() == vertices.size() and malas == 0)

	# UVs: una por vértice, UV = (x, z) / METROS_POR_TEXTURA. El último vértice es (40, 40) → (10, 10).
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	comprobar("UVs: una por vértice y UV = (x, z)/%s" % Mundo.METROS_POR_TEXTURA,
		uvs.size() == vertices.size() and uvs[uvs.size() - 1].is_equal_approx(Vector2(mitad, mitad) / Mundo.METROS_POR_TEXTURA))
	var textura: Texture2D = mundo.get_node("Terreno/Malla").material_override.albedo_texture
	comprobar("textura del terreno generada por código (ImageTexture 64×64)",
		textura is ImageTexture and textura.get_width() == 64 and textura.get_height() == 64)
	var agua: ShaderMaterial = mundo.get_node("Agua").get_surface_override_material(0)
	comprobar("el agua usa nuestro shader agua.gdshader", agua.shader.resource_path == "res://mundo/agua.gdshader")

	# Colisión: un rayo hacia abajo en la capa 1 debe chocar con el terreno en altura(0, 0).
	await physics_frame
	await physics_frame
	var rayo := PhysicsRayQueryParameters3D.create(Vector3(0, 50, 0), Vector3(0, -50, 0), 1)
	var choque: Dictionary = root.world_3d.direct_space_state.intersect_ray(rayo)
	comprobar("colisión en la capa 1 a la altura de altura(0, 0)",
		not choque.is_empty() and absf(choque.position.y - mundo.altura(0.0, 0.0)) < 0.01)

	print("RESULTADO: " + ("PASS" if fallas == 0 else "FAIL (%d)" % fallas))
	quit(0 if fallas == 0 else 1)
