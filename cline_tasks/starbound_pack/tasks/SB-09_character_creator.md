# SB-09 — Character creator v4

**Goal:** a creation screen that sells the game: a big animated character in the centre, race cards with lore, and simple, visual choices for outfit, hair, beard and colours.

## Read first
`docs/skills/character-customization.md`, `docs/skills/sandbox-ui-hud-inventory.md`, `docs/skills/sandbox-juice-vfx-transitions.md` (UI motion), `scripts/ui/character_select.gd` (keep its flow, Back / Create, name, class cards, ambience, undo/redo), `scripts/ui/ui_theme.gd`, task SB-08 data.

## Layout (1280×720 virtual canvas, anchors as today)
- **Left: Race.** 6 race cards (portrait = that race's idle frame 0 at 2×), name and tagline; selecting opens lore + trait cards (green +, red −) exactly as today; Male / Female toggle.
- **Centre: Preview.** `CharacterSprite` at an integer scale (the largest of 3, 4, 5 that fits), on the backdrop switch (Surface / Cave / Dark). Buttons: Idle, Walk, Run, Jump, Attack (plays the class weapon's family animation with that weapon drawn at the grip, via SB-06's helper). Turn left / right. The true-size inset stays.
- **Right: Look tabs** `Outfit`, `Hair`, `Face`, `Colours`:
  - Outfit: a thumbnail grid of installed outfits for this race × gender (thumbnail = torso crop of idle frame 0).
  - Hair: thumbnail grid of hair parts on this race's head, plus Bald; hair colour swatches below (with "Original").
  - Face: beard thumbnails (if the race has beards), beard colour ("Match hair" default), eye colour swatches.
  - Colours: rows for Skin, Main, Trim, Trousers, Leather, Metal, Race feature (only races with a feature material). Every row starts with an "Original" swatch.
- **Bottom bar:** name (with race-flavoured dice), class cards, Randomize (dice), Undo, Redo, Back, Create.
- Every state from UITheme frames; no `StyleBoxFlat`.

## Feel
- Selecting a race: the preview plays a 0.15 s white flash (shader `flash`) and the new race's idle; a short voice sample (PlayerVoice) as today.
- Hover on thumbnails: 1 px lift + tick sound; select: easeOutBack pop.
- Randomize: the preview briefly cycles 4 random looks (60 ms each) before landing on the result.

## Steps
1. Rebuild the customise column and the preview on `CharacterSprite`; keep the screen's outer flow, signals and `GameSession` contract.
2. Thumbnails: render with a `SubViewport` (one per grid, reused) or crop the colourised idle frame on the CPU (index map → palette lookup; cache per look key).
3. Remove the old type categories from the UI (they are legacy data now).
4. Probe `tests/creation_v4_probe.gd`: no overlapping controls at 1280×720, 1680×720 and 1280×800; every tab's option count equals the installed data for the selected race × gender; race switch keeps colours that exist for the new race and resets race-only ones; Create writes a valid v4 block; Back from world creation keeps every choice; undo / redo; keyboard / controller focus chain reaches every control.

## Done when
F5: New → Character → World → game, and the character in the world matches the preview. Probe green, ALL GREEN, boot clean.
