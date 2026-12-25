# Emberwood

A small pixel platformer that runs entirely inside [Rive](https://rive.app). Carry a flame through the ruins, the drowned bridge and the cold tower, then fight the boss on the roof.

**[Play it](https://emberwood-blush.vercel.app)** (keyboard and mouse, no phone controls yet)

![A hooded lantern keeper and a small dog in the sunlit ruins](docs/ruins.png)

## Controls

| | Keyboard + mouse | Keyboard only |
|---|---|---|
| Run | A / D | Left / Right |
| Jump | Space | Z |
| Attack | Click or J | X |
| Slide | Shift or right click | C |
| Aim | Mouse or W / S | Up / Down |

Escape pauses and M mutes.

## How it works

- The game is one Rive file. Every sprite, tile and background is drawn in code by Luau scripts, with no image files.
- The web page around it passes in key presses and mouse input, and plays the sound effects and music, which are made in code too.
- `index.html` has the Rive file built in, so the page is all you need to host.

## Files

| Path | What it is |
|---|---|
| `index.html` | The finished game |
| `emberwood.riv` | The exported Rive file |
| `src/EmberArt.luau` | Sprites, tiles and backgrounds |
| `src/EmberLevel.luau` | The map and everything placed in it |
| `src/EmberwoodGame.luau` | Movement, combat, enemies and the boss |
| `src/page.html` | The web page before the Rive file is built in |

The scripts in `src` are copies of the ones inside the Rive project. Changing them here doesn't change the game until they're put back into Rive and exported again.
