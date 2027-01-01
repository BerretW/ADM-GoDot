extends RefCounted
## Validate vertex-control declaration and available normalized color payloads.
const Rules = preload("res://scripts/validation/adm_material_validation.gd")
const EXTENSION := "ADM_vertex_control_v1"


static func validate(manifest: Dictionary, chunks: Dictionary, bytes: PackedByteArray) -> String:
	var used: Array = manifest.get("extensionsUsed", [])
	var required: Array = manifest.get("extensionsRequired", [])
	if EXTENSION in used and EXTENSION not in required:
		return EXTENSION + " must be declared required."
	var checked := {}
	for mesh in manifest.meshes:
		for primitive in mesh.primitives:
			var attrs: Variant = primitive.get("attributes", {})
			if not attrs is Dictionary:
				return "Mesh primitive attributes must be an object."
			if attrs.has("COLOR_1") and EXTENSION not in required:
				return "COLOR_1 requires " + EXTENSION + "."
			if EXTENSION not in required:
				continue
			for name in ["COLOR_0", "COLOR_1"]:
				if not attrs.has(name):
					continue
				if not Rules.index_valid(attrs[name], manifest.accessors.size()):
					return name + " references a nonexistent accessor."
				var index := int(attrs[name])
				if checked.has(index):
					continue
				checked[index] = true
				var accessor: Dictionary = manifest.accessors[index]
				if accessor.type != "VEC4":
					return name + " must use VEC4."
				if accessor.componentType == "U8" and accessor.get("normalized", false):
					continue
				if accessor.componentType != "F32" or accessor.get("normalized", false):
					return name + " must use F32 or normalized U8."
				var view: Dictionary = manifest.bufferViews[int(accessor.bufferView)]
				var chunk: Dictionary = chunks[int(view.chunkId)]
				# The structural pass has already bounded the accessor. Unavailable
				# codecs/dependencies remain unsupported, never read as raw payload.
				if chunk.codec != 0 or not chunk.dependencies_available:
					continue
				var start: int = chunk.file_offset + int(view.byteOffset) + int(accessor.get("byteOffset", 0))
				for i in range(int(accessor.count) * 4):
					if not Rules.number_in_range(bytes.decode_float(start + i * 4), 0.0, 1.0):
						return name + " contains a control value outside [0,1]."
	return ""
