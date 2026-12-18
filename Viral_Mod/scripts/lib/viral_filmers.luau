--!nonstrict
-- viral_filmers.luau - bystanders who film you or call the police.
--
-- Each filmer is a small state machine:
--   arming  -> got a phone, waiting until it is in the hand
--   filming -> phone up (state 14 / 2 / 3), turns with you, the clip grows
--   calling -> phone at the ear (state 4); after CALL_SECONDS the police are sent (star),
--   talking -> he keeps talking 0-10 s, then hurries away
--   done    -> released back to the game; the clip is queued for posting (or lost)
-- Your reactions:
--   aim at him    -> hands up, clip usually deleted, then he runs
--   hit / shove   -> phone gone, clip lost, he runs
--   shoot nearby  -> most panic and run, but keep the clip

local Config = require("viral_config")
local Game = require("viral_game")
local Fame = require("viral_fame")

local Filmers = {}

type Filmer = {
    h: string,
    who: string, -- player model the clip is about
    stage: string,
    since: number,
    until_t: number, -- end of the current stage
    next_tick: number,
    film_state: number,
    clip: number, -- seconds of clip so far
    value: number, -- fame the clip is worth
    switched: boolean,
    calls: boolean, -- will call the police after filming
    spot: { number }?,
    next_spot_check: number,
    regive: number,
    retreated: boolean,
    near_sum: number, -- quality x seconds (closeness, night, mask), for the average
    driveby: boolean, -- you drove past fast: clip cut short
    kind: string, -- what the clip shows, for the Snapmatic caption
    demo: boolean, -- screenshot helper: stays longer, never calls the police, clip is not posted
}

