extends RefCounted
## Portable material fallback and two exact shader parameter contracts.
## Validation does not advertise renderer capability.


static func index_valid(value: Variant, size: int) -> bool:
	return number_in_range(value, 0.0, float(size - 1)) and floor(value) == value


static func number_in_range(value: Variant, minimum: float, maximum: float) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(value) and value >= minimum and value <= maximum


static func vector_in_range(value: Variant, size: int, maximum: float) -> bool:
	if not value is Array or value.size() != size:
		return false
	for component in value:
		if not number_in_range(component, 0.0, maximum):
			return false
	return true


static func shader_is(material: Dictionary, id: String, version: String) -> bool:
	var shader: Variant = material.get("shader", {"id": "adm.pbr.metallic_roughness", "version": "1.0.0"})
	return shader is Dictionary and shader.get("id") == id and shader.get("version") == version


static func validate(manifest: Dictionary) -> String:
	var materials: Array = manifest.get("materials", [])
	for i in range(materials.size()):
		var material: Variant = materials[i]
		var prefix := "materials[%d]" % i
		if not material is Dictionary:
			return prefix + " must be an object."
		if material.has("shader"):
			var shader: Variant = material.shader
			if not shader is Dictionary or not shader.get("id") is String or not shader.get("version") is String:
				return prefix + ".shader must have an ID and exact version."
		if not shader_is(material, "adm.pbr.metallic_roughness", "1.0.0"):
			for key in ["baseColorFactor", "metallicFactor", "roughnessFactor", "emissiveFactor", "alphaMode"]:
				if not material.has(key):
					return "ADM_ERR_MISSING_PBR_FALLBACK: %s.%s" % [prefix, key]
		for key in ["metallicFactor", "roughnessFactor", "alphaCutoff"]:
			if material.has(key) and not number_in_range(material[key], 0.0, 1.0):
				return prefix + "." + key + " must be finite in [0,1]."
		if material.has("baseColorFactor") and not vector_in_range(material.baseColorFactor, 4, 1.0):
			return prefix + ".baseColorFactor must have four components in [0,1]."
		if material.has("emissiveFactor") and not vector_in_range(material.emissiveFactor, 3, INF):
			return prefix + ".emissiveFactor must have three finite nonnegative components."
		if material.has("alphaMode") and material.alphaMode not in ["OPAQUE", "MASK", "BLEND"]:
			return prefix + ".alphaMode is invalid."
		var params: Variant = material.get("shaderParameters", {})
		if not params is Dictionary:
			return prefix + ".shaderParameters must be an object."
		if shader_is(material, "adm.surface.interactive", "1.0.0"):
			for key in params:
				if key in ["brightness", "emissive_strength"]:
					if not number_in_range(params[key], 0.0, 16.0):
						return prefix + "." + key + " must be finite in [0,16]."
				elif key in ["enabled", "unlit"]:
					if typeof(params[key]) != TYPE_BOOL:
						return prefix + "." + key + " must be boolean."
				else:
					return prefix + ": unknown interactive shader parameter " + str(key)
		if shader_is(material, "adm.pbr.metallic_roughness", "2.0.0"):
			if "ADM_vertex_control_v1" not in manifest.get("extensionsRequired", []):
				return prefix + ": shader version 2.0.0 requires ADM_vertex_control_v1."
			for key in ["color1_r_strength", "color1_g_strength", "color1_b_strength", "color1_a_strength"]:
				if params.has(key) and not number_in_range(params[key], 0.0, 1.0):
					return prefix + "." + key + " must be finite in [0,1]."
	for mesh in manifest.meshes:
		for primitive in mesh.primitives:
			if not primitive is Dictionary:
				return "Mesh primitive must be an object."
			if primitive.has("material") and not index_valid(primitive.material, materials.size()):
				return "Mesh primitive references a nonexistent material."
	return ""
