Use when adding motion and feedback: UI animations, easing, tweens, screen transitions, screen shake, hit flash, damage numbers, particles, weather, ambient effects, accessibility.

189 lines · 9,898 characters
View source
Juice: Animation, Transitions, VFX and Feedback
Every player action needs an answer the player can SEE and HEAR. This skill covers UI motion, screen transitions, game feel effects, particles, weather and ambient life.

Golden rules
Feedback within 1 frame. Visual + sound start on the same frame as the action.
Success and failure look different. Placing a block = pop + sound; invalid placement = red flash + error sound.
Never block input with animation. Animations are short, can be interrupted, and a click skips them. Nothing longer than ~200 ms stands between the player and control.
Effects are driven by events, not written inside gameplay code. Gameplay emits OnHit, OnTileBroken, OnItemPickup; a Feedback system plays the effects.
Everything intense has a setting (shake, flashes, particle density).
Tween system
tween(target, property, to, duration, ease, delay = 0, onDone = null)

update(dt):
    for each tween: elapsed += dt
        t = clamp((elapsed - delay) / duration, 0, 1)
        target.property = lerp(from, to, ease(t))
        if t == 1: onDone(); remove
Starting a new tween on the same property replaces the old one and starts FROM THE CURRENT VALUE (so closing a half-open panel animates back smoothly).
UI tweens use unscaled real time (they still run when the game is paused).
Easing functions:

| Ease | Formula | Use for | |---|---|---| | easeOutCubic | 1 - (1 - t)^3 | things appearing, moving into place (default) | | easeInCubic | t^3 | things leaving or disappearing | | easeInOutSine | -(cos(PI * t) - 1) / 2 | loops, pulses, camera moves | | easeOutBack | 1 + c3*(t-1)^3 + c1*(t-1)^2, c1 = 1.70158, c3 = c1 + 1 | playful pop (slot select, notification) | | linear | t | progress bars, constant rotation only |

Springs for bouncy UI (hover scale, dragged items): v += (target - x) * stiffness * dt; v *= exp(-damping * dt); x += v * dt.

Duration guide
| Motion | Duration | |---|---| | Button hover | 80-120 ms | | Button press | 60-100 ms | | Tooltip fade in | 80 ms | | Panel open / close | 150-250 ms / 120-200 ms | | Tab switch | 150-200 ms | | Notification slide in | 250 ms, stays 3-5 s, out 200 ms | | Screen fade | 300-500 ms |

Closing is always a bit faster than opening.

UI motion catalog
| Moment | Animation | |---|---| | Button hover | brighten + scale 1.05 or 1 px lift, tick sound | | Button press | scale 0.95, click sound | | Disabled click | small horizontal shake (3 px, 2 times), dull sound | | Panel open | fade 0 to 1 + scale 0.95 to 1 (easeOutCubic) | | Panel close | fade + scale to 0.97 (easeInCubic) | | Hotbar select | new slot pops (easeOutBack to 1.1, settle 1.0); item name fades in | | Item picked up | text 'Wood (27)' rises ~20 px and fades over 1 s; repeated pickups of the same item update the SAME popup count and restart its timer | | Stack count changes | number bumps (scale 1.2 to 1) | | New item in inventory | slot glows softly until hovered | | Invalid drop in slot | slot red flash + shake + error sound | | Life lost | the bar/icon drops instantly; a lighter 'lag' layer shows the lost part, waits 0.4 s, then shrinks | | Low life | life icons pulse, red vignette at screen edges, heartbeat sound | | Not enough mana | mana icons shake + error sound | | Buff almost over | icon blinks during the last 5 s | | Coins gained | coin counter rolls up to the new value | | New recipe / achievement | toast slides in from a screen edge | | Boss appears | name card fades in with a short subtitle, music changes |

Screen transitions
Enter world: fade to black, loading screen (progress + step text + tips), fade in.
Save and exit: fade out, save on a background thread with a small 'saving' icon, main menu fades in.
Death: world slows briefly and desaturates, death message fades in, respawn countdown, fade in at spawn.
Teleport: flash + particles at both positions, short fade if the camera jumps far.
Menu pages: slide + fade (16-32 px offset) in the direction of navigation; Back slides the other way.
Discovering a new biome or area (optional): title card at the top, fades in and out over ~3 s.
Game feel toolkit
Screen shake (trauma model):

addTrauma(amount): trauma = min(1, trauma + amount)
update(dt):
    shake = trauma * trauma                    // squared = small hits stay subtle
    offsetX = MAX_OFFSET * shake * noise(seed1, time * FREQ)   // smooth noise, not random jumps
    offsetY = MAX_OFFSET * shake * noise(seed2, time * FREQ)
    trauma = max(0, trauma - DECAY * dt)
Apply to the world camera only (never the UI), multiply by the settings value (0-100%). Typical: player hurt 0.3, explosion 0.5, boss slam 0.7.

