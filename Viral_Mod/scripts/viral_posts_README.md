# Viral – Snapmatic-style cards (parked)

**Status: switched off, but fully included.** Created 2026-12-18.
Goal for later: **replace these cards with real Snapmatic messages** (the ones that appear at the bottom left in the game).

## What it is

When a clip of you is posted, the mod shows a notification in Snapmatic style:

- Title: `Snapmatic  @flamingo_frank`
- Text: `"bro just started SHOOTING in broad daylight" · 12K views · trending in Vice City`

Content (all in `lib/viral_posts.luau`):

- 100 invented usernames (`Posts.USERS`)
- 200 captions by type of incident (`Posts.CAPTIONS`: shots 55, fight 45, police 45, general 55)
- 50 view lines, 10 per fame tier (`Posts.VIEW_LINES`)
- View counts per tier (`Posts.VIEW_RANGES`): 0–19: 100–700 · 20–39: 800–5K · 40–59: 8K–30K · 60–79: 40K–65K · 80–100: 75K–120K

## Switching on and off

In `lib/viral_config.luau`:

```
Config.POSTS_ENABLED = false   -- true = use the Snapmatic-style cards
```

- `false` (now): a posted clip shows the original notice again, e.g. "Someone posted a video of you. A video of you is trending." (for several: "3 videos of you were posted. …"). This part is in `lib/viral_fame.luau` (`Fame.tick`).
- With `Config.DEV_KEYS = true`, **CTRL+SHIFT+5** shows a preview card (without changing any points).

More settings there: `POST_TITLE_SIZE` / `POST_TEXT_SIZE` (font size, currently 40), `POST_CARD_SECONDS`,
`POST_CARD_GAP`, `POST_QUEUE_MAX`, `POST_ICON` (your own image, see below).

## Why it is parked: what is not good enough

1. **Wrong position.** The card is HUD type 12 ("card"). Real Snapmatic messages appear at the bottom left;
   none of the types VISE 0.7.1 can build (0, 1, 3, 4, 6, 7, 8, 11, 12) appears there (tested in game).
   The game sets the position per type, VISE cannot change it.
2. **No Snapmatic logo.** Without your own image file the card shows the game's own social app icon.
   Your own image: `scripts/viral_icons/snapmatic.png` (square, ideally 128×128). According to the VISE docs,
   custom images in cards had never been seen in game; a generated icon did not appear.
3. **Font.** Only the size can be changed: `<font size='N'>` works (tested); `<size=..>`, `<small>`
   and `~s~` do not. The typeface itself cannot be changed.

## What real Snapmatic messages would need (as of VISE 0.7.1)

- Types **5, 9, 10, 13** have no builder in VISE, and the game has no native for them either
  (`HUD::_PLAY_HUD_MESSAGE_05/09/10/13` do not exist). If the Snapmatic message is one of these, VISE needs
  an extension in C++.
- `vise.gameui.phone.feed_post` (a post in the phone's social app) is **NOT_SUPPORTED** in VISE 0.7.1
  (social app `0x09D28E26`, post `0x94B462FC`). The app data belongs to the phone script `cellphone`; VISE has
  no write access to such script objects.

**Check on a VISE update:** changelog / `docs/ui/phone.md` / `docs/ui/README.md` for `feed_post`, new HUD types
or a position/category for notices.

**Possible next step (read-only, not built):** read the message history with `HUD::_GET_STORED_MESSAGE_COUNT` /
`HUD::_GET_STORED_MESSAGES` right after a real Snapmatic message has appeared. That shows which type it is,
which is evidence for a request to the VISE developers.

## What to change when replacing

Only `Posts.tick` in `lib/viral_posts.luau` shows anything (`vise.gameui.notice("card", …)`).
Put the new kind of message there; users, texts and view counts (`Posts.announce`) can stay.
