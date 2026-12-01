Use when defining how a 2D sandbox game looks: pixel art rules, palettes, readability, tile and sprite sheets, layered character animation, enemies, backgrounds, sky, glowmasks.

146 lines · 8,495 characters
View source
Visual Style, Sprites and Animation
Rendering technique (batching, lighting, autotile code) is in tile-rendering-lighting. Motion and feedback effects are in sandbox-juice-vfx-transitions. This skill defines how things LOOK and how sprites ANIMATE.

Pixel art technical rules
One pixel density. Every game sprite uses the same pixel size on screen. Never mix a 16 px style with a 32 px style, and never scale sprites by non-integer factors. (Rotation for swings and projectiles is accepted in this genre.)
One light direction for all sprites (top-left or top). Shading must agree everywhere.
Color ramps: 3-6 shades per material. Hue-shift the ramp: shadows move toward cool colors (blue/purple), highlights toward warm (yellow). Avoid pure black for shading and avoid 'pillow shading' (dark all around the edges).
Outlines: 1 px dark outline (ramp color, not pure black) on characters, enemies and items so they separate from tiles. Tiles get a darker edge only on sides exposed to air (handled by autotile frames).
Nearest filtering, no blur, no mipmaps on pixel art textures.
Readability hierarchy (most to least contrast)
Player
Enemies and hostile projectiles
Interactables (chests, doors, ores, dropped items)
Foreground tiles
Background walls (darker and less saturated than tiles, about 50-60% brightness)
Parallax backgrounds (lowest contrast, tinted toward sky color)
Grayscale test: screenshot, turn it gray. You must still tell apart player, enemies, tiles and walls. If not, fix values (brightness), not hues.

Hostile projectiles use a consistent 'danger' look (e.g. glowing red/purple core). Friendly projectiles use class colors. Players must identify danger in 0.2 seconds.

Reference sizes (16 px tiles)
| Thing | Size | |---|---| | Tile | 16x16, sheet frames on an 18 px stride (16 + 2 px gap) to avoid bleeding | | Player hitbox | about 20x42 px (a bit over 1 tile wide, under 3 tall) | | Player frame | about 40x56 px (room for arms, hair, held items) | | Small enemy | 16-32 px | | Big enemy | 48-96 px | | Boss | 100-300+ px, or multi-part | | Item icon | fits within 32x32 in the inventory |

Tile art
Each tile type has a sheet: all autotile frames (16 for cardinal mode, 47 for blob mode) times 3 random variants.
The texture must tile seamlessly; avoid a strong single feature (one big rock) that shows visible repetition.
Blending frames between materials (dirt edge into stone) so the world reads as natural layers, not squares.
Ores: base stone texture + colored ore specks, so they read as 'stone with something inside'.
Walls use the same material ramps, darker and flatter.
Furniture and multi-tile objects: drawn on the tile grid, origin at bottom-left, with anchor info in data.
Layered character (the most important sprite system)
The player is drawn as separate layers that all use the same frame grid and frame size. Frame N of every layer is drawn at the same position, so any armor or hair automatically lines up in every animation.

Draw order (back to front):

Back accessories (wings, cape back part)
Back arm (+ back armor sleeve)
Legs (skin, pants, then leg armor)
Body (skin, shirt, then body armor)
Head (skin, eyes, then hair)
Helmet (can hide hair fully, partly, or not at all: flag in data)
Held item (for some use styles drawn behind the front arm)
Front arm (+ front armor sleeve)
Front accessories (shields, capes front part)
Frame convention (Terraria-like template, one column per layer sheet):

| Frames | Use | |---|---| | 0 | idle | | 1-4 | item use / swing arm poses (up, up-forward, forward, down) | | 5 | jump / fall | | 6-19 | walk cycle (14 frames) |