local function closeness(d: number): number
    for _, row in ipairs(Config.CLOSENESS) do
        if d <= row[1] then return row[2] end
    end
    return Config.CLOSENESS[#Config.CLOSENESS][2]
end

-- Fame a finished clip is worth: longer, closer, daylight, face visible = more; x what it shows.
local function clip_value(f): number
    if f.clip <= 0 then return 0 end
    local len = math.clamp(f.clip / Config.VIDEO_FULL_SECONDS, Config.VIDEO_LENGTH_MIN, Config.VIDEO_LENGTH_MAX)
    local quality = f.near_sum / f.clip
    return Config.FAME_PER_VIDEO * len * quality * (Config.KIND_VALUE[f.kind] or 1)
end

local active: { [string]: Filmer } = {}
local count = 0
-- tips are shown at most once per Config.NOTICE_COOLDOWN seconds each
local last_notice: { [string]: number } = {}
local function notice_once(kind: string, text: string)
    local now = vise.time.clock()
    if now - (last_notice[kind] or -1e9) < Config.NOTICE_COOLDOWN then return end
    last_notice[kind] = now
    Game.notice(text, 4)
end

-- set by viral.luau: is the player wearing a mask right now?
Filmers.mask_on = false
-- filmers started during the current trouble (for the bystander effect on calls)
local incident_filmers = 0

-- called by viral.luau whenever a filmer stops (to schedule the next one; posted = clip queued)
Filmers.on_finished = nil :: ((outcome: string, posted: boolean, h: string?) -> ())?

local function key(h: string): string
    return h -- the full 16 bytes; the first 8 are the same for every ped
end

function Filmers.count(): number
    return count
end

function Filmers.is_filmer(h: string): boolean
    return active[key(h)] ~= nil
end

-- true when h stands closer than `spacing` to any current filmer
function Filmers.near_other_filmer(h: string, spacing: number): boolean
    for _, f in pairs(active) do
        if Game.distance(h, f.h) < spacing then return true end
    end
    return false
end

local function remove(f: Filmer)
    if active[key(f.h)] then
        active[key(f.h)] = nil
        count -= 1
    end
end

-- Hand the ped back to the game.
local function release(f: Filmer, keep_phone: boolean)
    if Game.exists(f.h) then
        Game.hold_still(f.h, false)
        if not keep_phone then
            Game.take_phone(f.h)
        end
        Game.clear_tasks(f.h)
    end
end

local function finish(f: Filmer, outcome: string)
    remove(f)
    local posted = outcome == "kept" and f.clip >= Config.CLIP_MIN_SECONDS and not f.demo
    if Filmers.on_finished then pcall(Filmers.on_finished :: any, outcome, posted, f.h) end
    if posted then
        Fame.queue_clip(f.who, f.value, f.kind)
        -- remember where it was filmed: people around here will know you better
        local x, y = nil, nil
        if Game.exists(f.h) then x, y = Game.coords(f.h) end
        if not x and f.spot then x, y = f.spot[1], f.spot[2] end
        if x then Fame.add_spot(f.who, x, y) end
    end
    Game.log(string.format("filmer done (%s): clip %.1f s, worth %.1f, %s%s, phone tries %d", outcome, f.clip, f.value,
        if posted then "queued" else "not posted", if f.retreated then ", had run off first" else "", f.regive))
end

-- Start ---------------------------------------------------------------------------------------
-- mode: "film" (default, during trouble), "call" (recognised you, phones the police right away),
-- "stare" (recognised you, stops and watches you for a moment, no phone)
function Filmers.start(h: string, me: string, mode: string?, demo: boolean?)
    local calls_first = mode == "call"
    local stare = mode == "stare"
    if active[key(h)] or count >= Config.MAX_FILMERS then return false end
    local now = vise.time.clock()
    -- call chance: by what happened, lower for every earlier filmer of the same trouble
    local will_call = calls_first
    if mode == nil or mode == "film" then
        local base = Config.CALL_CHANCE[Filmers.current_kind] or Config.CALL_CHANCE.general
        will_call = math.random() < base * Config.CALL_BYSTANDER_FACTOR ^ incident_filmers
        incident_filmers += 1
    end
    if demo then will_call = false end
    local f: Filmer = {
        h = h,
        who = Game.model(me),
        stage = "arming",
        since = now,
        until_t = now + Config.PHONE_WAIT,
        next_tick = 0,
        film_state = Config.FILM_STATES[math.random(#Config.FILM_STATES)],
        clip = 0,
        value = 0,
        switched = false,
        calls = will_call,
        spot = nil,
        next_spot_check = now + 3,
        regive = 0,
        retreated = false,
        near_sum = 0,
        driveby = false,
        kind = Filmers.current_kind,
        demo = demo == true,
    }
    if calls_first then f.film_state = Config.CALL_STATE end
    active[key(h)] = f
    count += 1
    Game.clear_damage(h)
    if stare then
        f.stage = "staring"
        f.calls = false
        f.until_t = now + (if f.demo then Config.DEMO_SECONDS
            else Config.STARE_SECONDS_MIN + math.random() * (Config.STARE_SECONDS_MAX - Config.STARE_SECONDS_MIN))
        Game.clear_tasks(h)
        Game.hold_still(h, true)
        Game.face(h, me)
        Game.log("recogniser stares at you")
        return true
    end
    if not calls_first and Game.distance(h, me) < Config.RETREAT_IF_CLOSER then
        -- too close to the action: run off a bit first, then turn round and film
        f.stage = "retreating"
        f.retreated = true
        f.until_t = now + Config.RETREAT_SECONDS_MIN + math.random() * (Config.RETREAT_SECONDS_MAX - Config.RETREAT_SECONDS_MIN)
        Game.flee(h, me)
    else
        Game.clear_tasks(h) -- drop whatever he was doing, or the phone may never appear
        Game.hold_still(h, true)
        Game.face(h, me)
        if Game.phone_state(h) == -1 then Game.give_phone(h) end
    end
    if mode == nil or mode == "film" then
        notice_once("film", "Someone is filming you.")
    end
    Game.log("filmer start" .. (if calls_first then " (recognised you, calling)" else "") ..
        ", state " .. f.film_state .. ", will call: " .. tostring(f.calls))
    return true
end

-- screenshot helpers: how many of the current people are demo people
function Filmers.demo_count(): number
    local n = 0
    for _, f in pairs(active) do if f.demo then n += 1 end end
    return n
end

function Filmers.new_incident()
    incident_filmers = 0
end

-- what the current trouble is ("shots", "fight", "police", "general"); set by viral.luau
Filmers.current_kind = "general"

-- Reactions -----------------------------------------------------------------------------------
-- returns true when the filmer is finished
local function react(f: Filmer, me: string, shots_near: boolean): boolean
    if Game.hit_by(f.h, me) or Game.ragdoll(f.h) or Game.in_melee(f.h) then
        release(f, false)
        Game.flee(f.h, me)
        finish(f, "phone taken")
        return true
    end
    if Game.aiming_at(f.h) then
        local deleted = math.random() < Config.AIM_DELETES_CHANCE
        Game.hold_still(f.h, false)
        Game.set_phone_state(f.h, 6) -- lowers the phone
        Game.hands_up(f.h, me, Config.HANDS_UP_SECONDS)
        f.stage = "scared"
        f.until_t = vise.time.clock() + Config.HANDS_UP_SECONDS
        if deleted then f.clip = 0 end
        Game.log("filmer threatened, clip " .. (if deleted then "deleted" else "kept"))
        return false
    end
    if shots_near and Game.distance(f.h, me) <= Config.PANIC_RADIUS and math.random() < Config.PANIC_CHANCE then
        Game.hold_still(f.h, false)
        Game.flee(f.h, me)
        remove(f)
        -- he ran with the phone: the clip still counts
        finish(f, "kept")
        return true
    end
    return false
end

-- Keep the phone in the wanted state; fix stuck or missing phones.
local function keep_phone(f: Filmer, want: number)
    local st = Game.phone_state(f.h)
    if st == want then return end
    if Config.STUCK_STATES[st] then
        Game.take_phone(f.h)
        return
    end
    if st == -1 then
        if f.regive < 3 then
            Game.give_phone(f.h)
            f.regive += 1
        end
        return
    end
    Game.set_phone_state(f.h, want)
end

local function keep_facing(f: Filmer, me: string, now: number)
    if now < f.next_spot_check then return end
    f.next_spot_check = now + 3
    local x, y, z = Game.coords(f.h)
    if not x then return end
    if f.spot then
        local s = f.spot
        local dx, dy, dz = x - s[1], y - s[2], z - s[3]
        if dx * dx + dy * dy + dz * dz > 4 then Game.face(f.h, me) end
    end
    f.spot = { x, y, z }
end

-- Tick ----------------------------------------------------------------------------------------
local function step(f: Filmer, me: string, now: number, dt: number, shots_near: boolean)
    if not Game.exists(f.h) or Game.dead(f.h) then
        remove(f)
        return finish(f, "gone")
    end
    if f.stage ~= "scared" and react(f, me, shots_near) then return end

    if f.stage == "staring" then
        if now >= f.until_t then
            release(f, true)
            finish(f, "stared")
        end
        return
    end

    if f.stage == "retreating" then
        if now >= f.until_t then
            Game.clear_tasks(f.h)
            Game.hold_still(f.h, true)
            Game.face(f.h, me)
            if Game.phone_state(f.h) == -1 then Game.give_phone(f.h) end
            f.stage, f.since, f.until_t, f.regive = "arming", now, now + Config.PHONE_WAIT, 0
        end
        return
    end

    if f.stage == "arming" then
        local st = Game.phone_state(f.h)
        if st ~= -1 then
            f.stage = if f.film_state == Config.CALL_STATE then "calling" else "filming"
            f.since = now
            f.until_t = now + (if f.demo then Config.DEMO_SECONDS elseif f.stage == "calling" then Config.CALL_SECONDS
                else Config.FILM_SECONDS_MIN + math.random() ^ Config.FILM_LENGTH_SKEW * (Config.FILM_SECONDS_MAX - Config.FILM_SECONDS_MIN))
            if f.stage == "calling" then notice_once("call", "Someone recognised you and is calling the police.") end
            Game.set_phone_state(f.h, f.film_state)
        elseif now > f.since + 1 + f.regive and f.regive < 4 then
            -- the phone does not always show up (e.g. right after running off): try again
            Game.give_phone(f.h)
            f.regive += 1
        elseif now > f.until_t then
            release(f, false)
            remove(f)
            finish(f, "no phone")
        end
        return
    end

    if f.stage == "filming" then
        local sp = Game.vehicle_speed(me)
        if sp and sp > Config.SLOW_SPEED and not f.driveby then
            -- you are driving past: a short clip, then the phone goes down
            f.driveby = true
            local cut = now + Config.DRIVEBY_SECONDS_MIN + math.random() * (Config.DRIVEBY_SECONDS_MAX - Config.DRIVEBY_SECONDS_MIN)
            f.until_t = math.min(f.until_t, cut)
        end
        keep_phone(f, f.film_state)
        keep_facing(f, me, now)
        local d = Game.distance(f.h, me)
        if d <= Config.FILM_MAX_DIST and Game.can_see(f.h, me) then
            f.clip += dt
            local q = closeness(d)
            if Game.is_night() then q *= Config.NIGHT_CLIP end
            if Filmers.mask_on then q *= Config.MASK_CLIP end
            f.near_sum += dt * q
            f.value = clip_value(f)
        end
        if not f.switched and now - f.since > 6 and math.random() < Config.SWITCH_FORMAT_CHANCE * dt / 10 then
            f.switched = true
            f.film_state = if f.film_state == 14 then 2 else 14
        end
        if now >= f.until_t then
            local sp2 = Game.vehicle_speed(me)
            local too_fast = sp2 ~= nil and sp2 > Config.SLOW_SPEED
            if f.calls and (f.driveby or too_fast or Game.in_pursuit(me)) then
                f.calls = false
                Game.log("filmer won't call: " .. (if f.driveby or too_fast then "you drove past" else "police already chasing you"))
            end
            if f.calls then
                f.stage, f.since, f.until_t = "calling", now, now + Config.CALL_SECONDS
                Game.set_phone_state(f.h, Config.CALL_STATE)
                notice_once("call", "A witness is calling the police.")
                Game.log("filmer calls the police")
            else
                release(f, true)
                finish(f, "kept")
            end
        end
        return
    end

    if f.stage == "calling" then
        if Game.in_pursuit(me) then
            -- the police are already on you: no point in calling, he hangs up and leaves
            Game.log("call dropped: police already chasing you")
            release(f, false)
            Game.flee(f.h, me)
            finish(f, "kept")
            return
        end
        keep_phone(f, Config.CALL_STATE)
        keep_facing(f, me, now)
        if now >= f.until_t and f.demo then
            release(f, false)
            finish(f, "kept")
            return
        end
        if now >= f.until_t then
            Game.report_sighting(me, Config.CALL_STARS, f.h)
            -- police are on their way; he stays on the line a little longer
            f.stage = "talking"
            f.until_t = now + Config.CALL_TALK_ON_MIN + math.random() * (Config.CALL_TALK_ON_MAX - Config.CALL_TALK_ON_MIN)
            Game.log(string.format("call reported, keeps talking %.0f s", f.until_t - now))
        end
        return
    end

    if f.stage == "talking" then
        keep_phone(f, Config.CALL_STATE)
        keep_facing(f, me, now)
        if now >= f.until_t then
            -- a witness who just called the police doesn't stroll on: he gets away from you
            release(f, false)
            Game.flee(f.h, me)
            finish(f, "kept")
        end
        return
    end

    if f.stage == "scared" then
        if now >= f.until_t then
            Game.flee(f.h, me)
            remove(f)
            finish(f, if f.clip > 0 then "kept" else "deleted")
        end
    end
end

function Filmers.tick(me: string, now: number, shots_near: boolean)
    for _, f in pairs(table.clone(active)) do
        if now >= f.next_tick then
            local dt = if f.next_tick > 0 then now - (f.next_tick - Config.FILMER_TICK) else 0
            f.next_tick = now + Config.FILMER_TICK
            local ok, err = pcall(step, f, me, now, math.clamp(dt, 0, 1), shots_near)
            if not ok then
                Game.log("filmer error: " .. tostring(err))
                remove(f)
                pcall(release, f, false)
            end
        end
    end
end

-- Mission start, script reload: give everyone back to the game.
function Filmers.release_all(reason: string)
    for _, f in pairs(table.clone(active)) do
        pcall(release, f, false)
        remove(f)
    end
    if reason ~= "" then Game.log("all filmers released: " .. reason) end
end

return Filmers
