# BELTBREAKER
A standalone 2D pixel-art asteroid mining and automation game. Start as a lone prospector, clear finite planetary asteroid belts, and build an industrial fleet. Eight contracts make up a complete campaign.

## Play
Open `index.html` in a modern browser. No installation, packages, server, build process, or external assets required. Alternatively, clone the repository and serve its root with `python3 -m http.server 8000`, then open http://localhost:8000.

For GitHub Pages: repository Settings → Pages → Deploy from a branch → main → / (root). The game itself requires no backend.

## Controls
| Input | Action |
|---|---|
| WASD / arrow keys | Fly |
| Hold Space | Auto-target and mine nearby rocks |
| Hold left mouse | Aim and mine |
| E | Open orbital command |
| M | Planet selection |
| R | Toggle return-to-station autopilot |
| Mouse wheel | Zoom |
| Escape | Close panel / pause |
| Touch | On-screen directional and mining controls |

## Campaign
- Eight distinct planets, each with a finite, persistent asteroid belt.
- Fourteen ore types, including legendary void crystals and ancient relics, plus rare research blueprints.
- Six switchable ship hulls, seven upgrade tracks, six modular equipment slots and ten autonomous fleet unit types. Reactor power constrains equipment. Rare blueprint research unlocks the Wraith hull, Void lance and planetary excavator.
- Physically simulated mining, ore collection, cargo transport and refinery deposits.
- Fleet operations continue on unlocked planets while the game is running.
- A belt is complete only after every asteroid is destroyed and all its ore is delivered.
- Build orbital depots, refineries and manufacturing hubs; assign fleet sector priorities and deploy carriers with support drones.
- Clearance rewards and recurring in-game royalties unlock and fund the next contract. Completing all eight belts wins the campaign.
- Local browser autosave every eight seconds and on important actions. No offline income or server-side synchronization.

## Development
The complete game is contained in index.html. HTML/CSS provide the command interface; JavaScript and Canvas 2D provide the simulation and original procedural pixel sprites. No dependencies.

Run the simulation smoke tests with Node.js 18 or later:
```sh
node tests/smoke.cjs
```
Tests use a stubbed browser environment and cover generation, manual mining, collection, selling, autonomous fleet clearance, planetary unlocking, victory, save serialization, loadouts, power constraints, depots, recurring income and canvas rendering. They are not a substitute for browser playtesting or balancing.

## Release status
Expanded campaign implementation with original procedural pixel art and fully finite asteroid belts. The current engine is HTML5 Canvas, not Godot. The planets are backdrop bodies with explorable orbital sectors, not landable worlds. Further visual polish, gameplay balancing, browser/device QA, audio production and platform packaging are not yet complete.
