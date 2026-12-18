# Viral – Social Media Manhunt

> **BETA** – developer release. It works and has been played through, but expect rough edges. Back up your save games
> and please report bugs as GitHub issues (attach the `[viral]` lines from `vise.log`).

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

## How it works (details and default values)

Everything below is the default. Every number is a setting in `scripts/lib/viral_config.luau`
(the setting name is given in `code`). Times are in seconds, distances in metres.

### 1. Trouble ("incident")

An incident starts when you **shoot**, **fight (melee)** or your **wanted level goes up**.
It stays active for **25 s** after your last loud action (`INCIDENT_SECONDS`) and the type of the last trouble
(shots / fight / police / general) decides what new clips show. No incident, no filming.

### 2. Who films you

Only bystanders who can see you count: **6–40 m** away, on foot, not police, not panicking.
They are counted when the trouble starts and again every 10 s.

| People who can see you | People filming (at most) |
|---|---|
| fewer than 3 | nobody |
| 3 | 1 |
| 6 | about 2 |
| 10 | about 3 |
| 15 | about 4–5 |
| 20 or more | 6 |

(`FILMERS_MIN_CROWD` 3, `FILMERS_MIN` 1, `FILMERS_MAX` 6, `FILMERS_FULL_CROWD` 20; in between it is a straight line, rounded at random.)

- **Who never films or calls:** police (SWAT, NOOSE), security guards, army, gang members and anybody holding a gun or a thrown weapon (`NO_FILM_GROUPS`, `ARMED_DONT_FILM`).
- **Timing:** the first person starts **3–6 s** after the trouble begins, the last of the first wave after **10–15 s**.
  When someone finishes and the trouble goes on, the next starts **6–18 s** later. If someone never gets a phone out,
  a replacement steps in after about 1–2.5 s.
- **Distance:** people about 22 m away are picked first. Anyone closer than 15 m first runs off a bit (2.5–5 s), then films.
  Two filmers never stand closer than 8 m to each other.
- **Phone:** landscape (twice as likely), portrait, or portrait with arms raised. 1 in 4 turns the phone once during a clip.
- **Clip length:** 5–40 s, short clips are more likely (half under about 11 s, average about 15 s).
- **Driving:** if you drive past faster than 6 m/s (about 20 km/h), clips are cut to **4–8 s** and nobody calls or stares.
- The same tip ("Someone is filming you.", "A witness is calling the police.") is shown at most once per 30 s.

### 3. What you can do about filmers

| You do | What happens |
|---|---|
| Aim at a filmer | Hands go up for 4 s. In 80 % of cases the clip is deleted and never posted. Then they run. |
| Hit / knock them down | The phone is gone and the clip is lost. |
| Shoot within 20 m | 60 % run away (they keep the clip), the rest keep filming. |

### 4. What a clip is worth

A clip shorter than **4 s** is thrown away. Otherwise it is uploaded **10–20 s** after it ends and adds fame:

`10 × length × closeness × kind × night × mask`

| Factor | Values |
|---|---|
| Length | clip seconds / 20, limited to 0.3 – 1.5 |
| Closeness (average over the clip) | up to 8 m ×1.5 · 15 m ×1.2 · 25 m ×1.0 · 40 m ×0.6 |
| Kind | shots ×1.3 · police ×1.2 · general ×1.0 · fight ×0.8 |
| Night (21:00–06:00) | ×0.6 |
| Mask on | ×0.3 |

Typical: a 20 s clip from 15–25 m, daytime, is worth about 10 points. Short and far away about 2, long and close about 22.
Fame goes from 0 to 100 (`MAX_FAME`).

| Fame | Message when you reach it |
|---|---|
| 10 | People are talking about a video of you. |
| 30 | A video of you is trending. |
| 60 | You're going viral. |
| 85 | You're infamous. Everyone knows your face. |

Fame is saved per character (inside your save game). Death or arrest sets it to 0 and unposted clips are lost.

### 5. Witnesses who call the police

After filming, a filmer may call the police. The chance depends on what happened:
**shots 30 % · police 15 % · fight 10 % · general 20 %**.
**Bystander effect:** each person who already filmed this trouble lowers it (×0.7 each: the 2nd filmer ×0.7, the 3rd ×0.49 ...).

