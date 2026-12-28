<p align="center">
  <img src="assets/hero.webp" alt="Scooter Fam" width="100%">
</p>

<p align="center">
  <a href="#not-known-yet"><img src="assets/pills/version.svg" alt="Version"></a>
  <a href="https://github.com/ttolerantss/ScooterFam/releases"><img src="https://img.shields.io/github/downloads/ttolerantss/ScooterFam/total?style=flat-square&amp;label=downloads&amp;color=22e8cd&amp;labelColor=0b0b0f" alt="Downloads"></a>
  <a href="#install"><img src="assets/pills/game.svg" alt="GTA VI 1.0.2.1"></a>
  <a href="#install"><img src="assets/pills/vise.svg" alt="VISE 0.9.8"></a>
  <a href="#how-it-goes"><img src="assets/pills/mode.svg" alt="Story mode only"></a>
  <a href="#not-known-yet"><img src="assets/pills/status.svg" alt="Status: early build"></a>
  <a href="LICENSE"><img src="assets/pills/license.svg" alt="MIT license"></a>
</p>

https://github.com/user-attachments/assets/b65f0a04-b9ee-410f-95ac-e37aeb2d8015

# Scooter Fam

A story mode job for GTA VI, on your phone. You are the one who fetches the cars: go in service, ride your scooter to a parked car, get it out of there, bring it in, and get paid.

**Version 0.1.0 is an early build.** The app on the phone, the phone going away when you go in service, the helmet, whole jobs with pay, trick points and ratings have all been seen working in the game. See [Not known yet](#not-known-yet) for the rest. It pays real game money: back up your save first.

*Scooter Fam is a fan-made mod. It has nothing to do with the game's own Scooter Bros app, which keeps working as it is.*

## How it goes

1. Open **Scooter Fam** on your phone and choose **Go In Service**. Your phone goes away, and you get the helmet and a scooter beside you.
2. A job comes in: a car, and a numbered place. Follow the route.
3. Get in the car and drive it out. Cars at gang hideouts have a loud alarm. Taking one from a police impound costs you a star, and nobody takes the car until you have lost it.
4. Park at the drop-off. You are paid at once.
5. Get out and walk to the back of the car. The scooter comes out, and you are back on duty.

The scooter you rode in on stays behind and is gone once you are away. Going off duty gives you your own clothes back.

| Job | Pays |
|---|---|
| Street pickup | $50 to $250 |
| Odd spot | $150 to $500 |
| Gang hideout | $400 to $900 |
| Police impound | $600 to $1,200 |

Far drop-offs and dear cars pay more.

### Tricks

On the scooter, what you do on the way earns points: a hop 25, a jump 60, big air 120, huge air 200, and 100 more for every half turn. Going flat out for six seconds is 20, and close past moving traffic is 40. Tricks within four seconds of each other make a run, worth a quarter more for each trick, up to double. Fall off and the run is gone.

### Damage

A tenth of the car's health is free. Past that, points and pay go down, to half pay at worst and never below $50. Get the car repaired before you bring it in and you win all of it back.

### Your rating

Each job gets one to five stars, and the app shows your average. A car brought in whole is four stars, and 400 points of tricks make it five. Damage takes stars away. A car you had and lost is one star. The rating does not change what jobs pay. The app shows no name or picture of you, as you may play as anyone.

In the app, up and down choose, A (Shift or Enter) does it, B (R, Backspace, Escape or the right mouse button) closes. No other button is used. The phone's own "Reminders" hint stays on the screen, but its button does nothing while the app is open.

The shift ends when you die, are arrested, switch character, load a save, or a cutscene starts.

## Install

Needs VISE with Luau (made with 0.9.8). Get the zip from the [latest release](https://github.com/ttolerantss/ScooterFam/releases/latest). With the game closed, copy what is in its `scripts` folder into the `scripts` folder of VODKA:

- `scooterfam.luau`
- the folder `scooterfam` with its two pictures (`tile.png`, `art.png`)
- `lib\cat_and_mouse.luau` and all `lib\scooterfam_*.luau`

To remove it, go off duty, save, close the game and delete the same files.

## Not known yet

- How the app looks in a car. No phone is in the hand there, so it is laid over the picture instead of being on the phone's own screen.
- Whether you ever see the worker. The helmet is that of the game's own Scooter Bros workers: one is made out of sight behind you for a moment, their helmet is read and put on you, and they are gone again. If that fails you get a plain black one.
- What the scooter's paint looks like. The game has no Scooter Bros scooter, so it is painted teal and black.
- Whether the points for tricks feel right, and whether a repair at a shop is noticed.
- Whether the scooter lies well in each trunk, bed and van.
- Whether every place can be driven out of, and what the gangs' own guards do.
- A mission that starts without a cutscene does not end the shift. Go off duty before a mission.
- Up on the D-pad opens the phone and down switches the HUD in the game. Both are held back while the app is open.
- If the game goes down in the first seconds of drawing on the phone, painting a scooter or making a worker, that part stays off from then on. To try it again, set `no_glass`, `no_paint` or `no_worker` to 0 in `scripts\.data\scooterfam.json` with the game closed.
- If the game saves while you wear the helmet, it may still be on after loading. Change once in the wardrobe.

## For developers

- The loop is `lib/cat_and_mouse.luau`, a job loop that other mods can use as well. It knows nothing about cars or phones.
- `scooterfam_places.luau` is made by a script from the game's parking bays. Places keep their numbers.
- `python tests/run_test.py [folder]` plays the app in a pretend game and paints its pages. It needs LuaJIT (`lua51.dll`, by default from OBS Studio), VISE's scripts folder and Pillow for the pictures.
- The version is in `scooterfam.luau` twice, and in this file once. Then run `tools/make_pills.py` for the pill at the top.
- No game files are in here. The tile, wordmark, roads and icons are drawn for this mod (`tools/tile.svg`, `tools/make_art.py`; `tools/make_logo.py` writes the wordmark to `logo` as SVG); letters come from the running game through VISE.

## License

MIT, see [LICENSE](LICENSE). What was taken from others, with their licenses: [THIRD_PARTY.md](THIRD_PARTY.md). Not affiliated with Rockstar Games or Take-Two.
