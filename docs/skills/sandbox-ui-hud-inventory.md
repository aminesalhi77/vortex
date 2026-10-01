Use when building any 2D sandbox UI: HUD, hotbar, inventory, chests, crafting menu, tooltips, map, menus, settings, buttons, input routing, UI scaling, controller.

193 lines · 12,937 characters
View source
UI, HUD, Inventory and Menus
Companion skills: sandbox-visual-style-animation (how things look) and sandbox-juice-vfx-transitions (how things move and give feedback). Gameplay rules for inventory and crafting are in sandbox-gameplay-systems.

Golden rules
Model and view are separate. Inventory, health, recipes live in gameplay code. The UI only displays them and sends commands (inventory.TryMove(from, to)). UI code never edits game data directly.
UI eats input first. Every frame, hit-test the UI with the mouse. If the pointer is over any UI element, or a UI drag is active, the world gets NO mouse input this frame. Also ignore world clicks on the frame a window closes. (Classic bug: clicking in the inventory also mines the tile behind it.)
Screen space, separate camera. UI is never zoomed with the world, never darkened by lighting, never moved by screen shake.
Design once, then scale. Anchors + a UI scale setting. No hardcoded pixel positions.
Every interactive element has all states: normal, hover, pressed, disabled, focused (controller), selected. Hover and click each have a sound.
Readable over anything. All text has a dark outline or drop shadow, because the world behind changes from white snow to black caves.
No text baked into images. All strings come from a localization table with keys.
Layout system
Reference resolution: 1920x1080 (or a pixel-art base like 640x360 scaled by 3).
Each element: anchor (one of 9: top-left, top, top-right, left, center, right, bottom-left, bottom, bottom-right) + offset + size + pivot.
Safe margin 16-24 px from screen edges.
UI scale setting from 50% to 200% in 25% steps. For pixel art UI, integer scales look best; for other scales render the UI to a target and scale with nearest filtering.
Test at 16:9, 16:10, 21:9 and 4:3. Anchored elements must stay in their corners, nothing overlaps.
Changing resolution or UI scale recalculates layout instantly, no restart.
Screen map (Terraria-like layout)
+--------------------------------------------------------------------+
| [hotbar 1..0]   selected item name              [life icons]  [map] |
| [inventory grid, open with Esc/I]                [mana icons]       |
| [coins][ammo]   [trash]                                             |
| [buff icons + timers]                                               |
|                                                                     |
|                           (world)                                   |
|                                                                     |
| [crafting list]                               [equipment +          |
| [chat / messages]                               accessories]        |
|                 [boss health bar]           [event progress]        |
+--------------------------------------------------------------------+
When the inventory is closed, only the hotbar, life, mana, buffs, minimap and messages stay visible. Keep the center of the screen clear: that is where the fight happens.

HUD elements
| Element | Shows | Behavior | |---|---|---| | Life | icons (each = fixed HP) + text '250/400' | Partial icon for remainder. Upgraded max life changes icon style. Below 25%: icon pulse + heartbeat sound | | Mana | icons in a column | Not enough mana: bar shakes + error sound | | Hotbar | 10 slots, keys 1-0 and mouse wheel | Selected slot is larger/highlighted. Selected item name above the hotbar | | Buffs | icon + time left below it | Hover = tooltip. Right-click removes a positive buff. Blinks under 5 s left | | Minimap | corner frame, transparent overlay, or off | Full map on M: pan with drag, zoom with wheel, markers for player, NPCs, spawn, pins | | Boss bar | bottom center: icon, name, HP bar | Delayed 'lag' bar shows recent damage. Several bosses stack vertically | | Event bar | bottom right: icon, name, progress % | Appears on event start, fades out on end | | Messages | bottom left, color-coded lines | Fade after ~10 s; full history when chat is open | | Cursor | custom sprite, item icon when holding one | Tile highlight under cursor, red when out of reach or invalid |

