class_name Outline
extends RefCounted

const DEFAULT_MATERIAL := preload("res://assets/materials/outline_white.tres")

static func apply(root: Node, enabled: bool, material: Material = DEFAULT_MATERIAL) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = material if enabled else null
