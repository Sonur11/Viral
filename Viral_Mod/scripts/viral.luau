--!nonstrict
-- viral.luau - "Viral": bystanders film you, clips get posted, you become known.
--
-- Files (all under scripts/lib):
--   viral_config.luau   every number you may want to tune
--   viral_game.luau     every game call (fix signatures here after a game update)
--   viral_filmers.luau  people who film you / call the police, and their reactions
--   viral_fame.luau     clips waiting to be posted, fame per character, story-save data
--   viral_posts.luau    Snapmatic cards (parked: Config.POSTS_ENABLED, see viral_posts_README.md)
-- This file only wires them together: detects trouble, picks bystanders, recognition, keys.

local Config = require("viral_config")
local Game = require("viral_game")
local Filmers = require("viral_filmers")
local Fame = require("viral_fame")
local Posts = require("viral_posts")

local incident_until = 0 -- trouble is "hot" until this time
local next_check, next_scan, next_recognize = 0, 0, 0
local last_tick = 0
local shots_near_until = 0 -- a shot was fired: filmers may panic during this window
local paused = false
local last_wanted = 0
local was_down = false -- dead or being arrested last tick
local next_outfit_check = 0
local outfit_of: { [string]: { clothes: { [number]: boolean }, all: { [number]: boolean } } } = {}
local film_target = 0 -- how many may film you during this trouble (depends on the crowd)
local next_recount = 0
local poster_pending: { at: number, stars: number, filmed: boolean, paid: number, search: boolean }? = nil
local poster_paid = 0 -- poster fame already given in this chase (the totals of the table build up)
local instant_done = false -- the 6-star poster was already given in this chase
local lost_since: number? = nil -- since when the police have lost you while you still have stars
local next_search_check = 0
local seen_by_police = false -- the police have actually spotted you in this chase (needed before a search phase counts)
local outfit_bonus_at: { [string]: number } = {} -- last time a change lowered fame
-- times at which the next filmer may start during the current incident (sorted)
local film_slots: { number } = {}
-- people who could recognise you: since when they see you, how long they need, what they'll do
type Watcher = { first: number, last: number, need: number, mode: string? }
local watchers: { [string]: Watcher } = {}

local function rand(a: number, b: number): number
    return a + math.random() * (b - a)
end

-- When trouble starts: `n` filmers, the first after 3-6 s, the last after 10-15 s.
local function plan_filmers(now: number, n: number)
    film_slots = {}
    if n <= 0 then return end
    local t1 = now + rand(Config.FIRST_FILMER_MIN, Config.FIRST_FILMER_MAX)
    local tn = now + rand(Config.LAST_FILMER_MIN, Config.LAST_FILMER_MAX)
    table.insert(film_slots, t1)
    if n >= 2 then table.insert(film_slots, tn) end
    for _ = 3, n do table.insert(film_slots, rand(t1, tn)) end
    table.sort(film_slots)
end

-- The current stretch of trouble (incident and/or stars): highest stars and clips filmed of it.
local episode_max_stars = 0
local episode_clips = 0

-- A filmer finished while trouble goes on: the next one 10-20 s later.
local no_phone_until: { [string]: number } = {} -- people whose phone did not show up: not picked again for a while

Filmers.on_finished = function(outcome, posted, h)
    if posted then episode_clips += 1 end
    if vise.time.clock() < incident_until then
        if outcome == "no phone" then
            -- never filmed: the next person steps in right away, and not the same one again
            if h then no_phone_until[h] = vise.time.clock() + 60 end
            table.insert(film_slots, vise.time.clock() + rand(1, 2.5))
        else
            table.insert(film_slots, vise.time.clock() + rand(Config.REFILL_COOLDOWN_MIN, Config.REFILL_COOLDOWN_MAX))
        end
        table.sort(film_slots)
    end
end

local function incident_hot(now: number): boolean
    return now < incident_until
end

local KIND_OF = { ["shots fired"] = "shots", fight = "fight" }

