# Real Driving Sim Clone Project

This is a Godot 4 project template for your 3D Driving Simulator.

## Project Structure
- `src/core/`: Game logic (Money, Time, Legal System, Challenges).
- `src/autos/`: Car physics and control scripts.
- `src/world/`: Traffic AI and Scene logic (City, Jail).
- `src/ui/`: Main Menu and Shop logic.

## How to Setup

1. **Open Godot 4**:
   - Import this project by selecting the `project.godot` file.

2. **Setup the City**:
   - Open `src/world/CityScene.tscn`.
   - Delete the placeholder floor if you have a city model.
   - Import your 3D City model (`.gltf` or `.obj`) and drag it into the scene.
   - Select the city mesh and create a "Trimesh Static Body" (Mesh -> Create Trimesh Static Body) so cars can drive on it.

3. **Setup the Player Car**:
   - Create a new Scene.
   - Add a `VehicleBody3D` node as the root.
   - Attach the `src/autos/CarController.gd` script to it.
   - Add `VehicleWheel3D` nodes for wheels and a `MeshInstance3D` for the car body.
   - Save this scene as `Car.tscn`.
   - In `project.godot`, set the Main Scene to your Main Menu (once created).

4. **Setup the Main Menu / Shop**:
   - Create a User Interface scene (Control node).
   - Attach `src/ui/MainMenu.gd`.
   - Add Buttons and Labels, and assign them to the script variables in the Inspector.

5. **Setup Traffic**:
   - Add `Path3D` nodes to your city for traffic lanes.
   - Create a Traffic Car scene (RigidBody3D or VehicleBody3D).
   - Attach `src/world/TrafficAI.gd`.
   - Assign the `target_path` in the Inspector for each traffic car instance.

## Features Implemented
- **Game Economy**: Money system, buying cars.
- **Time System**: Game days/hours scaled (fast time).
- **Legal System**: Getting tickets, getting arrested, going to jail.
- **Jail Gameplay**: Serving time, lunch time events.
- **Challenges**: Framework for Races and Police Chases.
- **SOS**: Flip car mechanic.

## Next Steps
- **Assets**: You need to download or make 3D models for cars and the city. (Check Sketchfab or Kenny Assets for free ones).
- **UI**: Design the menu visually in the Godot Editor.
