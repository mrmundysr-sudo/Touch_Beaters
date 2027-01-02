# The pit crew's art guide

The catalogs in `data/` are the content source. Keep the old IDs and order when updating a released build. The save uses IDs for parts, builds and best times, plus array positions for the current car and next stop. Back up test saves before changing those positions.

## Swap artwork

Use the same path and image format to replace an asset. Leave its Godot import metadata in place. Reimport with the editor before exporting. Color, transparency, silhouette and legibility matter more than adding detail below the size of a pixel on the track.

| File | Contract |
| --- | --- |
| `art/title.webp` | A 2:1 landscape cover with the logo in the top left. Leave the lower left clear for controls. |
| `art/icon.png` | Opaque 1024 px square with the subject away from the corners |
| Numbered and named `art/cars/card*.webp` portraits | Square garage portraits, roughly 512 px. Leave space for the number at top left. |
| `art/cars/card5.webp` | Golden Piston artwork for the winner. This file is reserved. |
| All `art/cars/roof*.webp` bodies | Transparent, tightly cropped overhead bodies. Point the nose up and center the car. Keep its proportions. Aim for 350–480 px high for the lineup. Enable mipmaps. |
| `art/towns/view0.webp` through `view12.webp` | Panoramic town illustrations. The same file appears in race selection and on the horizon. |
| `art/props/sheet.webp` | Transparent square atlas with a 4 by 4 grid in row order, indexed from zero |
| `art/props/tour.webp` | Transparent 4 by 4 atlas with two town props per new stop, indexed 16 to 31 |
| `art/market/steel.webp` | 2 by 2 sheet with the three armor kits and a welding helmet |
| `audio/clay.ogg` | Looping stereo garage and track music. Keep headroom for the engine and impacts. |

The atlas rows are summer tree, pines, maple and cactus in row one. Row two contains the fair tent, water tower, granite and mesa. Row three contains the camper, crowd, headframe and barn. Row four contains lights, tires, azaleas and a peanut mascot.

## Add a beater

1. Copy an entry in `data/cars.json` and append it. Choose a unique lowercase ID and race number. Use fresh stems such as `card_rambler` and `roof_rambler` for the portrait and body. Store the corresponding WebPs in `art/cars/`. No extension goes in the catalog.
2. Set the six-digit paint color, short name, category, classified price and two-line ad. Keep each line under about 36 characters.
3. Tune speed, bite and mass on a 1 to 10 scale. Bite increases steering, grip and acceleration. Mass helps win shoving matches and costs acceleration. Pitch controls the engine note.
4. Set `race_length` to the illustrated bumper-to-bumper length in track units. The default is 50. The artist can use 40–60, with a maximum width of 32. The texture sets the aspect ratio. Shadow, ghost, damage, tire marks and paint preview follow the drawing. Physics use the common contact model for every car.
5. Set `lamps` to place the lights. The type can be `round`, `twins`, `popup` or `beam`. The x value measures the distance from the centerline to one light as a fraction of width. The y value measures from the top as a fraction of height. Switch on **Lights** in **View Lineup** to check both positions. Custom cutouts get beams only.
6. For fine chrome that vanishes in the wide camera, add a `brightwork` polyline of normalized [x, y] points measured from the image's top left. See #71 for the V down its rear deck. Adjust or remove it when swapping artwork. User cutouts automatically skip this detail.
7. Add the model ID to `data/paint.json`. The paint shader matches the hue of the catalog paint or the optional hex `key` in this file. Use artwork with unnumbered doors and roofs when possible.
8. Test both garage views, the paint editor and a full grid. The garage displays five choices per page. A race fields the player and four rivals.

### Door and roof coordinates

The editor renders two textures when the driver changes the paint or number. After saving, it builds mipmaps once for sharp details on the track. The source artwork stays intact. Each profile stores its number as a string so that 7, 07 and 007 remain distinct.

- For the portrait, measure in a 435 by 435 square. Use `shell` for the body outline and `preserve` for windows, lights or other areas where the original ink should stay. Each polygon is a flat list of alternating x and y values in perimeter order. Avoid crossing edges.
- Place the `door` plate using three x and y pairs in top-left, top-right, bottom-left order. Fit the plate over the original number. The fourth corner follows the slope of the first three.
- For the overhead, measure against a 200 by 400 reference. Set `roof` to the left, top, right and bottom around the number. Leave both vertical edges on clean paint. The shader extends those two strips across the factory number and the editor draws the new digits on top.

### Bomb balance

The garage stores the shared stock, caps purchases at 99 and charges in-game cash. `game/heat.gd` defines the radius, cooldown, stun duration and random pickup placement. Each half of a lap gets one shared charge. It moves 6.5 to 10 seconds after collection or expiry. The nearest eligible car wins a contested pickup. A rival holds one at a time, signals an attack with a fuse, then checks range again. During recovery a driver gets another 1.65 seconds of blast immunity. Ghost Run skips bomb simulation.