-- People who could film you right now (6-40 m, on foot, no police, not panicking, see you).
local function crowd_size(me: string): number
    local n = 0
    for _, h in ipairs(Game.nearby_peds(me)) do
        local d = Game.distance(h, me)
        if d >= Config.FILM_MIN_DIST and d <= Config.FILM_MAX_DIST and Game.usable_bystander(h)
            and Game.can_see(h, me) then
            n += 1
        end
    end
    return n
end

-- Trouble with people around: from FILMERS_MIN_CROWD people on at least FILMERS_MIN film you,
-- more the bigger the crowd, FILMERS_MAX from FILMERS_FULL_CROWD people on. Fewer people: nobody.
local function crowd_target(me: string): (number, number)
    local n = crowd_size(me)
    if n < Config.FILMERS_MIN_CROWD then return 0, n end
    local k = math.clamp((n - Config.FILMERS_MIN_CROWD) / (Config.FILMERS_FULL_CROWD - Config.FILMERS_MIN_CROWD), 0, 1)
    local x = Config.FILMERS_MIN + k * (Config.FILMERS_MAX - Config.FILMERS_MIN)
    local t = math.floor(x) + (if math.random() < x - math.floor(x) then 1 else 0)
    return math.min(t, Config.FILMERS_MAX, n), n
end

local function start_incident(now: number, why: string)
    -- the latest kind of trouble decides what new clips show
    Filmers.current_kind = KIND_OF[why] or (if string.find(why, "wanted") then "police" else "general")
    if not incident_hot(now) then
        Filmers.new_incident()
        local me = Game.player()
        local n = 0
        if me then film_target, n = crowd_target(me) else film_target = 0 end
        plan_filmers(now, film_target)
        next_recount = now + Config.CROWD_RECOUNT
        watchers = {}
        Game.log(string.format("incident: %s (%d people around -> %d filmers)", why, n, film_target))
    end
    incident_until = now + Config.INCIDENT_SECONDS
end

local function poster_total(stars: number, filmed: boolean): number
    return (if filmed then Config.POSTER_FAME_FILMED[stars] else Config.POSTER_FAME[stars]) or 0
end

-- You got away from the police: 1-3 s later the wanted poster goes online -> fame.
local function wanted_poster(_me: string)
    local stars = math.clamp(episode_max_stars, 0, 6)
    poster_pending = { at = vise.time.clock() + rand(Config.POSTER_DELAY_MIN, Config.POSTER_DELAY_MAX),
        stars = stars, filmed = episode_clips > 0, paid = poster_paid, search = false }
    Game.log(string.format("escaped with max %d stars, %d clips -> poster pending", stars, episode_clips))
end

-- The police lost you but the stars are still there (search area): the poster can go up now.
-- Only the part not yet paid in this chase is added.
local function search_tick(me: string, now: number)
    if not Config.POSTER_ON_SEARCH or now < next_search_check then return end
    next_search_check = now + 1
    if Game.wanted(me) == 0 then
        lost_since = nil
        return
    end
    if Game.in_pursuit(me) then
        seen_by_police = true
        lost_since = nil
        return
    end
    -- stars with the police not yet on you (they are still on their way) are no search phase
    if not seen_by_police then return end
    lost_since = lost_since or now
    if now - lost_since < Config.POSTER_SEARCH_SECONDS or poster_pending then return end
    local stars = math.clamp(episode_max_stars, 0, 6)
    local filmed = episode_clips > 0
    if poster_total(stars, filmed) > poster_paid then
        poster_pending = { at = now + rand(Config.POSTER_DELAY_MIN, Config.POSTER_DELAY_MAX),
            stars = stars, filmed = filmed, paid = poster_paid, search = true }
        Game.log(string.format("search phase: police lost you with %d stars -> poster pending", stars))
    end
end

local function poster_tick(me: string, now: number)
    local p = poster_pending
    if not p or now < p.at then return end
    poster_pending = nil
    if not p.search and Game.wanted(me) > 0 then
        Game.log("poster cancelled: wanted again")
        return
    end
    local total = poster_total(p.stars, p.filmed)
    local extra = total - p.paid
    Game.log(string.format("poster: max %d stars, %s, %s -> +%d fame", p.stars, if p.filmed then "filmed" else "not filmed",
        if p.search then "search phase" else "escaped", math.max(extra, 0)))
    if extra > 0 then
        Fame.add(Game.model(me), extra, true)
        Game.notice(if p.search then "The police put a wanted poster of you online."
            else "You got away. The police put a wanted poster of you online.", 5)
    end
    if p.search then poster_paid = math.max(poster_paid, total) end