Hit flash: target sprite goes white for 2-4 frames (shader mixes toward white).

Hitstop (optional, keep subtle): freeze attacker and target 2-5 frames on heavy hits or boss hits only. Never on every hit of fast weapons.

Damage numbers: spawn above the target with random x offset; move up then fall with gravity; fade after ~0.6 s. Crits are bigger and a different color; heals are green; damage to the player is red. Hits from the same source within ~0.2 s can merge into one number.

Mining and building:

Each hit: tile shakes 1 px, crack overlay stage by damage, 2-4 dust particles in the tile's dustColor, dig sound with pitch variation.
Break: burst of 6-10 particles, sound.
Place: tile pops from 0.8 to 1.0 scale (render offset only), place sound.
Movement:

Running: small dust puffs at the feet every few frames on the ground.
Landing: dust amount by fall speed; hard landing adds light shake.
Jump puff; extra-jump effect (cloud, sparkles); dash afterimages (3-5 fading copies of the sprite); wing particles.
Liquids: splash + ripple on entry and exit, bubbles underwater, steam near lava.
Combat and items:

Swing trail (fading arc behind the blade), muzzle flash (2 frames), projectile trails.
Rare drop: sparkle or light beam in rarity color, special sound. Pickup: short streak toward the player.
Enemy spawn: small smoke puff. Enemy death: dust burst + gore pieces with physics that fade after ~10 s.
Boss death: big flash, strong shake, long particle explosion, loot fountain.
Particle system
Pooled, fixed maximum (e.g. 4000); when full, replace the oldest. Zero allocations while running.
Struct-of-arrays: position, velocity, life, maxLife, size, color, rotation, flags.
Emitters defined in data:
```json

{ "id": "dust_dirt", "count": [3, 5], "speed": [20, 60], "angle": [200, 340],
  "gravity": 300, "drag": 2, "life": [0.3, 0.6],
  "sizeOverLife": [1.0, 0.0], "colorFrom": "tile", "collideTiles": true }
Cheap tile collision: check if the tile at the particle's position is solid; stop or bounce.
One batched draw call per blend mode. Additive blending for glow, normal for dust.
Particles outside the view are culled from drawing. Particle density setting scales count.
A few particles may emit light (torch sparks), but cap them.
Weather and ambient life
Rain: streaks spawned in the camera rect (screen space relative to camera), angled by wind; splash particles when they hit the top of a solid tile; no rain where tiles cover the sky; darker sky; puddle-like sheen optional.
Storm: rain + wind + lightning (full-screen additive flash, thunder delayed by random distance).
Snow: slow flakes with sine drift. Sandstorm: fast horizontal particles + orange tint + lower visibility.
Wind: grass, plants and tree tops sway with sin(time * speed + x * k) * windStrength (vertex shader or sprite offset). Stronger wind = faster sway.
Ambient: torch flicker (light radius and brightness random-walk about 5%, 3-4 frame flame animation), fireflies at night, falling leaves in forests, floating dust in caves, heat shimmer near lava (optional shader), water surface waves.
Critters: birds, bunnies, butterflies that flee from the player: cheap life that makes the world feel alive.
Feedback system (event to effects)
```json

{ "event": "tile_broken", "effects": [
    { "particles": "dust_from_tile", "count": 8 },
    { "sound": "from_tile", "pitchVar": 0.08 },
    { "shake": 0.0 } ] }
Gameplay only emits events with data (position, tile type, damage, crit).
The Feedback system looks up presets and plays particles, sounds, shake, flashes, popups.
Designers tune feel in data without touching gameplay code.
Audio pairing
Every visual feedback has a sound. Random pitch variation 5-8% and volume variation ~10% so repeats never sound robotic.
Limit simultaneous copies of the same sound (e.g. 4), stealing the oldest.
Music crossfades over 1-2 s when changing biome, time of day or boss fight. Duck music slightly during boss intros and big moments.
UI sounds are not affected by world effects (underwater filter, reverb).
Accessibility settings
Screen shake intensity 0-100%.
Flash reduction: cap flash brightness; never more than 3 flashes per second.
Particle density: low / medium / high.
Reduce motion: replace slides and bounces with simple fades.
Damage numbers and item popups on/off.
Performance
VFX budget about 1-2 ms per frame. Show particle count and VFX time in the debug overlay.
Watch overdraw: many big additive sprites covering the screen kill performance.
Test the worst case: boss fight + rain + many enemies + explosions.
Feel review checklist (for every action)
Is there visual AND audio feedback on the same frame?
Can the player tell success from failure without reading text?
Is it still readable in chaos (boss fight, particles, darkness)?
Does repeating it 100 times feel good, not annoying? (vary pitch, limit shake)
Is it interruptible and covered by accessibility settings?