The kit table in `game/armor.gd` controls mass, drag, mitigation and wear. The heat holds the garage plate dictionary by reference. A blast marks it dirty so `main.gd` saves the new condition before the result. Drivers may have `weld`, `wear` or `recover` multipliers. Prices are rounded to the nearest $5.

### Satellite and race tuning

- The weapon lock uses cumulative distance on the unwrapped road. Only a rival leading at the moment of launch is eligible. Store its grid ID for the flight. Keep damage in `Heat.stall` and eligibility in `Heat.protected_from_hit` so both weapons share armor, fuse interruption and recovery.
- A new garage receives one missile when profile defaults merge. The flight clock advances at 60 Hz. Any stock or steel change saves on its physics tick. The HUD uses the fixed thumb positions and adapts the space between them to fit the missile and speedometer or map.
- For a repeatable comparison run `godot --headless --script tests/balance.gd`. It runs the fastest starter on 13 tracks at each pace, with a seven-win record in ten starts, two bombs, and no missiles. Compare the same seeds and inputs. Report simulated wins separately from player feedback. The printed amount includes pace and stunts, before bounties, stakes or driver bonuses.
- Catalog test laps hold a separate stock heat and restore the previous result on return. They must never call `tally()`. See `tests/orbital.gd` for isolation and fit checks.

## Add a driver, part, problem or seller

- `data/cast.json` holds the drivers. Put a square portrait in `art/cast/` named for the ID. `town` is a track ID, `car` is the chassis they start in, and `paint` and `number` are their livery. `taste` is the part slot they overpay for, and a `greed` above 1 means they want more than an even deal. Keep `hits` lines under about 24 characters. The grid needs at least five drivers. The picker shows two per town in track order.
- `data/parts.json` holds the parts. Effects are speed in track units per second, grip in bite points, mass, launch as a fraction of acceleration, nitro in seconds, land as boost per landing and mud from 0 to 1. A part gives half its effect when worn out.
- `data/faults.json` holds the repairs. Effects use the same keys with negative numbers. `cost` scales with the car's price.
- `data/market.json` holds sellers and ad copy. The number beside each seller is the lowest share of the asking price they tend to accept.
- `art/market/parts.webp` is a 3 by 2 sheet in slot order: engine, gearbox, tires, shocks, nitro, bumper.

A car added to `data/cars.json` shows up on Touchlist by itself. Set `gain` in `data/paint.json` above 1 for dark factory paint, or `pale_roof` when the roof is cream.

## Add a town

1. Append a track in `data/tracks.json`. Give it an ID and panorama stem. Set the short labels, color palette, sign copy and one-line driving tip.
2. Place points along the centerline in travel order on a 1280 by 720 canvas. The first point is the finish stripe. The normal grid spans 110 units behind the line. Leave that space clear. The curve closes automatically. Avoid duplicating the first point. Leave clearance above the lower controls at y=606 and below the instrument panel at y=75.
3. Start with a width of 120. Allow one width between unrelated sections, except at deliberate intersections. Add an array of [x, y] entries in `crossings` for deliberate intersections. Trace the center twice in the route. The road helper opens the rails, clears pickups and recognizes hits on either branch. Set `night` to true for headlights.
4. Place jumps at fractions of a lap. Set mud and cans as pairs of lap fraction and signed offset from center. Positive offsets move to the driver's right. Prop entries give the atlas index, center x, center y and size. Board coordinates are the center of the infield sign. The grass array lists repeated decoration indices.
5. Set a bounty description, a numeric goal and a matching counter from the heat model. Existing counters include hits, landings, cross_hits, slide in seconds, shots and bottles. The circuit uses catalog order. New tours snapshot the catalog length. Add exactly two consecutive drivers in cast order per track. The driver picker shows five towns per page. Map a track ID to a part ID in `LOCAL_PARTS` for a featured local listing.
6. Keep the expected roster total in `tests/gameplay.gd` up to date. Reimport, run the simulation and check both camera modes. Review every jump, pickup and sign from the driver's perspective. For a reshaped course use a new ID to prevent obsolete ghost paths from appearing.

## Where gameplay lives

- `game/road.gd` samples the route by distance and tracks the local segment through a crossing.
- `game/heat.gd` simulates fixed 60 Hz driving, AI, contact, boosts and results.
- `game/arena.gd` draws the stationary track and infield. `game/field.gd` draws cars, pickups, trails, ghost and debris.
- `game/main.gd` coordinates touch, the camera, race states, awards and the circuit.
- `game/garage.gd` manages local builds, upgrades and the profile backup.
- `game/market.gd` runs the Touchlist economy, watch list, rivals, trades and bets. The dealer separates an offer preview from the committed wager. Compare driver IDs in finish order for a five-car side bet. `game/dealer.gd` handles its taps and `game/market_view.gd` draws its screens.
- `game/interface.gd` lays out menus and driving controls using the drawing helpers in `game/canvas.gd`.
