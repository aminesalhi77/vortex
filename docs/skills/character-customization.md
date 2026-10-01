Use when building character creation and appearance: body, skin, hair, eyes, clothes, color tinting, palette swaps, helmets, vanity, dyes, loadouts, character sheet.

122 lines · 6,931 characters
View source
Character Customization
Relies on the layered character system in sandbox-visual-style-animation (every layer shares the same frame grid and anchors) and the UI rules in sandbox-ui-hud-inventory.

Golden rules
Appearance is data, not images. Save ids and colors, never generated textures.
Every layer uses the body's frame grid and anchors, so any hairstyle or armor works in every animation automatically.
Stats come from equipment; looks can come from vanity. Gameplay and appearance stay separate.
Every option works with every other option (all hair under all helmet types, all skin tones with all clothes). Verify with an automatic contact sheet (see Tests).
Appearance data model
```json

{
  "version": 1,
  "name": "Aria", "class": "mage", "bodyType": 0,
  "skinColor": "#c68642",
  "eyeStyle": 2, "eyeColor": "#3a6ea5",
  "hairStyle": 14, "hairColor": "#7a3b1d", "hairColor2": null,
  "facialHair": 0,
  "clothingStyle": 1,
  "shirtColor": "#4a7bd0", "undershirtColor": "#e0e0e0",
  "pantsColor": "#3b3b52", "shoesColor": "#5a3a22"
}
Versioned. Missing fields get defaults on load, so old saves never break.

What to offer
| Category | Options | Technique | |---|---|---| | Body type | 2 max (each extra body type multiplies ALL armor art) | separate base sheets, same frames and anchors | | Skin | 12-20 swatches from very light to very dark + free picker | palette swap or tint | | Eyes | 4-8 styles + iris color | small layer, iris recolored | | Hair | 30-60+ styles, any color, optional two-tone | one sheet per style, recolored | | Facial hair | several styles | layer, defaults to hair color | | Clothing | 4-10 starter outfits, each piece colored separately | shirt, undershirt, pants, shoes layers | | Class | starter outfit per class shown in creation | outfit preset per class | | Name | 1-20 characters, trimmed, unicode letters allowed | optional word filter |

Coloring techniques
A) Multiply tint: draw the layer in grayscale and multiply by the chosen color. Easy, but dark colors get muddy and highlights disappear.

B) Palette swap (recommended for pixel art): each pixel stores a shade index (e.g. in the red channel: 0-4). A shader reads the actual color from a palette texture (one row per palette). Generate the ramp from the single color the player picked:

ramp(baseColor, n = 5):
    h, s, l = toHSL(baseColor)
    mid = (n - 1) / 2
    for i in 0..n-1:
        k = (i - mid) / mid                          // -1 darkest .. +1 lightest
        hue = k < 0 ? rotateToward(h, BLUE, -k * HUE_SHIFT)
                    : rotateToward(h, YELLOW, k * HUE_SHIFT)   // HUE_SHIFT ~ 8-15 degrees
        sat = s * (1 - abs(k) * 0.15)
        lum = clamp(l + k * 0.18, 0.04, 0.96)
        shades[i] = fromHSL(hue, sat, lum)
Shadows shift cool, highlights shift warm: the result looks hand-painted even with player-chosen colors.

Batching: pass the palette row per sprite through vertex color or instance data so characters with different colors still draw in one batch.

Helmets, armor and hair
Each helmet has hairMode: full (draw hair normally), partial (draw a short 'hat hair' version), hidden (no hair).
For partial, map every hairstyle to one of 3-4 hat-hair shapes instead of drawing a hat version of every style.
Body armor replaces the shirt layers and includes sleeve sprites for the front and back arm. Leg armor replaces pants and shoes (unless flagged otherwise).
Vanity, dyes and loadouts
Vanity slots: each armor and accessory slot has an optional vanity slot. The renderer draws the vanity item if present, else the real item. Stats always come from the functional slot. Accessories have a visibility toggle (eye icon).
Dyes: one dye slot per equipment piece. A dye is a shader effect: flat recolor through the palette system, gradient, animated shimmer, or glow. Stored as a dye id per slot.
Hair dyes: hair color can be a function evaluated each frame (by life %, time of day, biome, speed...). Fun, cheap, and very Terraria-like.
Loadouts: 2-3 saved equipment sets (armor, accessories, vanity, dyes), switched instantly outside combat or with a short cooldown. The inventory is shared.
Character creation flow
Class (skip for the soft-class model): big cards with icon, role, difficulty rating, 3 signature abilities, playstyle text.
Appearance: large animated preview in the center (idle; buttons to preview walk, attack and a class ability; turn left/right). Side tabs: Body, Hair, Eyes, Clothes. Color picker = swatches + hue/saturation/lightness sliders + hex field + copy/paste color.
Randomize: all, or per tab. Lock toggles keep chosen parts. Undo returns the previous look.
Name and difficulty, then a summary and Create.
Going back never loses choices. Fully usable with a controller.
Preview backdrop switch (light/dark) so players check contrast.
Random generator (pleasant, not chaotic)
Skin from the swatch list. Hair color: 80% natural palette, 20% fantasy colors.
Clothes: choose a color scheme (complementary or analogous) from one random base hue.
Enforce contrast: shirt and pants lightness differ by at least 0.15.
Seeded rng, and remember history so Undo works.
Changing looks after creation
A stylist NPC changes hairstyle and color for coins and sells unlockable styles.
A furniture piece or item (e.g. a mirror) reopens body and clothes customization.
Unlockable cosmetics are excellent rewards with zero balance risk: hairstyles found or bought, vanity sets from bosses and events, craftable dyes.
Character sheet screen
Live portrait, name, class, level (if progression is used).
Stats grouped: Offense (damage, crit, attack speed per class), Defense (max life, defense, damage reduction, regen), Utility (move speed, mining speed, reach, luck), Class (rage, focus, mana, minion and sentry slots).
Hovering a stat shows its sources: 'Defense 42: armor 30, accessories 8, buffs 4'. The stats pipeline must record contributions by source to allow this.
Rendering performance
A few players: draw 10-15 layers per character per frame, it is fine.
Many characters (multiplayer, many town NPCs using the system): compose all layers into one cached sprite sheet when appearance or equipment changes; draw the cache; invalidate on change.
Save
Player file: appearance block, class, loadouts, vanity, dye slots, unlocked cosmetics. Version field on every block.

Tests
Contact sheet generator: render every hairstyle x every helmet hairMode x every body type across all animation frames into one PNG. Inspect for misalignment.
Loading an old save with missing fields gives defaults, never a crash.
Randomizer: generate 1000 characters, check the contrast rules automatically.
Vanity: stats are identical with and without vanity items equipped.
