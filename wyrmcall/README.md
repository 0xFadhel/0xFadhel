# Wyrmcall 🐉

A turn-based dragon card battler where your cards don't just sit on the table:
summoned dragons **erupt from summoning circles on a 3D arena and actually
fight**: the camera cuts to the clash, they take off, lunge and breathe
elemental fire, frost, lightning or void at each other in slow motion.

Built with **Godot 4.5** (free, open source).

![Wyrmcall board](docs/screenshot.png)
![Battle cinematic](docs/battle.png)
![Card portraits](docs/cards.png)

### What's on screen
- **8 sculpted dragons**, each a different body type (wyvern, serpent, horned
  brute, crowned matriarch), with procedural scales, translucent veined wings,
  horns, claws, an opening jaw, a swaying tail and glowing lava/energy veins.
- **Battle cinematics:** letterbox, the camera swoops to the fight, slow motion
  on impact, shockwaves, screen flash and shake. Big summons get a close-up.
- **A floating volcanic arena:** stone tiles with pulsing lava cracks over a
  lava sea, animated rune circles, braziers, embers and volumetric fog.
- **Proper cards:** live-rendered dragon portraits, cost gems, ATK/HP
  badges, a fanned hand, hover-to-enlarge.

## How to run

1. Download Godot 4.5+ (standard version) from https://godotengine.org/download
2. Open Godot → **Import** → select this folder's `project.godot`
3. Press **F5** (Play)

To export a Windows `.exe`: *Project → Export → Add… → Windows Desktop*
(Godot will offer to download export templates the first time).

## How to play

| Action | How |
|---|---|
| Summon a dragon / cast a spell | Click the card in your hand |
| Attack | Click your dragon (green ring = ready), then click an enemy dragon |
| Hit the rival directly | Only when they have no dragons: select a dragon, then click the red crystal |
| Cancel | Right-click |
| End turn | **END TURN** button (or Enter) |

**Rules**
- Both players start with **30 Vitality**. Bring the rival to 0 to win.
- Every turn you gain **+1 max Ember** (up to 10) and they refill. Cards cost Embers.
- Up to **4 dragons** on the field. Dragons rest the turn they're summoned,
  unless they have **Swift**.
- Combat is simultaneous: both dragons deal their ATK to each other's HP.

## Cards

| Dragon | Element | Cost | ATK/HP |
|---|---|---|---|
| Ember Whelp | Fire | 1 | 2/2 |
| Frost Drake | Ice | 2 | 2/4 |
| Storm Wyvern (Swift) | Storm | 3 | 3/3 |
| Moss Wyrm | Earth | 3 | 2/6 |
| Void Serpent | Shadow | 4 | 5/3 |
| Magma Tyrant | Fire | 5 | 6/5 |
| Glacier Matriarch | Ice | 6 | 5/9 |
| Sky Sovereign (Swift) | Storm | 7 | 7/7 |

Spells: **Fireball** (3 damage), **Dragon's Roar** (+2 ATK), **Healing Ember**
(+6 Vitality), **Meteor Storm** (2 damage to all enemy dragons).

## Project layout

```
scenes/main.tscn            entry scene
scripts/game.gd             rules, turn flow, input, battle cinematics, rival AI
scripts/arena.gd            the 3D arena, lighting, rune circles, crystal
scripts/hud.gd              panels, hand, banners, letterbox, end screen
scripts/card_view.gd        a single card widget
scripts/dragon.gd           dragon animation: wings, neck, jaw, attack/hit/death
scripts/dragon_builder.gd   sculpts dragon meshes from each card's "look"
scripts/cards.gd            every card and its look  ← tweak balance & designs here
scripts/fx.gd               fire, bursts, shockwaves, lightning, ash
shaders/                    scales, wings, horns, lava floor, lava sea, runes
tools/gallery.tscn          dev viewer showing all dragons side by side
assets/models/              optional: drop real dragon models here
```

### Swapping in real 3D dragons

The dragons are sculpted in code. To use an artist-made or AI-generated model
instead, put a `.glb` file in `assets/models/` named after the card id, e.g.
`assets/models/frost_drake.glb`; the game picks it up automatically.

### Dev: watch the AI play itself

```
godot --path . -- --autoplay          # AI vs AI with full cinematics
godot --path . -- --autoplay --fast   # skip cinematics
godot --path . res://tools/gallery.tscn
```

## Roadmap

- [x] Sculpted dragons with scales, wings and animation
- [x] Battle cinematics, slow-mo, shockwaves
- [x] Volcanic arena, rune circles, card portraits
- [ ] Sound effects and music
- [ ] Unique dragon abilities, element advantages, trap cards
- [ ] Artist/AI-made dragon models (Meshy)
- [ ] Deck builder and main menu
