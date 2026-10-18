# Vortex: Character Art Bible + Image Prompts

This file is for **you** (the human). Your AI agent doesn't generate images: you paste these prompts into an image AI, save the results, and the agent turns them into game sprites with `tools/sbclean.py`. Use ChatGPT image generation, Gemini / Nano Banana, or any model that accepts a reference image.

**The style anchor** is `art/style_reference.png` (the red-haired hero sheet). **Attach it to every prompt.** That keeps every race, outfit and hairstyle in the same pixel size, outline and shading style.

---

## 1. How the layers work (why the prompts are split up)

| Layer | Made from | Customisable |
|---|---|---|
| **Body + outfit** (every animation) | 5 animation sheets per race × gender × outfit, drawn **bald and beardless** | skin colour, outfit colours (main / trim / leather / metal), eye colour |
| **Hairstyle** | 1 hairstyle sheet per race × gender (8 styles each) | style + hair colour + highlight colour |
| **Beard** | 1 beard sheet per race (6 styles) | style + colour (defaults to hair colour) |
| **Helmets / hats** | 1 headwear sheet (armor helmets, hoods, hats) | style + armor colours |
| **Weapon** | your existing 208 weapon icons, drawn in the hand by the game | — (already exists) |

Bodies are **bald** so any hairstyle fits on top. Attack animations hold a **magenta stand-in stick** instead of a weapon. The cleanup tool finds the stick, records the hand position and angle for every frame, and erases it. The game then puts the real weapon (any of the 208) in that exact spot.

**Recolouring is automatic.** The cleanup tool sorts every colour into a material (skin, hair, cloth main, cloth trim, leather, metal, eyes, outline) and stores shade numbers instead of colours. Any colour choice in the character creator then recolours the art with no extra drawing.

---

## 2. Rules for every generation

