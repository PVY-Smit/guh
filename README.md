# auuuh

Top-down 2D zombie survival game built with Godot 4.6.

## Setup

1. Install [Godot 4.6](https://godotengine.org/download/) (standard, not .NET)
2. Clone/download this repo
3. Open Godot, click **Import**, navigate to this folder, select `project.godot`
4. Hit **F5** to run — you should see the character on a dark grid

## Controls

| Action | Key |
|--------|-----|
| Move | WASD |
| Attack | Space / Left Click |
| Interact | E |

## Project Structure

```
Scenes/          Scene files (.tscn)
  Main.tscn        Main game scene (grid floor + player)
  Player.tscn      Player (CharacterBody2D + sprite + collision + camera)
Scripts/         GDScript files (.gd)
  player.gd        Player movement & sprite sheet animation
  grid_floor.gd    Debug grid background (delete when real tilemap is added)
Character/       Player sprite sheets
  Main/            Body sprites (Idle, Run, Death, Punch, Pick-up)
  Bat/             Bat weapon sprites
  Guns/            Gun, Pistol, Shotgun sprites + bullets + fire effects
  Helmet/          Helmet overlay sprites
Enemies/         Enemy sprite sheets
  Zombie_Small/    Small zombie (idle, walk, attack, death)
  Zombie_Big/      Big zombie
  Zombie_Axe/      Axe zombie
  Shot/            Projectile effects
Tiles/           Tileset images
  Background_*.png   Ground tilesets (Green, Dark-Green, Bleak-Yellow)
  Brick-Wall_TileSet.png, Roof_TileSet.png, Iron-Fence_TileSet.png, etc.
  Buildings/       Building tile pieces
  Wire-Fence/      Fence tiles
Objects/         World object sprites
  Buildable/       Barricades, sandbags, etc.
  Container/       Crates, lockers
  Pickable/        Ammo, medkits, items
  Nature/          Trees, bushes
  Vehicles/        Cars, trucks
  Buildings/       Doors, walls
  Windows/         Window variants
UI/              UI sprites
  HP/              Health bar
  Hunger/          Hunger bar
  Inventory/       Inventory slots
  Bullet Indicators/  Ammo display
  Crafting/        Crafting menu elements
  Menu/            Menu buttons
```

## Sprite Sheet Convention

All sprite sheets follow the naming pattern:

```
Name_Direction_Action-SheetN.png
```

- **Direction**: `down`, `up`, `side` (right), `side-left`
- **SheetN**: N = number of horizontal frames (e.g. Sheet6 = 6 frames)
- Separate `_no-hands` and `Hands_` variants exist for layered character rendering

## Display Settings

- Viewport: 640x360 (pixel art)
- Window: 1280x720 (2x scale)
- Texture filter: Nearest (no blur)
- Stretch mode: canvas_items

To zoom in more, lower the viewport size in Project Settings > Display > Window.

## Next Steps

- [ ] Build a tilemap level using the `Tiles/` assets
- [ ] Add enemy scenes with AI (chase/attack)
- [ ] Wire up attack animations and hitboxes
- [ ] Add pickable items and inventory
- [ ] Add HP/hunger UI
- [ ] Add gun mechanics (shoot, reload, ammo)
