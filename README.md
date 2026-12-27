<p align="center">
  <img src="assets/hero.webp" alt="Scooter Fam" width="100%">
</p>

<p align="center">
  <a href="#not-known-yet"><img src="https://img.shields.io/badge/version-0.2.1-22e8cd?style=flat-square&amp;labelColor=0b0b0f" alt="Version 0.2.1"></a>
  <a href="#install"><img src="https://img.shields.io/badge/GTA%20VI-1.0.2.1-7a45c4?style=flat-square&amp;labelColor=0b0b0f" alt="GTA VI 1.0.2.1"></a>
  <a href="#install"><img src="https://img.shields.io/badge/VISE-0.9.8-2a7fff?style=flat-square&amp;labelColor=0b0b0f" alt="VISE 0.9.8"></a>
  <a href="#how-it-goes"><img src="https://img.shields.io/badge/mode-story%20only-5fae6e?style=flat-square&amp;labelColor=0b0b0f" alt="Story mode only"></a>
  <a href="#not-known-yet"><img src="https://img.shields.io/badge/status-early%20build-efb73e?style=flat-square&amp;labelColor=0b0b0f" alt="Status: early build"></a>
</p>

# Scooter Fam

A story mode job for GTA VI, on your phone. You are the one who fetches the cars: go in service, ride your scooter to a parked car, get it out of there, bring it in, and get paid.

**Version 0.2.1 is an early build.** In the game, 0.1.1 went through a whole job: route, car, pay and the next job. 0.2.0 showed the app on the phone's own screen, but its first page did not hear the buttons; 0.2.1 repairs that. The rest has not been seen in the game yet, only tested outside it (see below): that repair, tricks, damage and repair, ratings, the other helmet and the scooter's paint. It pays real game money: back up your save first.

*Scooter Fam is a fan-made mod. It has nothing to do with the game's own Scooter Bros app, which keeps working as it is.*

## How it goes

1. Open **Scooter Fam** on your phone and choose **Go In Service**. You get the helmet, and a scooter beside you.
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

In the app, up and down choose, A (Shift or Enter) does it, B (R or Backspace) closes. No other button is used.

The shift ends when you die, are arrested, switch character, load a save, or a cutscene starts.

## Install

Needs VISE with Luau (made with 0.9.8). With the game closed, copy what is in `scripts` into the `scripts` folder of VODKA:

- `scooterfam.luau`
- the folder `scooterfam` with its two pictures (`tile.png`, `art.png`)
- `lib\cat_and_mouse.luau` and all `lib\scooterfam_*.luau`

To remove it, go off duty, save, close the game and delete the same files.

## Not known yet

- How the app looks in a car. No phone is in the hand there, so it is laid over the picture instead of being on the phone's own screen.
- Which of the helmet's two styles is the branded one. 0.1.1 wore the plain one, so 0.2 tries the other.
- What the scooter's paint looks like. The game has no Scooter Bros scooter, so it is painted teal and black.
- Whether the points for tricks feel right, and whether a repair at a shop is noticed.
- Whether the scooter lies well in each trunk, bed and van.
- Whether every place can be driven out of, and what the gangs' own guards do.
- A mission that starts without a cutscene does not end the shift. Go off duty before a mission.
- Up on the D-pad opens the phone and down switches the HUD in the game. Both are held back while the app is open, which is not seen to work yet.
- If the game goes down in the first seconds of drawing on the phone or painting a scooter, that part stays off from then on. To try it again, set `no_glass` or `no_paint` to 0 in `scripts\.data\scooterfam.json` with the game closed.
- If the game saves while you wear the helmet, it may still be on after loading. Change once in the wardrobe.

## For developers

- The loop is `lib/cat_and_mouse.luau`, a copy of the one in the CatAndMouse repo. Change it there.
- `scooterfam_places.luau` is made by a script from the game's parking bays. Places keep their numbers.
- `python tests/run_test.py [folder]` plays the app in a pretend game and paints its pages. It needs LuaJIT (`lua51.dll`, by default from OBS Studio), VISE's scripts folder and Pillow for the pictures.
- The places come from positions in the game's data, so look at that again before this repo is ever made public.
- The version is in `scooterfam.luau` twice, and in this file in the pill at the top and the line below it.
- No game files are in here. The tile, wordmark, roads and icons are drawn for this mod (`tools/tile.svg`, `tools/make_art.py`; `tools/make_logo.py` writes the wordmark to `logo` as SVG); letters come from the running game through VISE.

Credits: [THIRD_PARTY.md](THIRD_PARTY.md).
