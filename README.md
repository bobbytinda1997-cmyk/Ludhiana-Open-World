# LUDHIANA: CITY ROADS — v0.7
An original native 3D open-world prototype in Godot Engine. Explore a fictionalized, Ludhiana-inspired Punjab city and countryside with third-person walking, driving, traffic, pedestrians, day/night, and delivery jobs.

## v0.7 • Tea break and elevated road

Choose **Ludhiana Drive** and walk about 12 metres along the pavement to the red cart. Press E or Use once to buy a Rs. 20 chai. Watch the vendor pour and your character take a sip. The green cart offers Rs. 35 lassi. The timed actions use a two-joint arm solver with an animated cup and temporarily take over movement and camera control.

Choose **Elevated Road** (native flag `--flyover`) to start in the coupe at the western ramp. The turquoise line on the map shows the playable 2.47 km section. The span follows the general alignment of the paired bridge-tagged trunk ways near Ferozepur Road. Its supports, ramps, height, lane widths and styling are game approximations. The remaining real-world corridor is not fully elevated in the game. Reference material includes the [NHAI corridor plan](https://nhai.gov.in/nhai/Doc/20dec16/6-PlanandProfile.pdf) and [local coverage of the service lanes](https://www.hindustantimes.com/cities/chandigarh-news/elevated-road-from-octroi-post-on-ferozepur-road-on-verka-plant-side-now-open-to-public-101648582234411-amp.html).

## v0.6 • Ludhiana Drive

[Play in a browser](https://ludhiana-city-roads.vercel.app/?v=07). Choose Ludhiana Drive for mapped roads, or City Stories for the original game. The web title screen offers night start, mute and reduced shadows. For native Drive use `godot -- --roads`. Run `godot --headless -- --roads --test-drive` after import to check mapped travel, braking, entry, the map and a stall transaction. Use a test profile for smoke tests.

Drive starts on the Ferozepur Road corridor. E enters the red coupe. 1–3 offer trips from the starting area to Mall Road, Gill Road or Chandigarh Road. 4 starts the eastbound sprint. M shows the major routes, while the minimap includes smaller roads. R returns to a nearby road. The target line shows direction, not turn-by-turn directions.

On foot, walk to the coloured carts near spawn and press E (Use on mobile) to buy chai, lassi or fruit for a temporary sprint boost. New profiles start with Rs. 150 of game currency. Other buildings and storefronts are scenery. Three character meshes share the animated skeleton and use the CC0 head source credited below.

### Map data and limits

[© OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/). The derived street database [assets/streets.bin](assets/streets.bin) is available under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The source tiles were OpenFreeMap planet 20261227_080001_pt, zoom 13, x 5820–5824 and y 3353–3357. See [the conversion script](tools/build_roads.py) for the simplification, metric conversion, segment indexing and procedural placement rules.

The driveable boundary is a 20 km square. Road centre lines are simplified, with estimated widths. The map omits some small streets and flattens most overpasses, so it is unsuitable for navigation. Building locations, heights, storefronts, trees and game activities are fictional. Traffic follows nearby road lines and can take wrong turns. Signal simulation is in City Stories. Some roads may overlap on divided highways.

## Street patrol update
The Clock Tower neighborhood now has market stalls, utility cables, working signals, more pedestrians and striped curbs. Player and pedestrian models feature jointed legs, shaped clothing and faces. Passenger cars have custom silhouettes and wheel details.

Watch the flashing minimap dot. Driving above 80 km/h for over 1.25 seconds or a hard impact can start a pursuit. Repeated violations raise the wanted level to three. Stop near the patrol for 2.5 seconds to pay up to Rs. 150 per level, limited by your game balance. Keep over 68 m ahead for seven seconds to lose the patrol. The patrol uses a simplified trail-following simulation and can sometimes get stuck in traffic.

## Browser play and Vercel hosting

[Import this repository into Vercel](https://vercel.com/new/clone?repository-url=https%3A%2F%2Fgithub.com%2Fbobbytinda1997-cmyk%2FLudhiana-Open-World)

To track updates to this repository, select it in Vercel's **Import Git Repository** screen. Keep the root directory at the repository root. The included vercel.json runs python3 build_web.py and publishes dist. The build downloads the official Godot 4.8 editor and single-threaded web template and verifies their hashes. For a local web build on Linux x86-64, run `python3 build_web.py` followed by `python3 -m http.server 8080 -d dist`.

Use a WebGL 2 browser. Click the game to look around with your mouse. Press E to enter the 458 Italia and 1 to start a courier job. On a phone, rotate to landscape and use the touch buttons. The web edition reduces view distance and limits shadows to nearby streets for performance. Game progress stays in this browser on this device.

## Play on Windows (no coding necessary)
1. Extract this ZIP to a folder (do not run it from inside the ZIP).
2. Install or download **Godot Engine 4.8** from https://godotengine.org/download/ . This is a free game engine. The standard version is sufficient; .NET is not required.
3. Open Godot's Project Manager, choose **Import**, select `Ludhiana_Open_World/project.godot`, and open the project.
4. Press **F6** if Main.tscn is open, or **F5** to run the whole game. The game opens directly into free roam.

Alternatively, put the Godot executable in this project folder as `Godot.exe`, or on your PATH, then double-click `Play_Windows.bat`.

The initial scene generates the closest nine city tiles immediately and continues streaming more tiles while you play. A modest delay on first launch can occur. GL Compatibility is selected for broader Windows GPU support.

## City Stories (classic) includes
- Approximately **6 km × 6 km of explorable procedural terrain (36 km²)**, bounded by +/- 3 km in both directions, with continuous chunk streaming.
- Ludhiana-inspired districts: Old Ludhiana/Clock Tower, Model Town, Sarabha Nagar, PAU-inspired green campus, Ferozepur Road, Industrial Area, railway junction, South City, Sahnewal-inspired airfield, and Punjab farmland.
- Roads with left-hand traffic, zebra crossings, sidewalks, a drivable flyover, street trees, shop fronts, industrial warehouses, residential properties, and an open roadside fuel plaza.
- Eight original vehicle categories: hatchback, sedan, SUV, auto rickshaw, scooter, tractor, goods truck, city bus. All can be driven if you find them parked (traffic vehicles must be stopped before you can enter). Vehicles have different size, speed, acceleration and steering parameters.
- Third-person walking, sprinting, jumping, collision, orbiting follow camera, enter/exit vehicles, basic arcade driving, braking, synthetic horn, time-of-day changes, and headlights after dark.
- AI lane-following traffic, animated walking pedestrians, live minimap, full world map, discovery notices, and three repeatable driving jobs.
- Job earnings and completed job count save locally in Godot's user-data folder. All source scripts and original procedural geometry are editable.

## Controls
| Key | Action |
|---|---|
| WASD / Arrow keys | Move / accelerate, reverse, steer |
| Mouse | Orbit camera |
| Shift | Sprint while walking |
| Space | Jump while walking / brake while driving |
| E | Enter a nearby parked or stopped vehicle; exit once stopped |
| C | Change camera distance |
| M | Open/close the city map |
| 1 | Clock Tower Courier (₹850) |
| 2 | Factory Supply Run (₹1,300) |
| 3 | Airport Express (₹1,800) |
| X | Cancel active job |
| H | Vehicle horn |
| T | Advance time of day by 4 hours |
| L | Toggle automatic nighttime headlights |
| R | Recover to the nearest road |
| F1 | Show/hide controls panel |
| Esc | Pause/resume; releases captured mouse |

### Your first job
At spawn, the red 458 Italia is nearby. Press **E** to enter it. Press **1** for the Clock Tower Courier job. Drive to the yellow marker near the clock tower, collect the parcel automatically within 17 m, then follow the yellow objective on the minimap to Model Town. Stay in a vehicle for delivery. Press **M** for the whole map. Complete more jobs to earn rupees.

## Source and verification
- `Main.tscn` — game entry scene
- `scripts/game.gd` — game, player, vehicle spawning, AI, jobs, save, lighting, HUD and test
- `scripts/city.gd` — deterministic world generator, districts, original street architecture, batching and chunk streaming
- `scripts/vehicle.gd` — vehicle models/handling
- `scripts/visual.gd` — geometry and pedestrian models
- `scripts/map_view.gd` — live minimap and world map

The native project was parsed and tested with Godot 4.8. The headless smoke test verifies generated city tiles, car entry and exit, actual vehicle movement, eight vehicle models, delivery triggers, distant chunk streaming, and map toggle. A normal headless run also completed for 300 frames without runtime errors. A full interactive graphical playtest and performance benchmark on Windows have not been carried out.

Developer test (optional):
```sh
godot --headless --path Ludhiana_Open_World -- --smoke-test
```
The test creates a temporary game reward then restores the saved balance and job count.

## Important scope and limitations
This is **v0.7, a playable indie build**, not a finished AAA game. The City Stories street plan is a fictionalized grid inspired by district names, NOT a verified reproduction of real Ludhiana streets or exact landmark architecture. Building and vehicle meshes are procedural, stylized 3D placeholders, not high-fidelity art or real licensed vehicle brands. Building interiors, complex vehicle damage, traffic signals/realistic routing, advanced combat, multiplayer and voice acting are not implemented. Most buildings are collision-enabled facades; the fuel plaza, roads and city grounds are explorable. NPC traffic is simple lane-following rather than a full GTA-style traffic simulation. Performance depends on hardware.

The project uses original code, geometry, fictional shop signs and synthetic sound effects; it does not include GTA maps, logos, characters, music or assets. No soundtrack is included. Godot is a separate engine under its own license. This ZIP contains the game project/source, not a precompiled Windows executable; a Windows build requires matching Godot Windows export templates.

## Next development milestones
1. Replace the fictional road grid with a licensed open geospatial map of Ludhiana, including real road geometry, verified elevation and land-use data.
2. Build a small photorealistic vertical slice with custom architecture, vegetation, road materials and authentic vehicle models.
3. Expand NPC behaviour, intersections, day/night street lighting, vehicles, traffic incidents, economy and accessible interiors.
4. Optimize chunks/LOD, animations and performance, then export a proper Windows executable.

## Graphics update
Play at https://ludhiana-city-roads.vercel.app/ . Press V for an unobstructed camera view and V again to restore the HUD. Use C to switch viewing distance. F1 reveals the control guide.

The compressed texture maps and panorama in assets/surfaces are based on these CC0 [Poly Haven assets](https://polyhaven.com/license):
- [Asphalt 02](https://polyhaven.com/a/asphalt_02)
- [Pavement 02](https://polyhaven.com/a/pavement_02)
- [Plastered Wall 02](https://polyhaven.com/a/plastered_wall_02)
- [Red Brick](https://polyhaven.com/a/red_brick)
- [Kloofendal 48d Partly Cloudy Pure Sky](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky)

The street layout, traffic and lighting are original game elements. This is an artistic interpretation of Ludhiana.

## v0.4 • PB 10 Flyover Circuit

Press E to enter the red coupe, then 4 (Race on touch). Drive through the start gantry near the first intersection. Turn west, cross the flyover on the raised deck, turn south, head east and return north through the finish. The clock starts at the first gate. Clear the eight remaining gates in order. Finish within 80 seconds for Rs. 3,500 or within 110 seconds for Rs. 2,200. Other finishes earn Rs. 1,200. Best time and cash save locally. Press 4 again or X to cancel. Recovery, changing jobs and exiting the car cancel a run. Police can still pursue you during the race.

The coupe mesh adapts [Ferrari 458 Italia by vicent091036](https://sketchfab.com/models/57bf6cc56931426e87494f554df1dab6) via [three.js](https://github.com/mrdoob/three.js/blob/dev/examples/models/gltf/ferrari.glb), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Changes include mesh simplification, removing parts, revised materials, plates and wheel animation. The playable character uses a head adapted from the [MakeHuman CC0 base mesh](https://github.com/makehumancommunity/makehuman/blob/master/makehuman/data/3dobjs/base.obj) with original clothing, skeleton and procedural animation.

## v0.5 • Street life

- Cars approach signalized junctions in left-hand traffic, brake and queue, and yield to pedestrians in the player lane. Signals have green, amber and all-red clearance phases. Civilian vehicles continue straight. The flyover, airfield and rural roads are unsignalized.
- Walkers share the player's rig with variations in size and clothing. Honk with H or the Horn button to make nearby walkers hurry. During pursuit, police lights flash and the patrol can collide with traffic.
- T advances four hours. At night, warm window lights and street lighting switch on. L toggles your vehicle's night beam.
- Park your 458 in the turquoise bay at Gill Motors near spawn. With no race or pursuit active, press G to spend Rs. 500 of in-game cash once and unlock six finishes. Press G again to cycle. Ownership, colour and balance save in this browser.
- On mobile open More for Paint, Time, Camera, Lights, jobs, Sprint and Reset. Close hides those buttons.