World-space UI (drawn in world coordinates, but above the light map): damage numbers, enemy health bar under an enemy after it is hit (hidden again after a few seconds), NPC name on hover, interaction prompt near chests/doors/NPCs ('Right click to open' with the current key glyph).

Map and fog of war
Each tile type has a mapColor in data (walls and liquids too).
Store a revealed bitset per tile (saved per player per world). Reveal in a radius around the player and on lit tiles.
The map is a texture with 1 pixel per tile, split in chunks. Update only chunks that changed or got revealed. Never rebuild the whole map each frame.
Unrevealed = black. Revealed but dark = darker color.
Inventory
Slot layout (Terraria-like, adapt as needed)
Main grid 10 x 5 = 50 slots. The top row IS the hotbar.
4 coin slots, 4 ammo slots, 1 trash slot.
Equipment: head/body/legs armor, matching vanity slots, dye slots, 5+ accessory slots, plus pet, light pet, mount, hook slots.
Every slot has a filter (any, ammo, coin, headArmor, accessory, ...). The MODEL checks the filter, the view only shows it.
Slot visual
Size in config (e.g. 44 px at 1x), gap 4 px.
Frame background, item icon centered and fit inside (integer scale only for pixel art), stack count in a corner with outline, slot number on hotbar slots.
States: empty, filled, hover (brighter frame), selected (hotbar), favorited (gold frame or star), invalid drop target (red tint), new item (glow until first hover).
Empty equipment slots show a faded silhouette (helmet, boots, ring) so players know what goes there.
Interaction rules (Terraria style: item on the cursor)
onLeftClick(slot):
    if cursor.empty and slot.empty: return
    if cursor.empty: cursor = slot.takeAll()
    else if slot.empty and slot.accepts(cursor.item): slot.put(cursor.takeAll())
    else if sameItem(cursor, slot) and stackable:
        move = min(cursor.count, slot.maxStack - slot.count)
        slot.count += move; cursor.count -= move
    else if slot.accepts(cursor.item): swap(cursor, slot)
    else: playError(); shake(slot)
