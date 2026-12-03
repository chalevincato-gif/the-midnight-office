extends SceneTree

func _init() -> void:
	var packed: PackedScene = load("res://assets/models/_axis_test.glb")
	if packed == null:
		print("AXIS_FAIL no scene")
		quit(1)
		return
	var root := packed.instantiate()
	_walk(root, 0)
	quit(0)


func _walk(node: Node, depth: int) -> void:
	var prefix := "  ".repeat(depth)
	if node is Node3D:
		var spatial := node as Node3D
		print("AXIS ", prefix, spatial.name, " local ", spatial.position, " rot ", spatial.rotation_degrees, " scale ", spatial.scale)
		if spatial is MeshInstance3D:
			print("AXIS_AABB ", (spatial as MeshInstance3D).get_aabb())
	for child in node.get_children():
		_walk(child, depth + 1)
