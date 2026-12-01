# Miner's Gems

**Miner's Gems** is a 2D mining platformer made with Godot. Guide the miner through a rocky landscape, climb cliffs, avoid dangerous falls, and collect every crystal to complete the level.

## Features

- Hand-drawn miner, crystal, and cave artwork
- Platforming with running, jumping, and wall climbing
- Climb up and descend vertical rock faces
- Health system with damage from long falls
- Healing plants placed throughout the level
- Crystal collection progress and a level-complete screen
- Framed title screen with a controls guide

## Controls

| Key | Action |
| --- | --- |
| A / D | Move left / right |
| W | Climb up a wall |
| S | Climb down a wall |
| Space | Jump. At the base of a wall, press Space to jump; then use W/S to climb. In midair against a wall, Space performs a wall jump. |
| E | Grab or release the nearby horizontal rope. Use A/D to move along it; press E, S, or Space to let go. |

## PlayStation controller

Turn on **PlayStation controller** in the title menu before starting the level. Connect a PlayStation controller to the computer; Godot detects it as a gamepad.

| Controller | Action |
| --- | --- |
| Left stick or D-pad | Move and climb |
| Cross (✕) | Jump / wall jump; release the rope |
| Triangle (△) | Grab or release the nearby rope |

The controller option is saved between runs. The gamepad button mapping follows Godot's standard controller layout; depending on your connection method, the OS may expose a PlayStation controller as a generic gamepad.

## Objective

Collect all the crystals in the level. Watch your health: long falls cause damage, and healing plants restore health. The level-complete screen appears after the last crystal is collected.

## Run the game

1. Install [Godot Engine 4.7](https://godotengine.org/).
2. Clone or download this repository.
3. Open `project.godot` in Godot.
4. Press **F5** to run the project.

## Built with

- [Godot Engine 4.7](https://godotengine.org/)
- GDScript
