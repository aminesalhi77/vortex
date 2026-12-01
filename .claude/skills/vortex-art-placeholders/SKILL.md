---
name: vortex-art-placeholders
description: >
  How to add placeholder art to Vortex when code needs a sprite, pose frame, tree piece or icon
  that the artist has not made yet: naming, style, where files go, and the replacement list.
  Also covers attack poses and combat feel wiring. Use whenever a Vortex change needs new art.
---

# Placeholder art in Vortex

The goal is working code now and an obvious, complete list for the artist later.

## Rules
- **Name it so nobody can miss it:** `<thing>_PLACEHOLDER.png`, e.g.
  `bow_draw_PLACEHOLDER.png`, `tree_oak_branch_l_PLACEHOLDER.png`.
- **Match the real format exactly:** same pixel size, frame count, anchor/pivot, sheet layout and
  folder as the final asset will use, so replacing the file needs no code change.
- **Match the style:** 16x16 tile grid, 1 px `#1a1a2e` outline on sprites (not between tiles),
  nearest-neighbour filter, palette from neighbouring assets. Generate with a small script
  (Python + Pillow, or GDScript `Image`) saved under `tools/` so it can be re-run; never hand-edit.
- Item icons come from `cline_tasks/art_tools/` (see `.clinerules`); UI uses `UITheme`.
- Keep a list in `docs/ART_TODO.md`: file path, size/frames, what it should show, which code uses it.
  Add to it in the same commit as the placeholder.

## Character attack poses (HANDOFF P7)
- The rig is `PlayerBody` (`scripts/entities/player_body.gd`); `force_action` plays a pose;
  `hand_in_player()` gives the hand position for the held weapon.
- Map weapon rig kinds to actions through `data/character_rig.json` `action_from_rig_kind`.
- Missing poses to create as placeholders: bow draw/hold/release, whip windup/crack,
  slam overhead, summon raise. Use the existing swing/thrust/aim/cast frames as the base.
- Read `docs/skills/character-art-hd.md` before touching character art.

## Combat feel
- Use gamedev skill `game-feel`: hit-stop 0.04–0.06 s normal hits, 0.10–0.15 s crits; camera
  trauma shake decaying on real time (not scaled game time, or hit-stop freezes it).
- Swing and jump sounds are muted on purpose: **ask the user** before re-enabling them.
