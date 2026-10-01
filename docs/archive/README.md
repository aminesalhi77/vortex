# Archived placeholder stubs (task 03)

These 32 scripts were **0 bytes** and referenced by nothing in `scripts/`,
`scenes/`, `tests/` or `project.godot` — they only made it look like systems
(enemies, combat, NPCs, save/load, chunks, tilesets...) already existed.

They were moved here instead of deleted so the original scaffold is recoverable.

- Nothing in the game loads these files.
- `docs/archive/.gdignore` stops Godot from importing or parsing them.
- Later tasks that need one of these systems should write it fresh in
  `scripts/<area>/` — do not restore a stub.
- When re-creating one, also drop the `.gd.uid` sidecar; it is stale.

Archived on: task 03 — `chore: remove leftovers and empty stubs, make docs match the code`