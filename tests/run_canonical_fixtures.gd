extends SceneTree

const Validator = preload("res://scripts/adm_validator.gd")
# Pinned diagnostic baseline. Valid subset is not a full runtime conformance claim.
const BASELINE := {
	"invalid/bad_chunk_offset.adm": "invalid",
	"invalid/bad_dependency_cycle.adm": "invalid",
	"invalid/bad_file_size.adm": "invalid",
	"invalid/bad_hash.adm": "invalid",
	"invalid/bad_header_size.adm": "invalid",
	"invalid/bad_interactive_bad_material.adm": "invalid",
	"invalid/bad_interactive_duplicate_id.adm": "invalid",
	"invalid/bad_interactive_extension_version.adm": "invalid",
	"invalid/bad_interactive_missing_fallback.adm": "invalid",
	"invalid/bad_interactive_missing_uv.adm": "invalid",
	"invalid/bad_interactive_node.adm": "invalid",
	"invalid/bad_interactive_parameter.adm": "invalid",
	"invalid/bad_interactive_primitive.adm": "invalid",
	"invalid/bad_interactive_required_unknown.adm": "unsupported",
	"invalid/bad_interactive_shader_version.adm": "invalid",
	"invalid/bad_interactive_uv_set.adm": "invalid",
	"invalid/bad_missing_pbr.adm": "invalid",
	"profiles/shader_masks_v2.adm": "unsupported",
	"profiles/vehicle_car_minimal.adm": "supported",
	"profiles/vehicle_front_wheel_spin.adm_anim": "supported",
	"profiles/weapon_firearm_minimal.adm": "supported",
	"profiles/weapon_magazine_attachment.adm": "supported",
	"profiles/weapon_visual_bolt_shift.adm_anim": "supported",
	"semantic_invalid/shader_masks_v2_color_out_of_range.adm": "invalid",
	"semantic_invalid/shader_masks_v2_missing_required_extension.adm": "invalid",
	"semantic_invalid/shader_masks_v2_strength_out_of_range.adm": "invalid",
	"valid/catalog-only.adm_anim": "supported",
	"valid/interactive_terminal.adm": "supported",
	"valid/shader_layered.adm": "supported",
	"valid/shader_parameter_tracks.adm_anim": "supported",
	"valid/triangle.adm": "supported",
	"valid/triangle_split.adm": "supported",
}


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4:
		_fail("Usage after --: <bundle manifest> <fixtures directory> <ADM commit> <report path>")
		return
	var manifest_path := args[0]
	var fixture_dir := args[1]
	var fixture_revision := args[2]
	var report_path := args[3]
	var revision_pattern := RegEx.new()
	if revision_pattern.compile("^[0-9a-f]{40}$") != OK or revision_pattern.search(fixture_revision) == null:
		_fail("Fixture revision must be a full Git commit SHA.")
		return
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not manifest is Dictionary or manifest.get("admVersion") != "1.0" or manifest.get("schemaVersion") != "1.0.0" or not manifest.get("fixtures") is Array:
		_fail("Invalid ADM conformance bundle manifest.")
		return
	var fixtures: Array = manifest.fixtures
	if fixtures.is_empty() or manifest.get("summary", {}).get("totalFixtures") != fixtures.size():
		_fail("Manifest fixture count does not match entries.")
		return
	var results: Array = []
	var seen := {}
	var gates_passed := true
	var counts := {"supported_subset": 0, "unsupported": 0, "rejected_negative": 0, "unexpected_rejection": 0, "negative_not_detected": 0}
	for entry in fixtures:
		if not entry is Dictionary or not entry.get("path") is String or not entry.get("sha256") is String:
			_fail("Malformed fixture entry.")
			return
		var rel: String = entry.path
		if rel.is_absolute_path() or rel.contains("\\") or rel.contains(":") or rel.split("/").size() != 2 or ".." in rel.split("/") or rel in seen:
			_fail("Invalid or repeated fixture path: " + rel)
			return
		var canonical_expected: String = entry.get("expected", "")
		if canonical_expected not in ["valid", "invalid", "semantic_invalid"]:
			_fail("Invalid canonical fixture classification: " + rel)
			return
		var full_path := fixture_dir.path_join(rel)
		var inspected: Dictionary = Validator.inspect_path(full_path)
		if inspected.assetSha256 != entry.sha256:
			_fail("Fixture SHA-256 mismatch or unreadable file: " + rel)
			return
		seen[rel] = true
		var status: String = inspected.status
		var outcome := ""
		match status:
			"supported":
				outcome = "supported_subset" if canonical_expected == "valid" else "negative_not_detected"
			"invalid":
				outcome = "unexpected_rejection" if canonical_expected == "valid" else "rejected_negative"
			"unsupported":
				outcome = "unsupported"
			_:
				_fail("Unexpected validator status: " + status)
				return
		counts[outcome] += 1
		var gate: Variant = BASELINE.get(rel)
		if (gate != null and gate != status) or outcome in ["negative_not_detected", "unexpected_rejection"]:
			gates_passed = false
		results.append({
			"path": rel, "sha256": inspected.assetSha256, "canonicalExpected": canonical_expected,
			"validatorStatus": status, "runtimeStatus": inspected.runtimeStatus,
			"observation": outcome, "expectedSubsetStatus": gate,
			"diagnostics": inspected.diagnostics, "unsupported": inspected.unsupported,
			"capabilities": inspected.capabilities,
		})
	for path in BASELINE:
		if not seen.has(path):
			_fail("Required regression fixture missing: " + path)
			return
	var report := {
		"reportType": "ADM canonical fixtures: diagnostic subset (not conformance certification)",
		"fixtureRevision": fixture_revision,
		"fixtureManifestSha256": FileAccess.get_sha256(manifest_path),
		"validatorSpecificationRevision": Validator.SPEC_SHA,
		"specificationRevisionMatchesFixtures": fixture_revision == Validator.SPEC_SHA,
		"engineVersion": Engine.get_version_info().string,
		"summary": counts, "totalFixtures": results.size(), "regressionBaselinePassed": gates_passed,
		"results": results,
	}
	var output := FileAccess.open(report_path, FileAccess.WRITE)
	if output == null:
		_fail("Cannot write report: " + report_path)
		return
	output.store_string(JSON.stringify(report, "\t") + "\n")
	output.close()
	print("Godot diagnostic fixture coverage: ", JSON.stringify(counts))
	quit(0 if gates_passed else 1)
