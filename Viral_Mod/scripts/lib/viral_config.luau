--!strict
-- viral_config.luau - every tunable number of the "Viral" mod in one place.
-- Change values here; the other files only read them. Times are in seconds, distances in metres.

local Config = {}

-- Save ------------------------------------------------------------------------------------
Config.SAVE_NAME = "Viral Fame" -- name of the blob inside each story save (printable ASCII)

-- When does trouble start? -----------------------------------------------------------------
Config.INCIDENT_SECONDS = 25 -- an incident stays "hot" this long after your last loud action
Config.INCIDENT_CHECK = 0.2 -- how often your behaviour is checked

-- Filmers ---------------------------------------------------------------------------------
-- How many film you depends on the crowd: the people who can see you (6-40 m, on foot, no police,
-- not panicking). Counted when trouble starts and again every CROWD_RECOUNT seconds.
-- Fewer than FILMERS_MIN_CROWD people: nobody; from FILMERS_FULL_CROWD people on: FILMERS_MAX.
Config.FILMERS_MIN_CROWD = 3 -- fewer people around than this: nobody films
Config.FILMERS_MIN = 1 -- with that many people around, at least this many film
Config.FILMERS_MAX = 6 -- big crowd: this many
Config.MAX_FILMERS = Config.FILMERS_MAX -- hard cap used by the filmer code
Config.FILMERS_FULL_CROWD = 20 -- people around for the maximum
Config.CROWD_RECOUNT = 10
Config.SCAN_INTERVAL = 1.0 -- how often the street is searched for new filmers
-- Timing after trouble starts: the first filmer after 3-6 s, the last of the first wave after
-- 10-15 s (the others in between). If nobody fitting is around, it is tried again every second.
Config.FIRST_FILMER_MIN = 3
Config.FIRST_FILMER_MAX = 6
Config.LAST_FILMER_MIN = 10
Config.LAST_FILMER_MAX = 15
-- When a filmer is done and trouble is still going on, the next one starts 6-18 s later.
Config.REFILL_COOLDOWN_MIN = 6
Config.REFILL_COOLDOWN_MAX = 18
-- The same tip is shown at most once in this many seconds ("Someone is filming you.",
-- "A witness is calling the police.").
Config.NOTICE_COOLDOWN = 30
Config.FILM_MIN_DIST = 6
Config.FILM_PREFER_DIST = 22 -- bystanders around this distance are picked first
Config.FILM_MAX_DIST = 40 -- farther than this, the clip stops counting
Config.FILMER_SPACING = 8 -- two filmers never stand closer together than this
Config.RETREAT_IF_CLOSER = 15 -- closer bystanders first run off a bit, then film
Config.RETREAT_SECONDS_MIN = 2.5
Config.RETREAT_SECONDS_MAX = 5
Config.FILM_SECONDS_MIN = 5
Config.FILM_SECONDS_MAX = 40
-- Short clips are more likely: higher = more short ones. 2.5 -> half of all clips under ~11 s,
-- about one in seven over 30 s, average ~15 s. 1 = every length equally likely.
Config.FILM_LENGTH_SKEW = 2.5
Config.PHONE_WAIT = 5.5 -- a given phone may take this long to appear in the hand (retried each second)
Config.FILMER_TICK = 0.25 -- how often each filmer is updated

-- Phone states found in-game (viral_probe): 14 landscape, 2 portrait, 3 portrait arms up,
-- 4 phone call while looking at you. 11, 12 and 17 are dead ends: never set them.
Config.FILM_STATES = { 14, 14, 2, 3 } -- picked at random; landscape twice as likely
Config.CALL_STATE = 4
Config.STUCK_STATES = { [11] = true, [12] = true, [17] = true }
Config.SWITCH_FORMAT_CHANCE = 0.25 -- chance a filmer turns the phone once during a clip

-- In a vehicle -------------------------------------------------------------------------------
Config.SLOW_SPEED = 6 -- m/s (about 20 km/h); faster counts as "driving past"
Config.DRIVEBY_SECONDS_MIN = 4 -- driving past: clips are cut to this short length
Config.DRIVEBY_SECONDS_MAX = 8
-- Driving past fast: nobody calls the police and nobody stops to stare.

