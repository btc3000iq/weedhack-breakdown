# Revision history

Notable revisions to the WeedHack analysis repository.

## v1.2.0 - 2026-12-25

- Renamed the repository to `weedhack-breakdown`.
- Updated the README title, citation metadata, and repository links for the new name.
- No change to the underlying analysis.

## v1.1.0 - 2026-12-25

- Rewrote the dossier and reorganised the tree into `stage1/`, `stage2/`, `artifacts/`, `tooling/`, and `docs/`.
- Added the revision link, MIT licence, and `CITATION.cff`.
- Documentation cleanup.

## v1.0.0 - 2026-12-25

- Complete WeedHack release with decompiled Stage 1 and Stage 2 trees plus archived sample JARs.

## v0.5.0 - 2026-12-25

- Expanded the reverse engineering write-up in `README.md`.
- Documented the telemetry helper and obfuscated control flow.

## v0.4.0 - 2026-12-25

- Added the full helper string mappings in `docs/string-mappings.md`.
- Expanded indicators and behaviour notes for persistence and data collection.

## v0.3.0 - 2026-12-25

- Added Stage 2 analysis under `stage2/recovered/`: `JNICLoader` native DLL extraction and LZMA decompression notes.

## v0.2.0 - 2026-12-25

- Added the Stage 1 decoder under `tooling/decoder/` and string deobfuscation notes.
- Reconstructed the Stage 1 Fabric mod source layout.

## v0.1.0 - 2026-12-25

- Initial triage of the two-stage Minecraft mod payload, its fake mod distribution, and loader behaviour.
