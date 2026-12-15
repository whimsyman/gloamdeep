# Gloamdeep · The Hollow King

The bell at Caerholt rings twice tonight. The second note is your voice.

[**Steam Deck and Linux x64**](https://github.com/whimsyman/gloamdeep/releases/latest/download/Gloamdeep-Linux.zip) · [**Windows x64**](https://github.com/whimsyman/gloamdeep/releases/latest/download/Gloamdeep-Windows.zip) · [All releases](https://github.com/whimsyman/gloamdeep/releases)

A first-person dungeon crawler for one to four players, rebuilt in Godot 4.7.2 from Gloamdeep v64. Explore twenty seeded floors, trade with the survivors and recover the five memories of the bell child. Play solo offline or gather a party with a room code.

![A risen guard in the Royal Crypts](docs/foe.png)

| The Hollow King | Create an adventurer | Field pack |
| --- | --- | --- |
| ![Title screen](docs/title.png) | ![Character creator](docs/create.png) | ![Inventory with 3D item previews](docs/pack.png) |

| Right-hand draw | Chain lightning | Loot sharing |
| --- | --- | --- |
| ![The left hand holds the bow at full draw](docs/bowdraw.png) | ![Lightning strikes a guard](docs/thunder.png) | ![Loot next to the field pack](docs/chest.png) |

## Play

Extract the Windows ZIP and open **Gloamdeep.exe**. The standalone executable also works on its own. This build is unsigned. For the editable version, import **project.godot** in Godot and press **F5**. The opening scene is **main.tscn**. Its scripts construct the screens, 3D rooms, models and encounters at runtime.

Choose **New Game**, select one of five save slots, then set a nametag, ancestry, calling and difficulty. Leave the seed blank for a new dungeon or share the number shown on the pause screen to replay a layout. Pilgrim is the easiest setting. Adventurer is the default.

Walk a couple of steps forward. Open the chest on the left and read the note on the right. The merchant, Edda, is behind you to your right. Press E on doors. Watch for raised stones, red books, movable torches, loose chains, grinning skulls and cracked walls. Follow the halls to the glowing portal. Check your map at intersections. A survey scroll reveals a floor, and completing Edda’s three-kill bounty adds an exit bearing to the minimap.

### Steam Deck and controllers

Extract **Gloamdeep-Linux.zip** in Desktop Mode. In Steam, add `Gloamdeep.x86_64` as a non-Steam game, choose a standard Gamepad layout, and launch it in Gaming Mode. If your extractor cleared the executable permission, enable it under Properties → Permissions. The game uses a native Linux binary. Leave the compatibility tool disabled for this build.

When the game detects Steam Deck on a fresh profile, it starts borderless with a 75% 3D scale, full-resolution interface, toggle sprint and film grain off. Existing profiles keep their settings. Display offers 40 and 45 fps caps. Try **Controller → Look response → Fine aim** for small movements, or raise the affected deadzone if a stick drifts. If Steam Input sends gyro as mouse movement, **Controls → Input device → Controller** keeps controller hints during aiming.

| Gameplay | Standard layout |
| --- | --- |
| Move, look | Left and right sticks |
| Sprint, light arrows | Click the left or right stick |
| Jump, sneak | A, B. Hold A to rise or B to dive in deep water |
| Interact, switch light | X, Y |
| Attack, guard | RT, LT. Hold RT to draw a bow, release to fire |
| Cast left, right | LB, RB |
| Next / previous carried weapon | D-pad right / left |
| Quick heal / mana | D-pad up / down |
| Pack, pause | Tap View, press Menu |
| Cycle right / left spell | Hold View and press up / down |
| Map / loadout | Hold View and press left / right |
| Signal, skills, journal, hero | Hold View and press A, B, X, Y respectively |

Hold **View** to see the shortcuts in play. Under **Settings → Controller → Customize buttons**, select an action and press the new button or trigger. The displaced action takes its old button. Menu cancels assignment. Choose **Custom** to return to your saved layout after trying a preset. Gameplay changes leave the menu controls and View shortcuts in place.

Use the D-pad or left stick in menus. A selects, B goes back and LB / RB change tabs. Choose a text field to open the controller keyboard. Menu accepts a draft and B cancels it. In the pack, X picks up a stack, A places it and B cancels the move. Y drops the selected item. In the spellbook, LT assigns a spell to the left hand and RT assigns it to the right. X clears the left hand. Disconnecting the active pad pauses solo play. The world keeps moving online.

| Hold View in play | Customize buttons |
| --- | --- |
| ![Shortcut guide at 1280×800](docs/shortcuts.png) | ![Controller settings](docs/bindings.png) |

### Keyboard and mouse

| Action | Input |
| --- | --- |
| Move and look | W A S D and mouse |
| Sprint, sneak, jump | Shift, Ctrl, Space |
| Interact, disarm a trap or revive someone | E |
| Attack or guard | Hold left mouse to swing, right mouse to guard |
| Bow and longbow | Hold left mouse to draw with your right hand, release to fire |
| Rise or dive in deep water | Space or Ctrl |
| Move a pack item | Click to pick up, click again to place, or drag between slots |
| Use or equip an item | Right-click |
| Drop an item or cancel a move | Drag outside the panel to drop, Esc to cancel |
| Switch between your light and shield or empty hand | X |
| Change weapon | 1–6 or scroll wheel |
| Cast and cycle right spells | Q and R |
| Cast and cycle left spells | Z and V |
| Light an arrow or put the flame out | Y |
| Quick heal and mana tonic | F and G |
| Open pack and loadout | Tab and I |
| Attributes and skills | C and K |
| Journal and map | J and M |
| Signal to your party | T |
| Pause or close a panel | Esc |

**Settings** is available on the title screen and during a run. Display includes vertical FOV, window mode, frame cap, resolution, antialiasing and torch brightness. Change sensitivity and inversion under Controls. Select a key binding and press a new key or mouse button to reassign it. A duplicate swaps bindings. Esc cancels. The number row and wheel are reserved for weapon selection.

The **PS2** panel has a live sample of the crypt. Disable **Lens distortion** to keep the low-resolution look with a steady image. Film grain and the whole screen effect have separate switches. Camera shake, head bob and hit flashes are under Gameplay.

### Combat and progress

- Spend stamina for a heavier hit by sprinting into a melee attack. Guard between attacks, watch for a red enemy name, and step out of blood seals before the warning circle empties.
- Ten ancestries and ten callings have different starting gear, attributes and abilities. Practice improves twelve skills. Each has a perk at rank 5 and a cap of 20. Every level raises a class attribute, improves your pools and gives two attribute points and one skill point.
- Inspect weapons, armor, a shield, a ring, an amulet, a relic and a light on the Gear tab. Select a piece to change it in the 24-slot pack. A diamond marks equipped pieces. The loadout holds weapon proficiencies, quick consumables and your spellbook. The wheel and number keys switch between weapons you carry. Each family remembers the last weapon you chose. Greatswords, greataxes and archery equipment require both hands. Switch to a one-handed weapon to raise a shield. With a bow equipped, your carried light can still illuminate the room and light arrows. Sell spare gear to Edda, Ysra or Berrin. Hitting a vendor turns them against you and closes their shop.
- Raise your guard just before a frontal hit to parry. Shields absorb more damage. Aiming a blade high, low or to the side can remove a limb, altering a foe’s movement or attacks. The Gameplay panel can hide blood and dismemberment.
- Lower your light and crouch to slip past enemies. A plate clicks underfoot before the spikes rise. Jump, disarm them, or lure pursuers across. Water slows movement, snuffs fire and conducts lightning. Aim frost at the ground to make enemies slip. A bow shot can knock a lit torch down to start a fire.
- Watch for cyan-lit stairs on flooded floors. Swim down for a hidden cache and watch your breath. Leave by the same steps. These dives are optional.
- The Harrow sometimes walks a floor between wardens. It hears sprinting and fighting. Break its line of sight, hide your light and crouch before it closes in. You can leave the floor without killing it.
- Force bolt, Cinder burst, Frost shard, Chain lightning, Healing light, Life drain, Shadow veil and Tidal hose each have a distinct gesture and effect. A cast spends the listed mana. Recovery starts after 1.35 seconds. Life drain requires a target. Assign the same offensive spell to both hands to trade higher mana cost for stronger attacks.
- Hold Tidal hose to soak a target. Follow up with lightning, frost or fire. Aim water at the ground and then cast frost on the same spot within two seconds to make a temporary wall. Fire melts the wall.
- Ready a bow and switch on your light or stand near a flame to light three arrows. Going underwater extinguishes them.
- Take a side passage marked by gold inlay to find a bell shrine. Each of the five chapters offers one memory with a choice of rewards. Revisit memories from the Journal. Finding all five changes the ending.
- There are 300 named items across 60 families and five tiers. Deeper floors favor stronger materials. Fire, venom, bleed, frost, shock, holy strikes, drain, mana recovery and finishing blows have different effects. All 90 inventory weapons use their own geometry in hand.
- Wardens guard floors 4, 8, 12, 16 and 20. The first four lead to Lowtown. Rest at the inn, store spare items, visit Harl for an upgrade, or show field notes to Orin for experience. The village is a walkable market with open stalls and exterior buildings.
- Each solo slot saves on entering a floor, every 20 seconds, and on Save & return. **Load Game** lists previous expeditions. Slot 1 reads the original native save. Each successful write keeps a previous checkpoint for recovery. Death ends only the active run. Each failed loop adds four starting health, up to twenty. Defeating Vael clears the loop bonus. Linux saves normally live under `~/.local/share/godot/app_userdata/Gloamdeep`. Windows saves live under `%APPDATA%\Godot\app_userdata\Gloamdeep`.

### Online co-op

1. The host chooses **Multiplayer → Host a party**, picks a save slot, creates a hero and copies the room code.
2. Each friend enters the code under **Multiplayer → Join party**, sets their nametag and makes a hero.
3. The host starts the expedition. Up to four people can play, including the host. Late arrivals can join a running expedition with the same code.

Use the same build. Keep the code private and use fictional names. Everyone connects outbound to a public test relay over secure WebSockets on port 8084. There is no router setup or account. Availability and latency depend on the relay and both networks. For private hosting and transport details see [the networking notes](net/README.md).

The host runs combat, loot and floor changes. Kills and gold from enemies are shared. Players take individual items from a chest, with the coins going to the first person to take loot. Friendly fire defaults to on and the host can disable it in Gameplay before starting a new expedition. Press E to revive a companion. Fallen adventurers leave a chest containing their equipped gear, pack, provisions and gold. The party can divide the contents. Take all leaves excess gear in the chest if your pack fills. The host can open the portal when everyone is alive and nearby. Menus leave the shared world running.

**Save and rejoin.** Each machine checkpoints the expedition locally every six seconds and on floor changes and departure. The host chooses **Resume party**, picks the saved expedition and shares a fresh invitation. Friends join from their existing profiles. Returning heroes keep their inventory, skills and progress even after a nametag change. The host’s copy determines the current world. A guest cannot resume as the host. There are five solo slots and five hosted slots. Guests automatically keep their five most recent campaigns. Keep your profile key private.

### Port scope

This is a native desktop remake. The original HTML is separate from this project. Browser saves do not transfer. The project also includes optional touch controls and an experimental Web export preset. The campaign uses twenty seeded floors, nine dungeon environments, four market stops and the Deathloop. The old town simulation, decorative home building and extended spell and quest systems have been simplified or replaced. Bodies use procedural low-poly rigs. Armor affects stats and changes the model alongside ancestry, class, face and dye. Earlier native saves retain the original room graph where possible. Start a new run for the full set of new encounters and hidden rooms.

## Development

| Location | Purpose |
| --- | --- |
| `main.gd` | Screen flow, lobby, save and restore |
| `game/` | Movement, simulation, rules, items, settings and sound |
| `world/` | Generation, pathfinding, texture arrays, lighting and Lowtown |
| `models/` | Procedural mesh builders, animation and materials |
| `ui/` | Custom menus, glyphs, HUD, maps and the PS2 screen shader |
| `net/` | Room codes, authenticated messages and relay transport |
| `assets/sound/forge.mjs` | Node.js generator for sound effects and ambient loops. |
| `tools/score.py` | Optional soundtrack generator using NumPy and SoundFile. Both finished tracks ship with the game. |

From the project directory, substitute your Godot 4.7.2 executable for `godot`. The Windows and Linux presets use matching x86-64 release templates. Create a build directory before exporting.

```text
godot --headless --audio-driver Dummy --import
godot --headless --audio-driver Dummy --script res://tests/controller.gd -- --verify
godot --headless --audio-driver Dummy --script res://tests/pad_menu.gd -- --verify
godot --headless --audio-driver Dummy --script res://tests/coat.gd -- --verify
godot --headless --audio-driver Dummy --script res://tests/campaign.gd -- --verify
godot --headless --audio-driver Dummy --script res://tests/interactions.gd -- --verify
godot --headless --audio-driver Dummy --script res://tests/encounters.gd -- --verify
godot --headless --audio-driver Dummy --script res://tests/co_op.gd -- --verify
godot --headless --audio-driver Dummy --script res://world/test_dungeon.gd
godot --headless --audio-driver Dummy --script res://world/test_layers.gd
godot --headless --audio-driver Dummy --script res://world/test_annexes.gd
godot --headless --audio-driver Dummy --script res://world/test_legacy.gd
godot --headless --audio-driver Dummy --script res://world/test_pilgrimage.gd
godot --headless --audio-driver Dummy --script res://world/test_town.gd
godot --headless --audio-driver Dummy --script res://world/test_loot.gd
godot --headless --audio-driver Dummy --script res://models/test_models.gd
godot --headless --audio-driver Dummy --script res://net/state_test.gd
godot --headless --audio-driver Dummy --export-release Windows build/Gloamdeep.exe
godot --headless --audio-driver Dummy --export-release Linux build/Gloamdeep.x86_64
python tools/package_deck.py
```

The controller tests inject gamepad events into Godot. Layouts were inspected at 1280×720 and 1280×800. Physical Deck testing is still pending. The campaign test stages encounters and skips travel to check progression, menus, save data and the ending. The co-op test runs two game instances on one computer with synthetic profiles and a simulated relay. Append `--live-relay` after `--verify` to test over the Internet. The render, showcase and model gallery scripts require a graphics display to capture previews in `.godot/`. `tests/bake_icons.gd` renders the 300 inventory models into one transparent atlas. Run it with the editor binary, a graphics display and `-- --verify` when the loot geometry changes.

### Credits

Gloamdeep’s setting, names and original campaign come from the supplied game. The title illustration was generated with AI for this project. The PS2 sample is an in-engine render. Characters, enemies, items, terrain, music and pixel glyphs are generated from the included project code. The fonts are Pirata One, Cinzel and Alegreya Sans from Google Fonts under the SIL Open Font License. Their notices and the Godot engine and third-party notices are included in `assets/`.
