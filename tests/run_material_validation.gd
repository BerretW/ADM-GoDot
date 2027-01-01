extends SceneTree
const MaterialRules = preload("res://scripts/validation/adm_material_validation.gd")
const InteractiveRules = preload("res://scripts/validation/adm_interactive_validation.gd")


func _initialize() -> void:
	call_deferred("_run")


func _document() -> Dictionary:
	return {
		"materials": [{
			"shader": {"id": "adm.surface.interactive", "version": "1.0.0"},
			"baseColorFactor": [1, 1, 1, 1], "emissiveFactor": [0, 0, 0],
			"roughnessFactor": 1, "metallicFactor": 0, "alphaMode": "OPAQUE",
			"shaderParameters": {"brightness": 16, "emissive_strength": 0, "enabled": true},
		}],
		"nodes": [{"mesh": 0}, {"mesh": 0}],
		"meshes": [{"primitives": [{"material": 0, "attributes": {"TEXCOORD_0": 0}}]}],
		"accessors": [{"componentType": "F32", "type": "VEC2"}],
		"extensionsUsed": ["ADM_interactive_surfaces_v1"],
		"extensions": {"ADM_interactive_surfaces_v1": {"version": "1.0.0", "surfaces": [
			{"surfaceId": "screen", "aspectRatio": 1000, "bindings": [
				{"node": 0, "primitive": 0, "texCoord": 0}, {"node": 1, "primitive": 0, "texCoord": 0}
			]}
		]}}
	}


func _check(doc: Dictionary, expected_valid: bool, label: String) -> bool:
	var error := MaterialRules.validate(doc)
	if error.is_empty():
		error = InteractiveRules.validate(doc)
	if error.is_empty() == expected_valid:
		return true
	push_error(label + ": unexpected validation result: " + error)
	return false


func _run() -> void:
	var doc := _document()
	var results: Array[bool] = []
	results.append(_check(doc, true, "inclusive parameter/ratio bounds and shared mesh/multi-binding"))
	doc = _document()
	doc.materials[0].shaderParameters.enabled = 1
	results.append(_check(doc, false, "boolean must not be number"))
	doc = _document()
	doc.materials[0].shaderParameters.brightness = -0.01
	results.append(_check(doc, false, "brightness lower bound"))
	doc = _document()
	doc.materials[0].shaderParameters["future_parameter"] = 1
	results.append(_check(doc, false, "unknown exact profile parameter"))
	doc = _document()
	doc.materials[0].baseColorFactor[0] = 1.01
	results.append(_check(doc, false, "portable base color range"))
	doc = _document()
	doc.extensions.ADM_interactive_surfaces_v1.surfaces[0].aspectRatio = 1e-50
	results.append(_check(doc, false, "positive aspect ratio must survive F32"))
	doc = _document()
	doc.extensions.ADM_interactive_surfaces_v1.surfaces[0].bindings[1].node = 0
	results.append(_check(doc, false, "duplicate node/primitive binding"))
	doc = _document()
	doc.extensions.ADM_interactive_surfaces_v1.surfaces[0].bindings.pop_back()
	results.append(_check(doc, false, "unbound second node sharing mesh"))
	doc = _document()
	doc.accessors[0].type = "VEC3"
	results.append(_check(doc, false, "UV accessor shape"))
	doc = _document()
	doc.extensions.ADM_interactive_surfaces_v1.surfaces[0].surfaceId = "Uppercase"
	results.append(_check(doc, false, "invalid surface identity"))
	doc = _document()
	doc.materials[0] = {"shader": {"id": "adm.surface.interactive", "version": "2.0.0"},
		"baseColorFactor": [1, 1, 1, 1], "emissiveFactor": [0, 0, 0],
		"metallicFactor": 0, "roughnessFactor": 1, "alphaMode": "OPAQUE"}
	doc.extensions = {}
	doc.extensionsUsed = []
	results.append(_check(doc, true, "unbound unknown optional shader with portable fallback"))
	doc = _document()
	doc.materials[0] = {}
	doc.extensions = {}
	doc.extensionsUsed = []
	results.append(_check(doc, true, "ordinary core PBR permits defaults"))
	var passed := results.count(true)
	print("Material rule regressions: %d/%d" % [passed, results.size()])
	quit(0 if passed == results.size() else 1)
