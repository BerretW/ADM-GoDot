# Canonical ADM fixture diagnostics (I1)

This runner checks the actual Godot reader against the fixture bytes from an immutable upstream ADM revision. Unlike the uploaded-assets showcase, the fixture provenance is explicit.

From the Godot project root (PowerShell example; adapt path separators for other shells):

```powershell
$adm = "../ADM"
$pin = git -C $adm rev-parse HEAD
python "$adm/adm-standard/tools/export_conformance_bundle.py" --out "$env:TEMP/adm-conformance.json"
godot --headless --path . --script res://tests/run_canonical_fixtures.gd -- "$env:TEMP/adm-conformance.json" "$adm/adm-standard/fixtures" $pin "$env:TEMP/godot-adm-evidence.json"
```

Check out the intended ADM commit before executing. The manifest is verified against the actual SHA-256 of every fixture. The report records both the fixture revision and the validator specification revision; a mismatched revision is explicitly reported and is not a claim of support for the newer standard. Use an existing destination directory for the report.

## Measured baseline

Godot **4.8.stable.official.6b1d9928d**, canonical fixture revision `73fd08e9850a5896d1f16f95bb4593e1420de986`, validator specification revision `0fe5ac81683584683a6d83b40bf779d6d219cde5`:

| Observation | Count |
|---|---:|
| Canonically valid, structural subset supported | 11 |
| Canonically valid, unsupported | 1 |
| Invalid or semantic-invalid, rejected | 5 |
| Invalid or semantic-invalid, unsupported (inconclusive) | 3 |
| Invalid or semantic-invalid, not detected | 12 |
| Unexpected rejection of a valid file | 0 |

All 32 hashes matched; seven known basic structural regression cases passed. These are diagnostic results, not a full conformance report. A successful process exit means the manifest integrity and named structural baseline passed, **not** that every asset is valid, supported or rendered. Negative files accepted by the current validation subset are explicit open gaps. The runner must not fabricate semantic outcomes from fixture labels.

Next: validate required interactive-surface fields, missing portable PBR data, and shader-mask semantic rules; then adopt an updated specification revision in a separate reviewed change. CI automation for the project's supported Godot version is a separate task.