- Attach `art/style_reference.png`. Also attach the **approved idle sheet of the same character** once you have one, so every later sheet stays the same person.
- One sheet = one character, **facing right**, on a **flat plain light-grey background (#C8CCD4)**.
- **No text, no labels, no frame borders, no shadows on the ground, no motion-blur effects, no sparkles.**
- Every row is one animation; frames evenly spaced with clear empty space between them (no overlapping).
- Same character size in every frame, feet on the same baseline within a row.
- Regenerate rather than accept a frame where the character changes (different face, extra fingers, outfit drift). The cleanup tool can't fix design drift.

**Style block.** This text is the start of every prompt below:

> Pixel art game sprite sheet in exactly the same style as the attached reference: crisp hand-placed pixels, clean 1-pixel dark outline, rich 4–6 shade colour ramps with warm highlights and cool shadows, detailed face with two clear eyes, chunky readable shapes, anime-adventure look. The character is about 64 pixels tall (more detailed than the reference, same style). 3/4 side view facing right. Flat plain light-grey background (#C8CCD4). No text, no labels, no borders, no ground shadow, no effects.

---

## 3. The six races

Each race has a **signature silhouette** that reads even as a dark shape (like Starbound's Floran leaves or Avian beaks) and **its own face**: no two races share a face. Copy the race's **Face** and **Body** lines into every prompt's `[CHARACTER]`. Colours listed are defaults; the player can change every one.

### Human: the ones who chose to go down
- **Body:** average height (about 64 px), balanced and upright. The style reference hero *is* the human baseline.
- **Skin:** porcelain → deep brown (8 tones).
- **Face:** soft oval face, medium jaw, small straight nose, two large expressive round eyes with a clear highlight, thin eyebrows, small mouth. Friendly and curious.
- **Signature:** none: the clean baseline every other race is compared to.
- **Default outfit:** Wanderer.

### Dwarf: the mountain does not flinch
- **Body:** short (about 52 px) and very broad: barrel chest, thick arms, big hands, short sturdy legs, slight forward lean.
- **Skin:** ruddy tan to grey-stone tones, with faint stone flecks on the forearms.
- **Face:** wide square face, very heavy brow shadowing small deep-set eyes, big broad nose, ruddy cheeks, thick bushy eyebrows, wide mouth. Stern but warm. *(Most Dwarves wear a beard: the beard sheet is especially important for them.)*
- **Signature:** the stocky square silhouette and big braided beards; small ore studs on the knuckles.
- **Default outfit:** Miner.

### Elf: the song never ended
- **Body:** tall (about 70 px) and slender, long limbs, perfectly upright and still, graceful.
- **Skin:** pale porcelain, pale lilac or frost-blue, with a faint glassy sheen on the cheekbones.
- **Face:** long narrow elegant face with a pointed chin, high cheekbones that catch light like glass, large almond-shaped eyes glowing pale violet, fine straight nose, thin arched eyebrows, small serene mouth. **Very long pointed ears.** Calm and otherworldly.
- **Signature:** the very long pointed ears, the tall thin silhouette, a few small crystal shards at the shoulders.
- **Default outfit:** Elven robe.

### Orc: everything grows in the dark
- **Body:** big and heavy (about 68 px): very broad shoulders, long powerful arms, thick neck, slight hunch.
- **Skin:** moss green, olive or grey-green, with a few softly glowing spore freckles on the cheeks and shoulders.
- **Face:** broad heavy jaw with **two lower tusks**, flat wide nose, small fierce yellow-orange eyes under a thick brow ridge, short pointed ears, a big kind grin. Looks fierce, acts friendly.
- **Signature:** tusks and the huge hunched shoulders.
- **Default outfit:** Tribal.

### Demon: the forge still burns
- **Body:** angular and strong (about 66 px): squared shoulders, heavy forearms, sharp quick posture.
- **Skin:** charcoal, basalt grey or deep red, with **glowing orange ember cracks**, brightest on the forearms and cheeks.
- **Face:** sharp angular face, strong jaw, hawk-like nose, narrow fierce eyes glowing ember-gold, thick angled eyebrows, glowing cracks running from the eyes down the cheeks, small fangs in a confident half-grin. **Curved horns** from the brow.
- **Signature:** the horns and the glowing cracks.
- **Default outfit:** Smith.

### Alien: "...where was I?"
- **Body:** thin and light (about 62 px), a slightly too-large head, long thin fingers, a drifting posture.
- **Skin:** pale grey, grey-blue or soft lilac, smooth, with faint dark veins at the temples and wrists.
- **Face:** large smooth bald dome-shaped head, narrow chin, **very large glossy black almond eyes** with a faint pale point of light, tiny slit nostrils instead of a nose, small thin mouth, no visible ears. Curious and calm.
- **Signature:** the dome head and the huge black eyes.
- **Default outfit:** Voidsuit.

**Faces are part of each race's art,** fixed per race and gender. The player customises eye colour, skin, hair, beard, headwear and clothes the same way on every race; the face shape is the race's identity. (More face variants per race are possible later; each one is a full extra set of sheets.)

**Female bodies:** every race has its own female body (own shoulders, waist, stance) and a female version of the race face, with the same signature features. Nothing is gender-locked: every hairstyle, beard and outfit is offered to both.

---

## 4. Outfits (clothes customisation)

Outfits are shared by all races (every race can wear every outfit). Each outfit's colours are customisable (main, trim, leather, metal). **Start with each race's default outfit**, then add more one at a time; each new outfit means 5 more sheets per race × gender.

| Id | Outfit | Description for the prompt |
|---|---|---|
| `wanderer` | Wanderer | short-sleeved tunic with a cross strap, long scarf, belt with pouch, fingerless gloves, baggy trousers tucked into tall boots |
| `miner` | Miner | padded quilted jacket with leather shoulder straps, loose rolled trousers, heavy short boots, rope belt, a small lamp on the belt |
| `robe` | Elven robe | long flowing robe top with wide sleeves, cloth sash, slim trousers, soft wrapped boots, small hanging chimes |
| `tribal` | Tribal | fur-trimmed leather vest, bone and leather straps across the chest, wrapped forearms, loose trousers, bare feet with ankle wraps |
| `smith` | Smith | sleeveless leather jerkin, heavy apron, thick bracers, tall boots |
| `voidsuit` | Voidsuit | sleek fitted one-piece suit with soft panel seams and a high collar, a few small glowing trim lines, smooth boots |

---

## 5. Body sheets (5 per race × gender × outfit)

Replace `[CHARACTER]` with the race + gender + **Body** + **Face** + outfit description, for example *"a Dwarf man: short and very broad, barrel chest, thick arms, short sturdy legs, ruddy tan skin; wide square face, very heavy brow shadowing small deep-set eyes, big broad nose, thick bushy eyebrows, wide mouth; wearing a padded quilted jacket with leather shoulder straps, loose rolled trousers, heavy short boots, rope belt"*.

Body sheets are always **bald, no beard, no hat**, so the hair layer fits on top.

**Sheet 1: movement**
> [STYLE BLOCK] Character: [CHARACTER], completely bald, no hair, no beard, no headwear, empty hands. Three rows. Row 1: idle breathing loop, 4 frames. Row 2: walk cycle, 8 frames, relaxed. Row 3: run cycle, 8 frames, leaning forward, strong arm swing, one airborne frame per step.

**Sheet 2: air and ground**
> [STYLE BLOCK] Same character as the attached idle sheet, completely bald, no beard, empty hands. Four rows. Row 1: jump, 4 frames (crouch to push off, launch with legs extended, rising with knee tucked, apex). Row 2: falling loop, 3 frames, arms raised for balance. Row 3: landing, 2 frames (deep squash, recover) followed by 1 crouching frame. Row 4: crouch-walk, 6 frames, low to the ground.

**Sheet 3: melee attacks** (the stick is the weapon stand-in)
> [STYLE BLOCK] Same character as the attached idle sheet, completely bald, no beard. In every frame the character holds a plain straight bright magenta (#FF00FF) stick about as long as their arm, gripped at one end, as a placeholder weapon. Three rows. Row 1: sword slash, 6 frames (wind-up raised behind the head, fast downward diagonal strike, follow-through low in front). Row 2: spear thrust, 4 frames (pull back, lunge forward with the stick straight out, recover). Row 3: heavy overhead slam, 6 frames (raise high with both hands, hold, smash down to the ground, recover).

**Sheet 4: ranged and magic** (stick = gun / bow / staff stand-in)
> [STYLE BLOCK] Same character as the attached idle sheet, completely bald, no beard, holding a plain straight bright magenta (#FF00FF) stick as a placeholder weapon. Four rows. Row 1: aiming a gun-like stick with both hands, 3 frames (aiming up-forward, straight forward, down-forward). Row 2: drawing a bow, 4 frames (stick held upright in the front hand, back hand pulling an invisible string back to the cheek, release). Row 3: magic cast, 5 frames (raise the stick like a staff, gather power, thrust it forward, recoil, recover). Row 4: whip crack and throw, 5 frames (wind back over the shoulder, snap the arm forward, follow-through).

**Sheet 5: reactions and special movement**
> [STYLE BLOCK] Same character as the attached idle sheet, completely bald, no beard, empty hands. Four rows. Row 1: getting hit, 2 frames (recoil backward, wince). Row 2: death, 6 frames (stagger, knees give, fall backward, lie still on the ground). Row 3: climbing a ladder, 6 frames, seen from the side. Row 4: swimming, 6 frames, body tilted forward, kicking legs.

*(The dodge roll is not in the base game. It is only granted by armor and accessories that give it. If you want its animation, add a row "forward roll, 6 frames" to sheet 5.)*

---

## 5b. Same animations for every race (use this after the Human sheets are approved)

Generate every sheet **once for the Human** first and get it right. Then make each other race by **redrawing the approved Human sheet**, not by describing the animation again. This keeps the poses, frame count, timing and spacing identical for all races, so every animation, weapon grip and customisation option works the same on all of them.

> [STYLE BLOCK] Redraw the attached sprite sheet exactly: same number of rows and frames, same pose in every frame, same position and size, same spacing, same stand-in stick where there is one. Change ONLY the character into [CHARACTER], including their own face design (the face must look like this race, not like the original), and keep them bald, no beard. Keep every limb, hand and foot exactly where it is in the original frame.

Attach: the approved Human sheet of the same number (sheet 1 for sheet 1, etc.) **and** `art/style_reference.png`. Do the same for hairstyle, beard and headwear sheets (redraw the Human one with the new race's head), so the parts line up the same way on every race.

## 6. Hairstyle sheets (1 per race × gender)

> [STYLE BLOCK] Hairstyle reference sheet. The attached character's exact bald head and shoulders, 3/4 view facing right, repeated 8 times in a row, identical in every cell except for the hair. Each cell has a different hairstyle: [LIST]. Hair only, no hats, no beards.

| Race | Hairstyles (8, left to right; these become the ids in snake_case) |
|---|---|
| Human | spiky windswept (like the reference hero), short cropped, long loose, high ponytail, side braid, topknot, undercut with long top, curly shoulder-length |
| Dwarf | braided top-knot, wild mane, shaved sides with a crest, long braided hair, short crop, double braids, slicked-back, bald with side tufts |
| Elf | long straight flowing, braided crown, high ponytail, silver waves, side-swept long, half-up with braids, short elegant crop, crystal-beaded braids |
| Orc | mohawk, war topknot, shaved with war braids, wild dreadlocks, short bristle, long tied-back mane, side-shaved braid, mossy tangle |
| Demon | flame mane (hair like rising flames), ash braids, short burnt crop, swept-back flame crest, ember mohawk, smouldering topknot, singed shaggy, long braided char-black |
| Alien | smooth bald dome (no hair: leave this cell bald), glowing head ridges, twin antenna stalks, bioluminescent fronds, crystal crest, soft head fins, dotted light pattern, short silvery fuzz |

*For the Alien the "hairstyle" is a head decoration; it uses the hair colour slot like real hair.*

**Hair colour is customisable,** so any colour the AI uses is fine. Avoid two-colour hair in these sheets; highlights are added by the palette.

## 7. Beard sheet (1 per race that has beards: Human, Dwarf, Orc, Demon)

> [STYLE BLOCK] Beard reference sheet. The attached character's exact bald, beardless head, 3/4 view facing right, repeated 6 times in a row, identical except for the facial hair: stubble, mustache, goatee, short beard, full beard, braided beard. Facial hair only. *(Dwarf: make the full and braided beards big and long, down to the chest.)*

## 8. Headwear sheet (1, shared by all races)

> [STYLE BLOCK] Headwear reference sheet. The attached character's exact bald head, 3/4 view facing right, repeated 8 times in a row, each wearing different headwear: open steel helmet, full plate helm with visor, leather cap, cloth hood, mage pointed hat, circlet, bandana, goggles on the forehead.

---

## 9. Order to generate (so the game improves step by step)

1. **Human male, Wanderer:** sheets 1–5, then the hairstyle sheet and the beard sheet. Your agent wires this one fully into the game first, so you see the real result before generating more.
2. **Human female**, then **one sheet 1 for each other race**, made with the §5b redraw prompt from the approved Human sheet 1, to check the race designs look right.
3. The remaining sheets 2–5 for each race × gender, with their hairstyle and beard sheets.
4. Extra outfits, one at a time (5 sheets per race × gender each).
5. The headwear sheet.

**Count for step 1–3:** 12 race × gender bodies × 5 sheets = 60 images, plus 12 hairstyle sheets and 4 beard sheets. Each takes the image AI under a minute; the cleanup is automatic.

**Where to put them:** save each image as `art_src/generated/<race>_<gender>_<outfit>_sheet<N>.png` with the race ids `human, dwarf, elf, orc, demon, alien` (for example `art_src/generated/human_male_wanderer_sheet1.png`, `art_src/generated/dwarf_female_miner_sheet1.png`), `art_src/generated/<race>_<gender>_hair.png`, `art_src/generated/<race>_beard.png`, `art_src/generated/headwear.png`. Then tell your agent "process new art" (task SB-11).

---

## 10. Armor looks (YOUR armor designs on the new characters)

Your armor keeps its design, stats, set bonuses, icons and recipes. Your 120 sets are a **4 classes × 5 styles** grid (the colours change per tier), and the item icons already define each style's design. Because the character body is new, each style is redrawn once **on the new body**, copying your design from its icons, and every set then wears it **in its own tier colours** automatically (the game recolours it from the set's icon colours).

| Class | Style 0 | Style 1 | Style 2 | Style 3 | Style 4 |
|---|---|---|---|---|---|
| Warrior | Kettle Plate | Dome Plate | Spiked Plate | Harness Plate | Knight Plate |
| Ranger | Feathered Hunter | Hooded Hunter | Green-Sleeved Hunter | Strapped Hunter | Woven Hunter |
| Mage | Pointed-Hat Robe | Hooded Robe | Gem-Crowned Robe | Scholar Coat | Laced Robe |
| Summoner | Ribcage Tabard | Horned Ribcage | Skull Lord | Plague Herald | Occult Robe |

**Reference cards:** `art/armor_refs/<class>_<style>.png` shows that style's helmet, chest, legs and boots icons (big), plus its chest in every tier colour. **Attach the card to every armor prompt**, it is what makes the AI copy your design. The text description of each style is in `data/armor_looks.json` → `looks` → `desc` / `helmet`.

**Body sheets of an armor style** (5 per race × gender, like an outfit). Use the §5b redraw prompt on the approved **Human Wanderer** sheets, and add:
> The character wears the armor shown on the attached reference card (helmet NOT included, bald head): [desc from data/armor_looks.json]. Copy the armor's shapes, details and colours from the card's big icons exactly.

Save as `art_src/generated/<race>_<gender>_armor_<class>_<style>_sheet<N>.png` (for example `human_male_armor_warrior_2_sheet1.png`).

**Helmets** (one headwear sheet per class, 5 cells, styles 0 to 4 left to right). Attach the class's 5 reference cards:
> [STYLE BLOCK] Headwear reference sheet. The attached character's exact bald head, 3/4 view facing right, repeated 5 times in a row, each wearing the helmet from the matching reference card: [the 5 `helmet` descriptions of the class, style 0 to 4]. Copy each helmet's shape and details from its icon.

Save as `art_src/generated/headwear_<class>.png`. Ids: `helmet_<class>_<style>`.

**Order** (each step already works in game; a style without art falls back to its class's style 0, then to the character's clothes recoloured in the armor colours):
1. Human male: style 0 of each class (4 looks) + the 4 helmet sheets.
2. The same 4 looks for every other race × gender (§5b redraw of the Human armor sheets, so the armor sits identically).
3. Styles 1–4, class by class.
4. Optional: a unique look for any of the 24 special T5 / NG+ sets (`special_sets`), saved as `<race>_<gender>_unique_<set_id>_sheet<N>.png`, with that set's own icons as the reference.

Basic armor that is not part of a set (copper, iron, adamantite …) uses the warrior style 0 look in its own icon colours.
