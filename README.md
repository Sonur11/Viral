# Viral – Social Media Manhunt

A fan-made mod for the PC port of GTA VI (VODKA + VISE). Created by **Sonur11**.

Bystanders film you when you cause trouble and upload the clips, and you become famous.
The more famous you are, the more often people recognize you on the street and call the police.
It runs quietly in the background and adds a new layer to the game without taking it over.

## What it does

- **Trouble gets filmed.** Shooting, fighting or being wanted makes people around you pull out their phones. The bigger the crowd, the more people film (from 3 people on, at least one does; up to 6).
- **Clips make you famous.** Longer clips, closer shots and daytime clips are worth more. Fame goes from "nobody" to "infamous".
- **People recognize you.** Once you are known, someone who looks at you for a while stares or calls the police. The police come to where the caller stands.
- **You can fight back.** Aim at a filmer and they put their hands up and usually delete the clip. Hit them and the phone is gone.
- **Getting away has a price.** Escaping the police puts a wanted poster online, which adds fame. Changing hat, glasses, hair or outfit, or wearing a mask, makes you harder to recognize.
- **Fame fades** over time (after a short grace period), is per character, and resets on death or arrest.
- Nothing happens during missions.

All values (chances, times, points) can be changed in `scripts/lib/viral_config.luau`.

## Install

**Easy:** download [`downloads/Viral_Installer.exe`](downloads/Viral_Installer.exe), run it, and press `1`.
It finds your `vodka-win64` folder (or asks for it). The same program can check for updates and uninstall.
Windows may warn about the file because it is not code-signed. The full source is in [`installer/`](installer/).

**Manual:** copy the `scripts` folder from [`Viral_Mod`](Viral_Mod/) into your `vodka-win64` folder.

Start the game. `vise.log` shows `[viral] loaded`.

Requirements: VODKA with VISE (tested with VISE 0.7.1, game language English).

## Updates

The installer's "Check for updates" reads [`latest.json`](latest.json) from this repository, verifies the
download against its SHA-256 checksum and replaces only Viral's own files. Settings you changed in
`viral_config.luau` are kept, new settings from the update are added, and your old file is saved as a `.bak` copy.

## Test keys

Hold `CTRL + SHIFT` and press a number on the top row:
`0` status · `9` test incident · `8` set fame to 0 · `7` +20 fame

## Known limits

- The Snapmatic-style post cards are switched off. VISE 0.7.1 cannot show the real Snapmatic message at the bottom left. See [`Viral_Mod/scripts/viral_posts_README.md`](Viral_Mod/scripts/viral_posts_README.md).
- Back up your save games before use. Use at your own risk.

## License

MIT, with a no-affiliation notice. See [`LICENSE`](LICENSE).
This is an unofficial fan-made mod. It is not affiliated with Rockstar Games or Take-Two Interactive.