-- Police call -------------------------------------------------------------------------------
-- Nobody calls while the police are actively chasing you (they already know where you are).
-- Chance a filmer calls the police after filming, by what happened.
Config.CALL_CHANCE = { shots = 0.30, police = 0.15, fight = 0.10, general = 0.20 }
-- Bystander effect: the more people already filmed this trouble, the less each one calls.
-- 1st filmer x1, 2nd x0.7, 3rd x0.49, ...
Config.CALL_BYSTANDER_FACTOR = 0.7
Config.CALL_SECONDS = 6 -- the call takes this long; stop it and no star
Config.CALL_TALK_ON_MIN = 0 -- after reporting he keeps talking this long (phone at the ear)
Config.CALL_TALK_ON_MAX = 10
Config.CALL_STARS = 1 -- a finished call raises the wanted level to at least this

-- Reactions ---------------------------------------------------------------------------------
Config.PANIC_RADIUS = 20 -- your shots this close make filmers panic
Config.PANIC_CHANCE = 0.6 -- the rest keep filming
Config.HANDS_UP_SECONDS = 4
Config.AIM_DELETES_CHANCE = 0.8 -- aiming at a filmer: chance the clip is never posted

-- Clips and fame ----------------------------------------------------------------------------
Config.CLIP_MIN_SECONDS = 4 -- shorter clips are not worth posting
-- Snapmatic cards (texts in viral_posts.luau). PARKED, see viral_posts_README.md:
-- false = a posted clip shows the plain tip "Someone posted a video of you." instead.
Config.POSTS_ENABLED = false
Config.POST_CARD_SECONDS = 6 -- how long one card stays
Config.POST_TITLE_SIZE = 40 -- font size of the card title (the game's default is larger)
Config.POST_TEXT_SIZE = 40 -- font size of the card text
-- Square picture for the card (PNG/JPEG, ideally 128x128, inside the scripts folder).
-- Missing file: the card shows the game's own social app icon.
Config.POST_ICON = "viral_icons/snapmatic.png"
Config.POST_CARD_GAP = 7 -- seconds between two cards
Config.POST_QUEUE_MAX = 3 -- more posts at once: only the newest 3 get a card
Config.UPLOAD_DELAY_MIN = 10
Config.UPLOAD_DELAY_MAX = 20
-- A video is worth FAME_PER_VIDEO x length factor x closeness factor.
-- Typical: 20 s from 15-25 m = 10 points. Short and far away = ~2, long and close = ~22.
Config.FAME_PER_VIDEO = 10
Config.VIDEO_FULL_SECONDS = 20 -- a clip this long has length factor 1.0
Config.VIDEO_LENGTH_MIN = 0.3 -- length factor limits
Config.VIDEO_LENGTH_MAX = 1.5
-- What the clip shows (shootings go viral more than scuffles).
Config.KIND_VALUE = { shots = 1.3, police = 1.2, general = 1.0, fight = 0.8 }
-- Night (game clock): phone clips are grainy, and fewer people recognise you.
Config.NIGHT_FROM = 21
Config.NIGHT_TO = 6
Config.NIGHT_CLIP = 0.6
Config.NIGHT_RECOGNIZE = 0.7
-- Mask (or helmet) on: only your clothes are in the clip, your face isn't.
-- MASK_KITS: kit hashes of masks, filled in after the in-game test (CTRL+SHIFT+4 logs your outfit).
Config.MASK_KITS = { [0x196F5A4F] = true } -- from the test: the piece that appeared with the mask on
Config.MASK_CLIP = 0.3
Config.MASK_RECOGNIZE = 0.1
Config.CLOSENESS = { -- up to this distance, factor (averaged over the clip)
    { 8, 1.5 },
    { 15, 1.2 },
    { 25, 1.0 },
    { 40, 0.6 },
}
-- Who never films or reports you: police (always), these relationship groups (security, army,
-- gangs, ...) and anybody who holds a weapon. A group name is looked up by its hash; the
-- log shows every new group ("cop check: new group ...") if you want to add more.
Config.NO_FILM_GROUPS = {
    "SECURITY_GUARD", "ARMY", "PRIVATE_SECURITY",
    "AMBIENT_GANG_LOST", "AMBIENT_GANG_MEXICAN", "AMBIENT_GANG_FAMILY", "AMBIENT_GANG_BALLAS",
    "AMBIENT_GANG_MARABUNTE", "AMBIENT_GANG_CULT", "AMBIENT_GANG_SALVA", "AMBIENT_GANG_WEICHENG",
    "AMBIENT_GANG_HILLBILLY", "GANG_1", "GANG_2", "GANG_3", "GANG_4", "GANG_5",
    "GANG_6", "GANG_7", "GANG_8", "GANG_9", "GANG_10",
}
Config.ARMED_DONT_FILM = true -- anybody holding a gun or a thrown weapon: no filming, no calling
Config.MAX_FAME = 100
-- Fame fades per minute while no incident is running; the calmer you are, the faster.
--   calm:     no stars, walking (<= FOOT_RUN_SPEED) or driving in town (<= CAR_TOWN_SPEED)
--   normal:   no stars, running, or driving faster
--   restless: you have stars, or you drive very fast (> CAR_FAST_SPEED)
-- Grace period: after fame goes UP it stands still for a while before it starts to fade.
-- First gain: GRACE_FIRST seconds. Another gain while the grace still runs: the timer restarts at GRACE_AGAIN.
Config.GRACE_FIRST = 150 -- 2 min 30 s
Config.GRACE_AGAIN = 120 -- 2 min
Config.DECAY_CALM = 8.33 -- 100 -> 0 in about 12 min
Config.DECAY_NORMAL = 7 -- about 14 min
Config.DECAY_RESTLESS = 6 -- 100 -> 0 in about 17 min
Config.FOOT_RUN_SPEED = 5 -- m/s on foot; faster = running
Config.CAR_TOWN_SPEED = 14 -- m/s (about 50 km/h)
Config.CAR_FAST_SPEED = 28 -- m/s (about 100 km/h)
-- Death or arrest: fame of that character drops to 0 and unposted clips are gone.
Config.TIERS = { -- fame threshold, text shown when you reach it
    { 0, "" },
    { 10, "People are talking about a video of you." },
    { 30, "A video of you is trending." },
    { 60, "You're going viral." },
    { 85, "You're infamous. Everyone knows your face." },
}

-- Wanted poster -----------------------------------------------------------------------------
-- You escape the police (stars go to 0 without death or arrest): the police put a wanted poster
-- online. Fame by the HIGHEST star count of that chase (totals, not per star: 0 -> 4 stars = 40).
-- Nobody filmed you:
Config.POSTER_FAME = { [1] = 0, [2] = 15, [3] = 25, [4] = 40, [5] = 50, [6] = 100 }
-- Somebody filmed you during that trouble (at least one posted clip): the clips already made you
-- known, so the poster adds less (keeps you from reaching 100 too fast). Used INSTEAD of the above.
Config.POSTER_FAME_FILMED = { [1] = 0, [2] = 0, [3] = 10, [4] = 20, [5] = 30, [6] = 100 }
-- The poster goes up this long after you got away (caught again before: no poster).
Config.POSTER_DELAY_MIN = 1
Config.POSTER_DELAY_MAX = 3

-- At this wanted level the poster goes up at once and fame jumps to MAX_FAME (no need to escape).
Config.POSTER_INSTANT_STARS = 6
-- The poster also goes up when the police have lost you but the stars are still there (search area).
-- POSTER_SEARCH_SECONDS: how long the police must have lost you first. Only what is not yet paid
-- in this chase is added, so the same chase never pays twice.
Config.POSTER_ON_SEARCH = true
Config.POSTER_SEARCH_SECONDS = 3 -- (only counts once the police have actually spotted you)

-- Changing clothes ---------------------------------------------------------------------------
Config.OUTFIT_CHECK = 3 -- seconds between outfit checks (one check takes ~0.3 ms)
-- How much a change of look takes off (the biggest one applies):
Config.OUTFIT_LOSS_SMALL = 10 -- 1-2 pieces (hat, glasses, one top...)
Config.OUTFIT_LOSS_HAIR = 15 -- new hairstyle
Config.OUTFIT_LOSS_FULL = 25 -- whole outfit
Config.OUTFIT_FULL_PIECES = 3 -- this many changed pieces count as a whole outfit
Config.OUTFIT_COOLDOWN = 120 -- seconds; changing back and forth doesn't stack

-- Where you are known --------------------------------------------------------------------------
-- Clips are remembered with where they were filmed (last SPOTS_KEEP per character, saved).
-- Close to such a spot people recognise you more, far away less. From LOCAL_ALL_FAME on,
-- everybody knows you: far away no longer lowers it.
Config.SPOTS_KEEP = 20
Config.LOCAL_NEAR = 500 -- metres: within this, x LOCAL_NEAR_FACTOR
Config.LOCAL_FAR = 2000 -- metres: beyond this, x LOCAL_FAR_FACTOR (straight line in between)
Config.LOCAL_NEAR_FACTOR = 2.0
Config.LOCAL_FAR_FACTOR = 0.5
Config.LOCAL_ALL_FAME = 60

-- Being recognised --------------------------------------------------------------------------
Config.RECOGNIZE_MIN_FAME = 10
Config.RECOGNIZE_INTERVAL = 1 -- how often people around you are checked
Config.MAX_RECOGNIZERS = 3 -- at most this many react to you at once when nothing is going on
Config.RECOGNIZE_RADIUS = 15
-- Someone has to have you in sight this long (without losing you for more than
-- RECOGNIZE_LOST_AFTER seconds) before he recognises you. Walking past is not enough.
Config.RECOGNIZE_WATCH_MIN = 12 -- before he stares at you
Config.RECOGNIZE_WATCH_MAX = 20
Config.CALLER_WATCH_MIN = 7 -- before he calls the police
Config.CALLER_WATCH_MAX = 16
Config.RECOGNIZE_LOST_AFTER = 2
-- With no trouble going on, people who recognise you don't film: they call (RECOGNIZE_CALL)
-- or stop and stare at you for a moment.
Config.STARE_SECONDS_MIN = 3
Config.STARE_SECONDS_MAX = 7
-- What one person who has watched you long enough does, by fame (straight lines in between).
-- Calls the police, or stares at you; everyone else does nothing.
Config.RECOGNIZE_CALL = {
    { 10, 0.0 },
    { 20, 0.0014 },
    { 30, 0.0080 },
    { 40, 0.0200 },
    { 50, 0.0374 },
    { 60, 0.0600 },
    { 70, 0.0881 },
    { 80, 0.1214 },
    { 90, 0.1601 },
    { 100, 0.2040 },
}
Config.RECOGNIZE_STARE = {
    { 10, 0.0 },
    { 20, 0.039 },
    { 30, 0.077 },
    { 40, 0.113 },
    { 50, 0.147 },
    { 60, 0.180 },
    { 70, 0.211 },
    { 80, 0.241 },
    { 90, 0.269 },
    { 100, 0.295 },
}

-- Debug keys (hold CTRL+SHIFT) ------------------------------------------------------------------
-- Extra developer keys (4 log outfit, 5 preview card, 6 report here). Off in the public version.
Config.DEV_KEYS = false
-- Screenshot helpers (hold CTRL+SHIFT): people film, call-pose or stare on demand, no trouble and
-- no stars needed. They never really report you and their clips are not posted.
-- 1 one person films you, 2 a few people film you, 3 one person stares and one phones,
-- 4 shows the mod's messages one after the other. Off in the public version.
Config.DEMO_KEYS = false
Config.DEMO_SECONDS = 60 -- how long a demo person stays (press 1 again to send them away)
Config.KEY_STATUS = "0" -- status notice
Config.KEY_FORCE = "9" -- start an incident now (test without causing chaos)
Config.KEY_RESET = "8" -- set fame to 0
Config.KEY_FAME = "7" -- add 20 fame (test recognition)
Config.KEY_OUTFIT = "4" -- write your current outfit pieces to vise.log (for finding mask hashes)
Config.KEY_POST = "5" -- preview a Snapmatic card now (works even while POSTS_ENABLED is false)
Config.KEY_REPORT = "6" -- a witness reports you right here (test the police search area)

return Config