Right-click: take 1 onto the cursor. Holding repeats with acceleration (first repeat after 0.4 s, then faster).
Shift+click: quick move (inventory to open chest and back, armor to its equipment slot).
Ctrl+click: send to trash (trash keeps the last item so mistakes can be undone).
Alt+click: toggle favorite. Favorited items are protected from quick stack, deposit all, trash and selling.
Click outside the UI with an item on the cursor: throw it into the world in front of the player.
Closing the inventory while holding an item: put it back to its origin slot, else the first free slot, else drop it. Never delete an item.
Buttons near the grid: Sort, Quick stack to nearby chests, and for chests: Loot all, Deposit all, Quick stack, Rename.
Optional drag-and-drop mode as an alternative; both must use the same model commands.
Chests
The chest grid opens under the inventory. It closes when the player walks out of range or the chest is destroyed.
Multiplayer: one user at a time, or server-synced changes.
Crafting menu
Shows only recipes currently available (from the crafting cache), as a scrollable column or grid of result icons.
Selected recipe shows its ingredients and required station. Missing ingredients in red.
Click = craft 1. Hold = repeat. Shift+click = craft as many as possible (optional).
Search box, category filters (weapons, armor, blocks, furniture, potions...).
Recipe browser mode: put an item in a special slot to see every recipe that uses it.
The crafted item goes to the cursor or to the inventory: pick ONE rule and keep it.
Tooltips
Ember Bow                      <- name in rarity color, (count) if stacked
18 ranged damage
4% critical strike chance
Fast speed                     <- words from ranges (table below)
Weak knockback
Shoots burning arrows          <- description, softer color
+10% damage                    <- modifier line, green if good
-5% speed                      <- modifier line, red if bad
Sell: 1 silver 20 copper       <- coin colors
Appears after 0-100 ms of hover, follows the cursor with an offset, flips side to stay fully on screen, wraps at a max width.
Speed words from useTime ranges (e.g. under 9 'insanely fast', ... over 55 'snail'), knockback words from ranges. Put the tables in config.
Optional: hold Shift to compare with the equipped item.
Menus
Main menu: logo, animated world background (slow parallax scroll with day cycle), buttons Play, Multiplayer, Settings, Credits, Quit. Version number in a corner.
Character select: list with live preview, playtime, difficulty. Create, Delete (confirm dialog), Play.
Character creation: big live preview in the center, tabs (hair, eyes, skin, clothes), color picker (hue/saturation/lightness sliders + preset swatches), randomize button, difficulty choice with a clear explanation of what death does.
World select: list with name, size, difficulty, seed, favorite star. Create world: name, size, difficulty, world options, seed field (empty = random), copy seed button.
Settings:
Video: resolution, fullscreen/borderless/window, vsync, frame cap, lighting quality, background quality, particle density.
Audio: master, music, effects, ambient sliders with live preview sound.
Controls: rebinding for keyboard and gamepad separately, conflict warning, reset to default.
Interface: UI scale, cursor color and size, minimap style, damage numbers on/off, tooltip delay.
Accessibility: screen shake amount, flash reduction, text size, colorblind-friendly markers, hold vs toggle options.
Language.
Pause (Esc in game): Resume, Settings, Save and Exit. Single player pauses the world; multiplayer does not.
Confirm dialogs for destructive actions; the safe button has default focus.
Loading screen: progress bar + current step text (e.g. worldgen pass names) + gameplay tips.
Death screen: original death message, respawn countdown, coins lost.
Input and controller
Use named actions (use, interact, jump, inventory, map, hotbar1..10), never raw keys in gameplay or UI code. All actions rebindable.
Prompts show the glyph of the CURRENT device and switch automatically when the player uses the other device.
Gamepad: focus moves between elements with spatial navigation (nearest element in the pressed direction); A confirm, B back, bumpers switch tabs or hotbar slot, optional radial hotbar; virtual cursor or aim stick for the world.
Text fields take focus; while typing, gameplay hotkeys are disabled.
Scrollable lists: mouse wheel, draggable scrollbar, gamepad stick, and scroll so the focused element is always visible.
Text and fonts
Pixel games: a pixel font with 1 px outline or shadow. Check readability on snow, sand, caves and bright sky.
3-4 text sizes max: small (stack counts), body, header, title.
Unicode support for localization. Leave room for text 40% longer than English; buttons grow or wrap.
Locale-aware number formatting; times as mm:ss; money shown as colored coin tiers.
Color coding (consistent everywhere)
Rarity ramp, example: gray (junk), white, blue, green, orange, light red, pink, purple, lime, yellow, cyan, red. Same colors in tooltips, drop sparkles, chat messages.
Meaning: green = positive/heal/buff, red = negative/damage/missing, yellow = system/warning, gold = favorite/valuable.
Never use color alone: add an icon, text or shape for colorblind players.
UI code architecture
A tree of elements: rect, anchor, visible, enabled, children, onClick, onHover, draw. Or the engine's UI system (Godot Control nodes, Unity UI Toolkit/uGUI) with the same rules.
Window manager: stack of open panels, Esc closes the top one, one modal dialog at a time.
Views refresh on events (InventoryChanged, StatsChanged, RecipesChanged), not by rebuilding the tree every frame.
Draw order: world, world-space UI, HUD, windows, cursor-held item, tooltip, cursor.
No allocations per frame: cache formatted strings, reuse buffers.
Debug toggle that outlines every UI rect and prints the element under the mouse.
Checklist for every new UI element
All states visible (hover, pressed, disabled, focused)? Sounds for hover and click?
Icon-only? Then it has a tooltip.
Works with mouse, keyboard AND gamepad?
Correct at UI scale 50% and 200%, and at 4:3 and 21:9?
Text from the localization table, fits when 40% longer?
Readable on bright and dark backgrounds?
Blocks world input while hovered?
