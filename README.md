# Puzzle Game

A small puzzle game about two worlds with different geometry. One key press moves both figures. Bring both to their rings at the same time.

![Level 5: the flat world on the left, the hyperbolic world on the right](docs/screenshot.png)

- **Left world:** flat. Four tiles meet at every corner.
- **Right world:** hyperbolic. Five tiles meet at every corner, so the same steps lead somewhere else, and walking around a corner turns the world.

12 levels with walls, buttons and doors. Unlimited undo. Progress is saved.

## Play

Download the zip from the releases page, unpack it and start `PuzzleGame.exe` (Windows, 64 bit). The file is not signed, so Windows may show a warning on the first start.

| Key | Action |
| --- | --- |
| Arrows or WASD | Move both figures |
| Z or Backspace | Undo |
| R | Restart the level |
| Enter or Space | Next level, once solved |
| Page Up / Page Down, or click a number | Choose a level |
| F11 | Fullscreen |

## Build

Open the folder in [Godot](https://godotengine.org) 4.7.2, or export from the command line:

```
godot --headless --path . --import
godot --headless --path . --export-release Windows build/PuzzleGame.exe
```

Create the `build` folder first. The export needs the Godot export templates.

## Code

| File | Content |
| --- | --- |
| `board.gd` | Flat and hyperbolic tile boards |
| `puzzle.gd` | Rules and solver |
| `main.gd` | Drawing and input |
| `levels.json` | Levels with their shortest solutions |
| `tools/make_levels.gd` | Searches new levels |
| `tools/test.gd` | Checks the geometry and every level |

```
godot --headless --path . -s tools/test.gd
```

Notices for Godot Engine and its components are in `THIRD_PARTY.txt`.
