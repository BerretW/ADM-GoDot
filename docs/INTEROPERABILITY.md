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

## Measured baseline and automated CI

Godot **4.8.stable.official.6b1d9928d**, canonical fixture and target validator revision
`81ed56e1fa10ba9ace7d86f335c47847292d47ba`:

| Observation | Before | Current |
|---|---:|---:|
| Canonically valid, structural subset supported | 11 | 11 |
| Canonically valid, unsupported | 1 | 1 |
| Invalid or semantic-invalid, rejected | 5 | 19 |
| Invalid or semantic-invalid, unsupported (inconclusive) | 3 | 1 |
| Invalid or semantic-invalid, not detected | 12 | 0 |
| Unexpected rejection of a valid file | 0 | 0 |

All 32 hashes and named diagnostic status regression gates passed; existing synthetic structural checks passed 29/29 and new focused material rules passed 12/12. The unknown required extension remains unsupported; the valid vertex-control shader remains unsupported in the runtime. Neither is counted as a semantic pass. The validator now checks mandatory portable PBR fields, exact interactive shader parameters and binding schema, and selected vertex control declarations, bounds and available normalized color payloads. Runtime rendering, complete shader registry validation, and other features remain outside this subset.

The Godot validation workflow downloads an official Godot 4.8 binary and verifies its SHA-256 before use. It checks out the pinned ADM commit separately; publishes the bundle manifest and actual diagnostic reports; fails if any baseline regresses, a canonically invalid file is classified supported, or a canonically valid file is rejected. A successful CI is still not full semantic/render conformance.
