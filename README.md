# Touch Beaters

![A battered turquoise coupe and a mud-covered 4x4 in the sunset](art/title.webp)

**Built cheap. Driven hard.** A five-car dirt racing game from Mundy Morning Studios, made in Godot 4.7.2. Pick a ride in the Boneyard and take it from Valdosta to Grand Junction. All five cars are available on the first launch. The prices in the classifieds are part of the cars' stories.

## Your first heat

Open **Garage → View Lineup** to compare the five race bodies at the same scale. Toggle **Lights** to see the twin lamps on #71 and the pop-ups on #82. Tap a car for its portrait, ad and upgrades. During a circuit you can still inspect the lineup, but the driver stays with the same car for all five stops.

Tap **Let's Race → Quick Race → Start Race**. The gold ring follows your car. Gas is automatic. Tap the arrows to turn relative to the driver's seat. In particular, a left turn points up when your car is moving right. Release to let the default assist help with the bend.

- Tap **Boost** when the countdown turns gold for a free launch. During a race, one full bar buys a burst. Hit rivals, collect lightning bolts, land jumps or hold a slide to recharge.
- Hold **Drift** to scrub speed and rotate into a bend. Release before accelerating out. A muddy patch will steal speed.
- Start with two bombs. Collect the purple pickups or visit **Garage → Bombs** to buy more for $25 each. You can carry 99 across all cars. **Max** selects the most you can afford and carry. Check the total, then tap **Buy**.
- Tap **Blast** or press **B** when the button turns purple. Rivals within about three car lengths lose power for 1.2 seconds. You can still bump them. Blasts take 4.5 seconds to recharge. Tapping without a target costs nothing. Ghost Run has no bombs.
- A hit transfers momentum. Steel helps hold your line, tires improve bite and the hot cam raises top speed. Spend winnings at the pit stop between heats. Upgrades stay with that chassis.
- Tap **Close** to follow the pack with a minimap. Tap **Wide** for the whole track. You can turn off steering assist or change the pace in Options.
- Desktop controls use A and D or the arrow keys, Down or S to drift, Space for boost, C for the camera, P or Escape to pause and Enter to advance.

## A Saturday night circuit

| Stop | Race | One-time $200 bounty |
| --- | --- | --- |
| Valdosta, GA | Azalea Downs, red clay tri-oval | Make contact seven times |
| Butte, MT | Copper Hill, mine headframes at dusk | Land seven jumps |
| Dothan, AL | Peanut Panic, a fairground figure eight | Trade paint in the crossing |
| Barre, VT | Granite Cut, quarry switchbacks | Accumulate a second of drift |
| Grand Junction, CO | Red Rock Run, desert jumps | Fire five boosts |

The towns inspire fictional courses. A circuit awards 10, 7, 5, 3 and 1 point in finishing order. Cars still racing when you finish are ranked by distance. Most points wins the Golden Piston and $500. Ties go to the driver with more wins, then the better finish in the last heat. The game saves between rounds. Resetting a circuit keeps parts, cash and records. Ghost Run is a one-lap time trial against your own best drive for that town and chassis.

## Bring a car from home

Select a chassis in **Garage → Build My Car**. Type a number from one to three digits, including leading zeros, or tap + and −. Pick a swatch or drag hue, saturation and brightness. The door and roof update as you edit. Tap **Save My Car** to keep your changes. During a race, choose **Pause → Paint & Number → Save & Race** to return to the same spot. Cancel with the back arrow.

Each saved car can appear in the lineup, including when a rival drives it. Choose **Use Stock** to put its factory paint and number back. **Use Mine** restores your build.

An optional JPG, PNG or WebP up to 24 MiB can supply your garage portrait and starting color. On iPhone, first save it to the Touch Beaters folder in Files. A brightly lit side shot with paint near the center works best. The game matches similar colors in the photo and puts a numbered plate in the corner. For the actual shape of your car on the track, import a transparent overhead PNG, tightly framed with the hood pointing up. Use **Race the Cutout** to add your number to its roof. Handling and collision shape follow the donor chassis. Each chassis has one custom slot. Artwork stays on your device.

## Build and test

Open `project.godot` with the standard Godot 4.7.2 editor. Use matching official export templates. Android uses a JDK 17 and the Android SDK. iOS uses Xcode 26. The GitHub workflows create test artifacts and don't upload to stores.

```sh
godot --headless --import
godot --headless --script tests/sim.gd
bash tests/verify.sh
mkdir -p build/ios
godot --headless --export-debug Android build/Touch-Beaters.apk
godot --headless --export-release iOS build/ios/Beaters.ipa
```

The Android preset targets ARM64. The workflow also generates a separate x86_64 build for emulator testing. CI creates an ephemeral debug key. Keep a single private development key outside the repo for upgrade installs on the same phone. Builds from different keys cannot update one another in place. Uninstalling clears local saves.

The iOS preset exports an Xcode project. The iOS workflow compiles and packages a device IPA without distribution signing. For a physical device, set an authorized team in Xcode, choose the correct provisioning profile and sign the app. The team string in the preset is a placeholder. The Godot 4.7.2 simulator library in this release contains x86_64 objects. The iPhone build uses ARM64.

The gameplay suite runs 75 scripted three-lap heats across all five cars, courses and difficulty levels. It also exercises contact, airborne separation, crossing continuity, multi-touch input, custom car saving, upgrade prices, five-stop standings and ghost replay. Use the shell runner for an isolated save directory. For screen checks on a desktop with a display, run the following from the project root with a fresh profile.

```sh
mkdir -p build/captures
XDG_DATA_HOME="$PWD/build/qa" CAPTURE_PATH="$PWD/build/captures" godot --resolution 1560x720 --script tests/screens.gd -- --smoke
```

See [the content guide](docs/CONTENT.md) to reskin a car, change a landmark or add a new stop.

## Credits

Mundy Morning Studios. Original car and town illustrations and an original instrumental soundtrack made for this project. Runtime sound effects are synthesized in `game/sound.gd`. The game uses [Godot Engine](https://godotengine.org/license/). Font licenses for Barlow Condensed, Bebas Neue and Caveat are in the individual font folders.
