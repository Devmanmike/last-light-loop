# Last Light Loop

A 3D time-loop game made in Godot 4.3. Halden Falls lives the same day over and over. At **6:00 PM** a missile leaves the silo north of town and everything ends in a white flash. Then you wake up at home again, and only you remember.

**Play:** https://devmanmike.github.io/last-light-loop/

## Features
- A small low-poly town with 8 people who move around on hourly schedules (diner, store, town hall, police, radio station, clinic, park, pier, the silo and an old shelter)
- An in-game clock from 7:00 AM to 6:00 PM, about 11 real minutes per day. Then the nuke goes off (flash, mushroom cloud, shockwave), the loop summary appears, and the day resets
- **Kept across loops:** Echoes (points), upgrades, clues and endings. **Reset every loop:** the town, people, items and doors
- **Echoes:** 5 errands, 3 timed accidents to stop (10 AM, 1 PM, 4 PM), 12 Echo Shards (some on rooftops), evidence finds and a survival bonus
- **Clues journal:** 15 clues (door codes, schedules, key locations, evidence) that stay unlocked forever
- **Time powers** (one upgradeable meter): rewind about 5 s, slow-mo, skip to the next hour
- **14 upgrades** in the between-loops shop: Fleet Feet, Bigger Battery, Quick Charge, Long Rewind, Thrifty Slow-mo, Second Wind, Deep Pockets, Old Bicycle, Town Map, Hunch Compass, Lockpick Set, Early Bird, Spring Shoes and Echo Amplifier
- **5 endings** and an endings board: Stop the Launch, Bunker Escape, Expose the Conspirator, Be the Light (dark) and Gone Fishing (secret)
- A main menu, pause menu, journal, and progress saved automatically to user:// (IndexedDB in the browser)
- Keyboard and mouse, gamepad, and basic touch controls

## Controls
| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Move / Look | WASD / Mouse | Left stick / Right stick |
| Sprint | Shift | B (or L3) |
| Jump | Space | A |
| Talk / Use | E | X |
| Rewind | R | LB |
| Slow-mo (toggle) | Q | RB |
| Skip to next hour | T | Y |
| Bike (once bought) | F | D-pad down |
| Journal | J or Tab | Back |
| Pause | Esc or P | Start |

## Debug / testing
- `?debug=1` makes each in-game hour 8 seconds long (`&hour=N` to change it) and turns on these hotkeys: **8** = jump to 6 PM (forces the nuke), **9** = +500 Echoes, **7** = trigger the Stop the Launch ending, **6** = learn all clues, **5** = next hour. `&at=x,z&yaw=r` sets where you spawn.
- Headless self-test of every ending's clue chain: `godot --headless --path . -- selftest=1 fresh=1 nosave=1 debug=1 hour=2`
- Browser flow test: `node tools/flow.cjs "<url>?debug=1" <outDir> "press:Enter;wait:2000;shot:town;press:8;..."`

## Build
Godot 4.3, Compatibility renderer, single-threaded web export (no COOP/COEP headers needed, so it runs on GitHub Pages):
```
godot --headless --path . --export-release "Web" docs/index.html
```
GitHub Pages serves `/docs` from `main`.
