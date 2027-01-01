extends RefCounted
## ADM_interactive_surfaces_v1 binding validation only (no runtime content).
const MaterialRules = preload("res://scripts/validation/adm_material_validation.gd")
const EXTENSION := "ADM_interactive_surfaces_v1"


static func _has_only(value: Dictionary, keys: Array) -> bool:
	for key in value:
		if key not in keys and key not in ["extras", "extensions"]:
			return false
	return true


static func validate(manifest: Dictionary) -> String:
	var extensions: Dictionary = manifest.get("extensions", {})
	var materials: Array = manifest.get("materials", [])
	var surfaces: Array = []
	if extensions.has(EXTENSION):
		var payload: Variant = extensions[EXTENSION]
		if not payload is Dictionary or payload.get("version") != "1.0.0" or not _has_only(payload, ["version", "surfaces"]):
			return EXTENSION + " requires exact version 1.0.0 and valid members."
		if not payload.get("surfaces") is Array or payload.surfaces.is_empty():
			return EXTENSION + ".surfaces must be a nonempty array."
		surfaces = payload.surfaces
	var ids := {}
	var bound := {}
	var id_pattern := RegEx.new()
	if id_pattern.compile("^[a-z][a-z0-9_]{0,63}$") != OK:
		return "Cannot compile surface ID validation pattern."
	for surface in surfaces:
		if not surface is Dictionary or not _has_only(surface, ["surfaceId", "bindings", "aspectRatio"]):
			return "Interactive surface must be an object with known members."
		var id: Variant = surface.get("surfaceId")
		if not id is String or id_pattern.search(id) == null or ids.has(id):
			return "Invalid or duplicate interactive surfaceId."
		ids[id] = true
		if surface.has("aspectRatio"):
			var ratio: Variant = surface.aspectRatio
			if not MaterialRules.number_in_range(ratio, 0.0, 1000.0) or PackedFloat32Array([ratio])[0] <= 0.0:
				return "Interactive surface aspectRatio must remain positive as F32."
		if not surface.get("bindings") is Array or surface.bindings.is_empty():
			return "Interactive surface bindings must be a nonempty array."
		for binding in surface.bindings:
			if not binding is Dictionary or not _has_only(binding, ["node", "primitive", "texCoord"]):
				return "Interactive binding must be an object with known members."
			if not MaterialRules.index_valid(binding.get("node"), manifest.nodes.size()):
				return "Interactive binding references a nonexistent node."
			var node: Dictionary = manifest.nodes[int(binding.node)]
			if not node.has("mesh"):
				return "Interactive binding node has no mesh."
			var mesh: Dictionary = manifest.meshes[int(node.mesh)]
			if not MaterialRules.index_valid(binding.get("primitive"), mesh.primitives.size()):
				return "Interactive binding references a nonexistent primitive."
			if not MaterialRules.index_valid(binding.get("texCoord"), 2):
				return "Interactive binding texCoord must be 0 or 1."
			var primitive: Dictionary = mesh.primitives[int(binding.primitive)]
			if not primitive.has("material") or not MaterialRules.shader_is(materials[int(primitive.material)], "adm.surface.interactive", "1.0.0"):
				return "Interactive binding requires adm.surface.interactive@1.0.0."
			var attribute := "TEXCOORD_%d" % int(binding.texCoord)
			var attributes: Variant = primitive.get("attributes", {})
			if not attributes is Dictionary or not MaterialRules.index_valid(attributes.get(attribute), manifest.accessors.size()):
				return "Interactive binding requires " + attribute + "."
			var accessor: Dictionary = manifest.accessors[int(attributes[attribute])]
			if accessor.componentType != "F32" or accessor.type != "VEC2":
				return "Interactive binding UV accessor must be F32 VEC2."
			var key := "%d:%d" % [int(binding.node), int(binding.primitive)]
			if bound.has(key):
				return "Interactive primitive must not have duplicate bindings."
			bound[key] = true
	for node_index in range(manifest.nodes.size()):
		var node: Dictionary = manifest.nodes[node_index]
		if not node.has("mesh"):
			continue
		var primitives: Array = manifest.meshes[int(node.mesh)].primitives
		for primitive_index in range(primitives.size()):
			var primitive: Dictionary = primitives[primitive_index]
			if primitive.has("material") and MaterialRules.shader_is(materials[int(primitive.material)], "adm.surface.interactive", "1.0.0"):
				if not bound.has("%d:%d" % [node_index, primitive_index]):
					return "Interactive shader primitive is missing a surface binding."
	return ""