Walk frames advance by distance traveled, not by time: walkCounter += abs(vx); if walkCounter > STEP: frame++. Feet never slide on the ground.
Per-frame anchor points in data: hand position, head position, back position. Held items and accessories attach to these anchors.
Facing: flip the whole character horizontally. Asymmetric details (a sword on one side) must be designed to survive flipping.
Customization: draw skin, hair, eyes and clothes as grayscale layers and tint them at runtime, or use a palette-swap shader with a lookup texture. Armor dyes use the same technique.
Held items
Each item has holdOffset and rotationOrigin (the grip pixel).
Swing: rotate from about -120 to +60 degrees relative to facing over useAnimation with an ease-out curve; arm frame follows the angle (frames 1-4). The melee hitbox follows the rotated blade.
Aimed items (guns, bows, staves): rotate toward the cursor; pick the arm frame from the aim angle; flip the item vertically when aiming left; small recoil offset after each shot.
Thrust: move the item forward along the aim direction and back.
Enemy and NPC animation
Animations are tied to AI state (idle, move, attack, hurt, death), defined in data:
```json

{ "sheet": "npc/slime.png", "frameW": 32, "frameH": 24,
  "anims": {
    "idle":   { "frames": [0, 1], "fps": 4, "loop": true },
    "crouch": { "frames": [2], "fps": 1 },
    "jump":   { "frames": [3], "fps": 1 }
  } }
Game logic runs at 60 fps; pixel animation usually runs at 8-15 fps with held frames.
Walkers: frame speed proportional to horizontal speed. Flyers: constant loop, slight bob.
Town NPCs reuse the layered character system or have simple sheets with idle, walk, talk and sit frames.
Animation principles for pixel art
Anticipation: a short wind-up before big actions (slime squashes before jumping, boss pose before a dash).
Squash and stretch: soft things (slimes, jelly) squash on landing and stretch while jumping.
Follow-through / secondary motion: hair, capes, tails keep moving 1-2 frames after the body stops.
Idle life: 1 px breathing bob or a blink every few seconds; nothing should look frozen.
Holds: a few strong poses held longer read better than many blurry in-betweens.
Emissive parts (glowmasks)
Sprites are darkened by the light map. Parts that should glow in the dark (eyes, lava, magic crystals, neon armor) go in a separate glowmask sprite drawn after lighting (or excluded from it). Any tile or entity can have one.

Items
The inventory icon is usually the same art as the held sprite.
Dropped items bob gently; rare items get a slow sparkle or glow in their rarity color.
Weapon silhouettes must be recognizable at icon size: bold shape first, detail second.
Backgrounds, sky and atmosphere
3-4 parallax layers per surface biome: far (mountains, very low contrast, tinted by sky), middle (hills), near (trees, structures). Underground: cave wall backdrops that change with depth layer.
Atmospheric perspective: farther = lighter or bluer, less saturated, less contrast.
Biome change: crossfade backgrounds over 1-2 seconds, never switch instantly.
Sky: gradient keyframes (dawn, day, dusk, night) interpolated by world time; sun and moon move on an arc; stars fade in at night; clouds drift with their own parallax. Background layers are tinted by the same time-of-day color.
Going underground: sky and surface backgrounds fade out as the player's depth increases.
Asset pipeline and conventions
Folders by type: tiles/, walls/, items/, npc/, player/ (one sheet per layer piece), projectiles/, backgrounds/, ui/, vfx/.
File names match data ids (items/ember_bow.png for id ember_bow), so code finds art automatically.
One metadata JSON per sheet (frame size, animations, anchors, glowmask file).
Pack into atlases at build time. Debug builds hot-reload textures when files change.
Placeholder art (never block development on art)
Generate placeholders with the FINAL dimensions and frame grid: flat distinct color per type, 1 px outline, a letter or number drawn on it.
Because frame layout matches the final spec, swapping in real art needs zero code changes.
Keep a list of placeholders still in the game.
Visual review checklist
Same pixel density as everything else? Same light direction?
Passes the grayscale test in front of tiles, walls and backgrounds?
Readable at 100% zoom during chaos (many enemies, particles)?
Correct in darkness (glowmask where needed) and at night tint?
Animations: no foot sliding, anticipation on big actions, nothing frozen?
Flipped version looks right?
