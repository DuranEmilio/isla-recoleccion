extends Node3D
# Escena de integración. Solo la edita el líder (ver CONTRATOS.md).


func _ready() -> void:
	# El personaje empieza en el centro de la isla, parado sobre el terreno.
	var inicio := Vector3(0.0, 0.0, 0.0)
	inicio.y = $Mundo.altura(inicio.x, inicio.z) + 0.1
	$Personaje.global_position = inicio
