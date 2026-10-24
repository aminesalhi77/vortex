PROCEDURAL ENEMY ART  (pure GDScript, no textures)
==================================================

Drop this folder into your project at  res://scripts/combat/art/
Needs from your project (unchanged): the "Combat" autoload and Projectile (projectile.gd).
Tested on Godot 4.3 and 4.7 (Compatibility / OpenGL renderer) - same output.

PREVIEW
  Open res://scripts/combat/art/enemy_preview.tscn and press F6 (Run Current Scene).
  Left/Right  : next biome page (7 biomes + "Projectiles & magic")
  0-7         : pin a state (0 auto, 1 idle, 2 move, 3 windup, 4 attack, 5 recover, 6 hurt, 7 die)
  F           : flip facing     Space : pause     + / - : speed

FILES
  enemy_art.gd        front door: EnemyArt.draw(self, enemy_id, EnemyArt.anim(...), facing)
  enemy_info.gd       per-enemy archetype / biome / size / bounds / death time (from enemy_sheets.json)
  enemy_painter.gd    cached-mesh painter (shapes are built once, then only transformed)
  rig_*.gd            shared rigs: humanoid, heads, weapons, quadruped, spider/slime/worm, FX
  art_<biome>.gd      the 113 enemies, one draw function each
  enemy_projectile.gd designed projectiles (arrows, bolts, bones, orbs, fireballs...) + trails + impacts
  enemy_preview.*     the gallery scene

NOT YET WIRED: the archetype scripts (brawler.gd, ranged.gd, ...) still use the
sprite sheets. Part 2 swaps them to EnemyArt + Terraria-style chasing; Part 3
updates BIOME_POOLS in enemy_spawner.gd.