end

local function reset_episode()
    episode_max_stars = 0
    episode_clips = 0
    poster_paid = 0
    instant_done = false
    lost_since = nil
    seen_by_police = false
end

-- What counts as trouble: shooting, fighting, a wanted level that goes up.
local function check_behaviour(me: string, now: number)
    if Game.player_shooting(me) then
        start_incident(now, "shots fired")
        shots_near_until = now + 1.0
    elseif Game.in_melee(me) then
        start_incident(now, "fight")
    end
    local w = Game.wanted(me)
    if w > last_wanted then start_incident(now, "wanted level " .. w) end
    if w > episode_max_stars then episode_max_stars = w end
    if w >= Config.POSTER_INSTANT_STARS and not instant_done then
        -- top wanted level: the poster is online at once, no need to get away first
        instant_done = true
        Fame.add(Game.model(me), Config.MAX_FAME, true) -- (add, not set: starts the grace period)
        poster_paid = Config.MAX_FAME
        Game.log(string.format("%d stars: wanted poster online at once -> fame %d", w, Config.MAX_FAME))
        Game.notice("The police put a wanted poster of you online.", 5)
    end
    if w == 0 and last_wanted > 0 then
        wanted_poster(me) -- stars gone without death or arrest (those are handled before)
        reset_episode()
    elseif w == 0 and not incident_hot(now) then
        reset_episode() -- calm again: clips of earlier trouble don't count for the next chase
    end
    last_wanted = w
end

-- How fast fame fades right now (per minute): calm = fast, restless = slow, trouble = not at all.
local function decay_rate(me: string, hot: boolean): number
    if hot then return 0 end
    if Game.wanted(me) > 0 then return 0 end -- stars on you: fame stands still
    local car = Game.vehicle_speed(me)
    if car then
        if car > Config.CAR_FAST_SPEED then return Config.DECAY_RESTLESS end
        if car > Config.CAR_TOWN_SPEED then return Config.DECAY_NORMAL end
        return Config.DECAY_CALM
    end
    if Game.speed(me) > Config.FOOT_RUN_SPEED then return Config.DECAY_NORMAL end
    return Config.DECAY_CALM
end

-- Pick one bystander who can see you and is not too close or too far.
-- prefer_d: people about this far away are picked first (with some randomness).
local function pick_bystander(me: string, min_d: number, max_d: number, prefer_d: number): string?
    local best, best_d = nil, math.huge
    for _, h in ipairs(Game.nearby_peds(me)) do
        if not Filmers.is_filmer(h) and (no_phone_until[h] or 0) < vise.time.clock() then
            local d = Game.distance(h, me)
            local score = (math.abs(d - prefer_d) + 3) * (0.6 + math.random() * 0.8)
            if d >= min_d and d <= max_d and score < best_d and Game.usable_bystander(h)
                and not Filmers.near_other_filmer(h, Config.FILMER_SPACING) and Game.can_see(h, me) then
                best, best_d = h, score
            end
        end
    end
    return best
end

local function scan_for_filmers(me: string, now: number)
    for h, t in pairs(no_phone_until) do
        if t < now then no_phone_until[h] = nil end
    end
    if now >= next_recount then
        -- the crowd changes: more people around -> more may film (never cut running ones)
        next_recount = now + Config.CROWD_RECOUNT
        local t, n = crowd_target(me)
        if t > film_target then
            for _ = 1, t - film_target do
                table.insert(film_slots, now + rand(Config.FIRST_FILMER_MIN, Config.FIRST_FILMER_MAX))
            end
            table.sort(film_slots)
            Game.log(string.format("crowd grew: %d people -> %d filmers", n, t))
        end
        film_target = math.max(t, Filmers.count())
    end
    if Filmers.count() >= film_target then return end
    if #film_slots == 0 or now < film_slots[1] then return end
    local h = pick_bystander(me, Config.FILM_MIN_DIST, Config.FILM_MAX_DIST, Config.FILM_PREFER_DIST)
    if h and Filmers.start(h, me) then
        table.remove(film_slots, 1) -- slot used; if nobody fits, try again next second
    end
