# Wyrmcall 🐉

A turn-based dragon card battler where your cards don't just sit on the table:
summoned dragons **appear on a 3D arena and actually fight**, lunging and
breathing elemental fire at each other.

Built with **Godot 4.5** (free, open source).

![Wyrmcall screenshot](docs/screenshot.png)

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
scenes/main.tscn      entry scene
scripts/game.gd       arena, rules, UI, input, rival AI
scripts/dragon.gd     3D dragon: placeholder model + summon/attack/hit/death animations
scripts/cards.gd      every card definition and the deck list  ← tweak balance here
scripts/fx.gd         particles, glow, floating damage numbers
assets/models/        drop real dragon models here
```

### Swapping in real 3D dragons

The dragons are currently built from simple shapes. To use a real model, put a
`.glb` file in `assets/models/` named after the card id, e.g.
`assets/models/frost_drake.glb`; the game picks it up automatically.

### Dev: watch the AI play itself

```
godot --path . -- --autoplay
```

## Roadmap

- [ ] Real animated dragon models (Meshy-generated)
- [ ] Element advantages (Fire > Earth > Storm > Ice > Fire)
- [ ] Trap cards and dragon abilities
- [ ] Cinematic camera during attacks, sound and music
- [ ] Deck builder and main menu