- The call takes **6 s**. If you aim at or hit the caller before it ends, nothing is reported.
- When it ends, the police are sent **to where the caller stands** (not to where you are), and your wanted level
  is raised to at least **1 star** (`CALL_STARS`). The caller keeps talking for 0–10 s.
- Nobody calls while the police are already chasing you, and nobody calls while you drive past quickly.

### 6. Being recognized on the street

With **fame 10 or more** and no trouble going on, a person within **15 m** who can see you may recognize you. He has to
keep you in sight without losing you for more than 2 s:

- **12–20 s** before he **stares** (stops and looks at you for 3–7 s),
- **7–16 s** before he **calls the police**.

Walking past is not enough. The decision is made once, when he first sees you, with these chances per person:

| Fame | Calls the police | Stares |
|---|---|---|
| 10 | 0 % | 0 % |
| 20 | 0.14 % | 3.9 % |
| 30 | 0.8 % | 7.7 % |
| 40 | 2 % | 11.3 % |
| 50 | 3.7 % | 14.7 % |
| 60 | 6 % | 18 % |
| 70 | 8.8 % | 21.1 % |
| 80 | 12.1 % | 24.1 % |
| 90 | 16 % | 26.9 % |
| 100 | 20.4 % | 29.5 % |

These chances are multiplied by:

| Situation | Factor |
|---|---|
| Within 500 m of a place where a clip of you was filmed | ×2 |
| Farther than 2000 m from every such place | ×0.5 (a straight line in between; from fame 60 on it never goes below ×1) |
| Night (21:00–06:00) | ×0.7 |
| Mask on | ×0.1 |

At most **3** people react at once. You are not recognized while driving faster than 6 m/s, and during a police chase a would-be caller only stares.

### 7. Wanted poster

The police put a wanted poster of you online (1–3 s delay) in these cases:

- **At 6 stars: at once.** Fame jumps straight to 100, you do not have to escape first (`POSTER_INSTANT_STARS`).
- **When the police lose you but the stars are still there** (a search area is created): after the police, who had
  spotted you before, have lost you for 3 s (`POSTER_SEARCH_SECONDS`). Stars while the police have not found you yet
  do not count.
- **When the stars are gone** because you escaped (no death, no arrest).

Fame depends on the **highest star count of that chase**:

| Stars | Nobody filmed you | At least one clip of you was posted |
|---|---|---|
| 1 | 0 | 0 |
| 2 | +15 | 0 |
| 3 | +25 | +10 |
| 4 | +40 | +20 |
| 5 | +50 | +30 |
| 6 | 100 at once | 100 at once |

If you were filmed, the smaller column is used **instead** (the clips already made you known).
The values build up and are never paid twice in one chase: if the poster already went up in the search phase and the stars
then go to 0, only the difference (if any) is added. A poster that is waiting is cancelled if you are wanted again before it goes up
(except in the search phase).

### 8. Fame fades

- **Grace period:** after your fame goes up, it stands still for **2 min 30 s**. If it goes up again during that time, the timer
  restarts at **2 min**.
- **No fading** while an incident is active (25 s after the last trouble) and **while you have stars**.
- Afterwards it fades per minute: **8.33** when calm (walking, or driving up to 50 km/h), **7** when running or driving faster,
  **6** when driving very fast (over about 100 km/h). From 100 to 0 takes about 12–17 minutes.

### 9. Changing your look

Your outfit is checked every 3 s. A change takes fame off. If several apply, the biggest one counts:

| Change | Fame lost |
|---|---|
| 1–2 pieces (hat, glasses, a top ...) | −10 |
| New hairstyle | −15 |
| Whole outfit (3 or more pieces) | −25 |

After a change there is a **120 s** cooldown, so changing back and forth does not stack.
A mask makes clips worth less (×0.3) and recognition much less likely (×0.1), as shown above.

### 10. Missions

During a story mission the mod is paused: current filmers are released, nobody new films or calls, and fame does not fade.
A clip that was already uploading can still be posted.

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

## License

MIT, with a no-affiliation notice. See [`LICENSE`](LICENSE).
This is an unofficial fan-made mod. It is not affiliated with Rockstar Games or Take-Two Interactive.