end

-- Value of a { {fame, value}, ... } table at this fame, straight lines in between.
local function by_fame(t, fame: number): number
    if fame <= t[1][1] then return t[1][2] end
    for i = 2, #t do
        if fame <= t[i][1] then
            local a, b = t[i - 1], t[i]
            return a[2] + (b[2] - a[2]) * (fame - a[1]) / (b[1] - a[1])
        end
    end
    return t[#t][2]
end

-- Famous people get recognised on the street, even when they behave. Each person who sees you
-- decides once whether he recognises you and what he does; he acts only after watching you
-- long enough (callers 7-16 s, starers 12-20 s). Walking or driving past is not enough.
local function recognize(me: string, now: number)
    local fame = Fame.get(Game.model(me))
    if fame < Config.RECOGNIZE_MIN_FAME then watchers = {}; return end
    local sp = Game.vehicle_speed(me)
    if sp and sp > Config.SLOW_SPEED then return end -- driving past: nobody gets a good look
    -- where you are (near your clips: more), night (less), mask (much less)
    local factor = 1
    local x, y = Game.coords(me)
    if x then
        local d = Fame.spot_distance(Game.model(me), x, y)
        if d < math.huge then
            local t = math.clamp((d - Config.LOCAL_NEAR) / (Config.LOCAL_FAR - Config.LOCAL_NEAR), 0, 1)
            factor = Config.LOCAL_NEAR_FACTOR + (Config.LOCAL_FAR_FACTOR - Config.LOCAL_NEAR_FACTOR) * t
        end
        if fame >= Config.LOCAL_ALL_FAME then factor = math.max(factor, 1) end
    end
    if Game.is_night() then factor *= Config.NIGHT_RECOGNIZE end
    if Filmers.mask_on then factor *= Config.MASK_RECOGNIZE end
    local p_call = by_fame(Config.RECOGNIZE_CALL, fame) * factor
    local p_stare = by_fame(Config.RECOGNIZE_STARE, fame) * factor
    if p_call + p_stare > 0.95 then
        local k = 0.95 / (p_call + p_stare)
        p_call, p_stare = p_call * k, p_stare * k
    end
    local pursuit = Game.in_pursuit(me)

    for _, h in ipairs(Game.nearby_peds(me)) do
        if not Filmers.is_filmer(h) and Game.distance(h, me) <= Config.RECOGNIZE_RADIUS
            and Game.usable_bystander(h) and Game.can_see(h, me) then
            local w = watchers[h]
            if w == nil or now - w.last > Config.RECOGNIZE_LOST_AFTER then
                -- first sight (or lost you for a while): decide now
                local mode: string? = nil
                local roll = math.random()
                if roll < p_call then
                    mode = "call"
                elseif roll < p_call + p_stare then
                    mode = "stare"
                end
                local need = if mode == "call" then rand(Config.CALLER_WATCH_MIN, Config.CALLER_WATCH_MAX)
                    else rand(Config.RECOGNIZE_WATCH_MIN, Config.RECOGNIZE_WATCH_MAX)
                w = { first = now, last = now, need = need, mode = mode }
                watchers[h] = w
            end
            w.last = now
            if w.mode and now - w.first >= w.need and Filmers.count() < Config.MAX_RECOGNIZERS then
                local mode = w.mode
                if mode == "call" and pursuit then mode = "stare" end
                if Filmers.start(h, me, mode) then
                    Game.log(string.format("recognised after %.0f s watching -> %s", now - w.first, mode))
                end
                w.mode = nil -- acts once per encounter
            end
        end
    end
    -- forget people who lost you long ago
    for h, w in pairs(watchers) do
        if now - w.last > 30 then watchers[h] = nil end
    end
end

-- Is any mask (Config.MASK_KITS) in this set of clothes?
local function has_mask(clothes: { [number]: boolean }): boolean
    for k in pairs(clothes) do
        if Config.MASK_KITS[k] then return true end
    end
    return false
end

local function count_diff(a: { [number]: boolean }, b: { [number]: boolean }): number
    local gone, new = 0, 0
    for k in pairs(a) do if not b[k] then gone += 1 end end
    for k in pairs(b) do if not a[k] then new += 1 end end
    return math.max(gone, new)
end

-- New look: fewer people recognise you. 1-2 pieces -10, hairstyle -15, whole outfit -25
-- (the biggest applies), at most once per OUTFIT_COOLDOWN.
local function check_outfit(me: string, now: number)
    local who = Game.model(me)
    local clothes = Game.outfit(me, 0)
    local all = Game.outfit(me, 1)
    if not clothes or not all then return end
    -- hair, head, body: in "all" but not in "clothes"
    local managed: { [number]: boolean } = {}
    for k in pairs(all) do if not clothes[k] then managed[k] = true end end
    Filmers.mask_on = has_mask(clothes)

    local before = outfit_of[who]
    outfit_of[who] = { clothes = clothes, all = managed }
    if not before then return end -- first look at this character: just remember
    local pieces = count_diff(before.clothes, clothes)
    local hair = count_diff(before.all, managed) > 0
    if pieces == 0 and not hair then return end

    local loss = 0
    if pieces >= Config.OUTFIT_FULL_PIECES then
        loss = Config.OUTFIT_LOSS_FULL
    elseif hair then
        loss = Config.OUTFIT_LOSS_HAIR
    else
        loss = Config.OUTFIT_LOSS_SMALL
    end
    if now - (outfit_bonus_at[who] or -1e9) < Config.OUTFIT_COOLDOWN then
        Game.log(string.format("look changed (%d pieces, hair %s), but within cooldown", pieces, tostring(hair)))
        return
    end
    outfit_bonus_at[who] = now
    watchers = {} -- people who were watching you lose track of you
    if Fame.get(who) > 0 then Fame.add(who, -loss, true) end
    Game.log(string.format("look changed (%d pieces, hair %s) -> -%d fame", pieces, tostring(hair), loss))
end

-- Debug: write the outfit pieces to the log (to find the hashes of masks).
local function log_outfit(me: string)
    local clothes = Game.outfit(me, 0)
    if not clothes then return Game.notice("Viral: outfit could not be read", 3) end
    local list = {}
    for k in pairs(clothes) do table.insert(list, string.format("%08X", k)) end
    table.sort(list)
    Game.log("outfit pieces (" .. #list .. "): " .. table.concat(list, " "))
    Game.notice("Viral: " .. #list .. " outfit pieces written to vise.log", 3)
end

-- Screenshot helpers (Config.DEMO_KEYS): nobody has to cause trouble and no stars appear.
local demo_msg = 0
local DEMO_MESSAGES = {
    "Someone is filming you.",
    "A witness is calling the police.",
    "Someone recognised you and is calling the police.",
    "You got away. The police put a wanted poster of you online.",
    "The police put a wanted poster of you online.",
    "Someone posted a video of you.",
}
local function demo_start(me: string, min_d: number, max_d: number, prefer_d: number, mode: string?): boolean
    local h = pick_bystander(me, min_d, max_d, prefer_d)
    return h ~= nil and Filmers.start(h, me, mode, true)
end

local function demo_keys(me: string)
    if vise.input.just_pressed("1") then
        if Filmers.demo_count() > 0 then
            Filmers.release_all("demo off")
            Game.notice("Viral demo: people sent away", 2)
        elseif not demo_start(me, Config.RETREAT_IF_CLOSER + 1, Config.FILM_MAX_DIST, 18) then
            Game.notice("Viral demo: nobody suitable in sight", 2)
        end
    elseif vise.input.just_pressed("2") then
        local n = 0
        for _ = 1, 4 do
            if demo_start(me, Config.RETREAT_IF_CLOSER + 1, Config.FILM_MAX_DIST, 22) then n += 1 end
        end
        if n == 0 then Game.notice("Viral demo: nobody suitable in sight", 2) end
    elseif vise.input.just_pressed("3") then
        local a = demo_start(me, 3, Config.RECOGNIZE_RADIUS, 8, "stare")
        local b = demo_start(me, 3, Config.RECOGNIZE_RADIUS + 10, 10, "call")
        if not (a or b) then Game.notice("Viral demo: nobody suitable in sight", 2) end
    elseif vise.input.just_pressed("4") then
        demo_msg = demo_msg % #DEMO_MESSAGES + 1
        Game.notice(DEMO_MESSAGES[demo_msg], 8)
    else
        return false
    end
    return true
end

-- Debug keys ---------------------------------------------------------------------------------
local function debug_keys(me: string, now: number)
    if not (vise.input.is_down("CTRL") and vise.input.is_down("SHIFT")) then return end
    local who = Game.model(me)
    if Config.DEMO_KEYS and demo_keys(me) then return end
    if vise.input.just_pressed(Config.KEY_STATUS) then
        Game.notice(string.format("Viral: fame %.0f (fading %.1f/min, grace %.0fs), %d filming, %d clips waiting%s. %s",
            Fame.get(who), decay_rate(me, incident_hot(now)), Fame.grace_left(who), Filmers.count(), Fame.pending_count(),
            if paused then ", PAUSED (mission)" else "", Fame.tier_text(who)), 5)
    elseif vise.input.just_pressed(Config.KEY_FORCE) then
        start_incident(now, "debug key")
        Game.notice("Viral: test incident started", 2)
    elseif vise.input.just_pressed(Config.KEY_RESET) then
        Fame.set(who, 0)
        Game.notice("Viral: fame reset", 2)
    elseif vise.input.just_pressed(Config.KEY_FAME) then
        Fame.add(who, 20)
    elseif Config.DEV_KEYS and vise.input.just_pressed(Config.KEY_OUTFIT) then
        log_outfit(me)
    elseif Config.DEV_KEYS and vise.input.just_pressed(Config.KEY_POST) then
        Posts.announce(Filmers.current_kind, 10, Fame.get(who), true)
    elseif Config.DEV_KEYS and vise.input.just_pressed(Config.KEY_REPORT) then
        Game.report_sighting(me, Config.CALL_STARS)
        Game.notice("Viral: witness report sent from here", 2)
    end
end

-- Main loop ---------------------------------------------------------------------------------
vise.on_tick(function(_dt)
    local now = vise.time.clock()
    local dt = if last_tick > 0 then math.min(now - last_tick, 1) else 0
    last_tick = now

    local me = Game.player()
    if not me then return end

    -- death or arrest: fame back to 0 (once per event)
    local down = Game.player_down(me)
    if down and not was_down then
        Fame.reset(Game.model(me), down)
        Filmers.release_all(down)
        incident_until = 0
        reset_episode()
        poster_pending = nil
        last_wanted = 0 -- no wanted poster: you didn't get away
    end
    was_down = down ~= nil
    if down then return end

    debug_keys(me, now)

    -- missions and cutscenes: stay out of the way
    if Game.on_mission() then
        if not paused then
            paused = true
            reset_episode() -- stars ended by a mission are no escape
            poster_pending = nil
            Filmers.release_all("mission")
            Game.log("paused: a mission is running")
        end
        Fame.tick(now, dt, 0)
        return
    end
    if paused then
        paused = false
        Game.log("resumed: no mission")
    end

    if now >= next_check then
        next_check = now + Config.INCIDENT_CHECK
        check_behaviour(me, now)
    end

    local hot = incident_hot(now)
    if hot and now >= next_scan then
        next_scan = now + Config.SCAN_INTERVAL
        scan_for_filmers(me, now)
    elseif not hot and now >= next_recognize then
        next_recognize = now + Config.RECOGNIZE_INTERVAL
        recognize(me, now)
    end

    if now >= next_outfit_check then
        next_outfit_check = now + Config.OUTFIT_CHECK
        check_outfit(me, now)
    end

    Filmers.tick(me, now, now < shots_near_until)
    Game.report_tick(me)
    search_tick(me, now)
    poster_tick(me, now)
    Fame.tick(now, dt, decay_rate(me, hot))
end)

vise.on_unload(function(reason)
    if reason == "shutdown" then return end
    Filmers.release_all("script " .. reason)
end)

Game.log("loaded (beta). Test keys: hold CTRL+SHIFT and press 0 status, 9 test incident, 8 reset fame, 7 +20 fame")
