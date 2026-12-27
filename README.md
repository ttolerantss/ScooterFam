# ScooterBros Retrieval

A story mode job for GTA VI, on your phone. The game's Scooter Bros bring you your car. Here you are the Bro: go in service, ride your scooter to a parked car, get it out of there, bring it in, and get paid.

**Version 0.1.1 is an early build.** In the game, 0.1.0 opened from the phone and put the helmet on, then crashed at the first job (a wrong route slot, fixed in 0.1.1). Everything after that is tested outside the game only (see below). It pays real game money: back up your save first.

*ScooterBros is a working title. The game has an app called Scooter Bros, so the tile of this one says **SB Retrieval**.*

## How it goes

1. Open **SB Retrieval** on your phone and choose **Go In Service**. You get the helmet, and a scooter beside you.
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

Far drop-offs and dear cars pay more. Dents cost up to half.

In the app, up and down choose, A (Enter) does it, B (Backspace) closes. No other button is used.

The shift ends when you die, are arrested, switch character, load a save, or a cutscene starts.

## Install

Needs VISE with Luau. With the game closed, copy what is in `scripts` into the `scripts` folder of VODKA:

- `scooterbros.luau`
- `scooterbros\tile.png`
- `lib\cat_and_mouse.luau` and all `lib\scooterbros_*.luau`

To remove it, go off duty, save, close the game and delete the same files.

## Not known yet

- Whether the helmet fits both leads and is the right color, and whether a hat stays on under it.
- Whether the scooter lies well in each trunk, bed and van.
- Whether every place can be driven out of, and what the gangs' own guards do.
- A mission that starts without a cutscene does not end the shift. Go off duty before a mission.
- Up on the D-pad opens the phone and down switches the HUD in the game. Both are held back while the app is open, which is not seen to work yet.
- If the game saves while you wear the helmet, it may still be on after loading. Change once in the wardrobe.

## For developers

- The loop is `lib/cat_and_mouse.luau`, a copy of the one in the CatAndMouse repo. Change it there.
- `scooterbros_places.luau` is made by a script from the game's parking bays. Places keep their numbers.
- `python tests/run_test.py [folder]` plays the app in a pretend game and paints its pages. It needs LuaJIT (`lua51.dll`, by default from OBS Studio), VISE's scripts folder and Pillow for the pictures.
- The places come from positions in the game's data, so look at that again before this repo is ever made public.
- No game files are in here. The tile and the road are drawn for this mod; letters come from the running game through VISE.

Credits: [THIRD_PARTY.md](THIRD_PARTY.md).
