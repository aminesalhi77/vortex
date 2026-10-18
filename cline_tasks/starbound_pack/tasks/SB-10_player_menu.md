# SB-10 — Player menu: character panel

**Goal:** the inventory sheet (Escape) shows your character like Starbound's inventory: a live animated portrait in your current gear, the equipment slots around it, and your stats.

## Read first
`scripts/ui/inventory_ui.gd` (layout comments at the top, `_build_equipment`), `scripts/entities/player_equipment.gd`, `scripts/entities/player_stats.gd` (`sources` for stat tooltips), `docs/skills/sandbox-ui-hud-inventory.md`.

## Steps
1. Replace the right-edge armor column with a **character panel** (same screen corner, UITheme `panel`):
   - a `CharacterSprite` copy of the player at 3× integer scale on an inset backdrop, playing idle; it mirrors the player's look, armor colours and headwear live (`equipment_changed`);
   - hovering a weapon anywhere in the inventory makes the portrait play that weapon's family animation once with the weapon in hand;
   - the four armor slots (head, body, legs, feet) placed around the portrait (head top-left, body left, legs bottom-left, feet bottom-right) with the existing ghost icons, click and right-click behaviour unchanged;
   - name, race and class under the portrait; a defense shield with the total (exists);
   - a stats block (Offense / Defense / Utility, from `PlayerStats`), each stat's tooltip listing its sources (`PlayerStats.sources`).
2. Keep every existing inventory behaviour (held stack, trash, crafting column, settings button, tooltips).
3. Panel open / close motion as the skill doc says (fade + 0.95 → 1 scale, 180 ms / 140 ms).
4. Probe additions to the existing UI probe: the panel exists when the sheet is open, the portrait's set and palette equal the player's, equipping a chest piece updates the portrait's palette row 14 in the same frame, slots keep their old behaviour.

## Done when
F5: Escape shows the animated character in gear with stats; equipping armor updates it instantly. ALL GREEN, boot clean.
