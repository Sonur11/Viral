--!nonstrict
-- viral_game.luau - every game call of the "Viral" mod. Signatures were checked in-game with
-- viral_probe.luau (VISE 0.7.1, game 1.0.2.1). If a game update breaks something, fix it here.

local Config = require("viral_config")

local Game = {}

local function call(name: string, sig: string, ...)
    return pcall(vise.native.call, name, sig, ...)
end
Game.call = call

function Game.log(msg: string)
    vise.log("[viral] " .. msg)
end

-- A short notice in the game's own style (the tip box).
function Game.notice(text: string, seconds: number?)
    if type(vise.gameui) == "table" and vise.gameui.available() then
        pcall(vise.gameui.notice, "tip", "", text, nil, seconds or 4)
    end
end

function Game.player(): string?
    local ok, ped = call("PLAYER::GET_PLAYER_PED", "i32->h", 0)
    if ok and vise.native.handle_valid(ped) then return ped end
    return nil
end

function Game.exists(h: string): boolean
    local ok, r = call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
    return ok and r == true
end

function Game.dead(h: string): boolean
    local ok, r = call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", h, true)
    return ok and r == true
end

function Game.coords(h: string): (number?, number?, number?)
    local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    if ok and type(x) == "number" then return x, y, z end
    return nil, nil, nil
end

function Game.distance(a: string, b: string): number
    local ax, ay, az = Game.coords(a)
    local bx, by, bz = Game.coords(b)
    if not ax or not bx then return math.huge end
    local dx, dy, dz = ax - bx, ay - by, az - bz
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function Game.model(h: string): string
    local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    return if ok then tostring(m) else "?"
end

-- Speed of the vehicle you are in (m/s), or nil on foot.
function Game.vehicle_speed(me: string): number?
    local ok, veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
    if not ok or not vise.native.handle_valid(veh) or not Game.exists(veh) then return nil end
    local _, sp = call("ENTITY::GET_ENTITY_SPEED", "h->f32", veh)
    return tonumber(sp) or 0
end

-- Are the police actively chasing you (they see you), not just searching?
-- Both natives are unverified in-game: their raw values are logged every few seconds while
-- you have stars, so the log shows which one works.
local pursuit_log_at = 0
function Game.in_pursuit(me: string): boolean
    if Game.wanted(me) == 0 then return false end
    local _, spotted = call("LAW::_GET_IS_PED_SPOTTED_BY_LAW", "h->b", me)
    local _, aware = call("LAW::_ARE_ANY_LAW_PEDS_AWARE_OF_PED", "h->b", me)
    local now = vise.time.clock()
    if now >= pursuit_log_at then
        pursuit_log_at = now + 4
        Game.log(string.format("pursuit check: spotted=%s aware=%s", tostring(spotted), tostring(aware)))
    end
    return spotted == true or aware == true
end

function Game.speed(h: string): number
    local _, sp = call("ENTITY::GET_ENTITY_SPEED", "h->f32", h)
    return tonumber(sp) or 0
end

function Game.can_see(a: string, b: string): boolean
    local ok, r = call("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY", "h,h,i32->b", a, b, 17)
    return ok and r == true
end

-- Up to 32 peds around `ped` (about 50-60 m). The game hands back an unrooted script array,
-- so it is read right away and never kept.
function Game.nearby_peds(ped: string): { string }
    local out = buffer.create(16)
    if not call("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", ped, out, -1) then return {} end
    local lo, hi = buffer.readu32(out, 0), buffer.readu32(out, 4)
    if lo == 0 and hi == 0 then return {} end
    local base = lo + hi * 4294967296
    local head = vise.memory.read(string.format("0x%X", base), 0x30)
    if not head then return {} end
    local count = buffer.readu32(head, 0x08)
    if count == 0 or count > 64 then return {} end
    local body = vise.memory.read(string.format("0x%X", base + 0x28), count * 16)
    if not body then return {} end
    local list = table.create(count)
    for i = 0, count - 1 do
        list[i + 1] = buffer.readstring(body, i * 16, 16)
    end
    return list
end

-- Can this ped become a filmer at all?
function Game.usable_bystander(h: string): boolean
    if not Game.exists(h) or Game.dead(h) then return false end
    local _, human = call("PED::IS_PED_HUMAN", "h->b", h)
    if human ~= true then return false end
    local _, player = call("PED::IS_PED_A_PLAYER", "h->b", h)
    if player == true then return false end
    local _, foot = call("PED::IS_PED_ON_FOOT", "h->b", h)
    if foot ~= true then return false end
    if Game.is_cop(h) or Game.is_armed_type(h) then return false end
    -- people already running in panic can't be handed a phone (seen in-game: "no phone")
    local _, fleeing = call("PED::IS_PED_FLEEING", "h->b", h)
    return fleeing ~= true
end

-- Police never film or report you. Two checks, logged for the first peds so the log shows
-- whether they work (both natives are unverified in-game).
-- Every relationship group seen once is logged, so police groups show up in the log; add
-- their hash to COP_GROUPS when found.
local groups_seen: { [number]: boolean } = {}
local COP_GROUPS = { [vise.joaat("COP")] = true, [vise.joaat("LAW")] = true, [vise.joaat("POLICE")] = true }
function Game.is_cop(h: string): boolean
    local _, a = call("PED::_IS_PED_A_COP", "h->b", h)
    local _, g = call("PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", h)
    local _, fac = call("LAW::_GET_LAW_FACTION_OF_PED", "h->u32", h)
    local cop = a == true or (type(g) == "number" and COP_GROUPS[g] == true) or (tonumber(fac) or 0) ~= 0
    if type(g) == "number" and not groups_seen[g] then
        groups_seen[g] = true
        Game.log(string.format("cop check: new group %08X, _IS_PED_A_COP=%s law_faction=%s model=%s -> cop=%s",
            g, tostring(a), tostring(fac), Game.model(h), tostring(cop)))
    end
    return cop
end

-- Armed people and professionals never film or report you: SWAT, NOOSE, security, gang members
-- (by relationship group, Config.NO_FILM_GROUPS) and anybody holding a weapon (Config.ARMED_DONT_FILM).
local NO_FILM = {}
for _, name in ipairs(Config.NO_FILM_GROUPS) do NO_FILM[vise.joaat(name)] = true end
local armed_logged = 0
function Game.is_armed_type(h: string): boolean
    local _, g = call("PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", h)
    if type(g) == "number" and NO_FILM[g] then return true end
    if not Config.ARMED_DONT_FILM then return false end
    -- 6 = bullet and thrown/explosive weapons (fists and melee don't count)
    local _, armed = call("WEAPON::IS_PED_ARMED", "h,i32->b", h, 6)
    if armed == true and armed_logged < 8 then
        armed_logged += 1
        Game.log(string.format("armed person skipped (group %08X, model %s)", type(g) == "number" and g or 0, Game.model(h)))
    end
    return armed == true
end

-- Player behaviour -----------------------------------------------------------------------
function Game.player_shooting(me: string): boolean
    local _, r = call("PED::IS_PED_SHOOTING", "h->b", me)
    return r == true
end

function Game.in_melee(h: string): boolean
    local _, r = call("PED::IS_PED_IN_MELEE_COMBAT", "h->b", h)
    return r == true
end

function Game.aiming_at(h: string): boolean
    local _, r = call("PLAYER::IS_PLAYER_FREE_AIMING_AT_ENTITY", "i32,h->b", 0, h)
    return r == true
end

function Game.hit_by(h: string, attacker: string): boolean
    local _, r = call("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "h,h,b->b", h, attacker, true)
    return r == true
end

function Game.clear_damage(h: string)
    call("ENTITY::CLEAR_ENTITY_LAST_DAMAGE_ENTITY", "h->", h)
end

function Game.ragdoll(h: string): boolean
    local _, r = call("PED::IS_PED_RAGDOLL", "h->b", h)
    return r == true
end

-- Clothes the ped wears (pieces only, no body/hair), as a set of kit hashes. Recipe from
-- docs/re-deep/outfits-and-peds-tasks-1.0.2.1.md, checked in-game with viral_probe (0.15-0.4 ms):
-- copy the outfit into a fresh collection, list it, read the script array in the same tick, release.
-- The kit's state (sleeves rolled up etc.) is ignored on purpose.
-- flag 0 = clothes only (hats, glasses and masks included); 1 = also hair, head, body.
function Game.outfit(h: string, flag: number?): { [number]: boolean }?
    local okc, coll = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if not okc or type(coll) ~= "number" or coll == -1 then return nil end
    local set: { [number]: boolean }? = nil
    pcall(function()
        local _, copied = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", h, coll)
        if copied ~= true then return end
        local out = buffer.create(32) -- the game writes 24 bytes; smaller buffers crash the game
        local _, got = call("MISC::_GET_ELEMENTS_OF_OUTFIT", "i32,buf,i32->b", coll, out, flag or 0)
        if got ~= true then return end
        local lo, hi = buffer.readu32(out, 0), buffer.readu32(out, 4)
        if lo == 0 and hi == 0 then return end
        local base = lo + hi * 4294967296
        local head = vise.memory.read(string.format("0x%X", base), 0x30)
        if not head then return end
        local count = buffer.readu32(head, 0x08)
        if count == 0 or count > 128 then return end
        local body = vise.memory.read(string.format("0x%X", base + 0x28), count * 8)
        if not body then return end
        local s = {}
        for i = 0, count - 1 do s[buffer.readu32(body, i * 8)] = true end
        set = s
    end)
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll)
    return set
end

-- Night by the game clock (Config.NIGHT_FROM .. NIGHT_TO).
function Game.is_night(): boolean
    local ok, h = call("CLOCK::GET_CLOCK_HOURS", "->i32")
    h = if ok then tonumber(h) else nil
    if not h then return false end
    return h >= Config.NIGHT_FROM or h < Config.NIGHT_TO
end

-- Death or arrest of the player. Arrest native: per the docs it takes the ped (16 bytes) in
-- 1.0.2.1 like the other PLAYER:: wanted natives; unverified in-game.
function Game.player_down(me: string): string?
    if Game.dead(me) then return "death" end
    local _, arrested = call("PLAYER::IS_PLAYER_BEING_ARRESTED", "h,b->b", me, true)
    if arrested == true then return "arrest" end
    return nil
end

-- Wanted level: only ever raised, never lowered.
function Game.wanted(me: string): number
    local _, w = call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", me)
    return tonumber(w) or 0
end

-- Raises the wanted level to at least `stars`. The result is read back and logged, because
-- the game sometimes ignores the first call (seen after the wanted level was cleared by a trainer).
function Game.raise_wanted_to(me: string, stars: number)
    local cur = Game.wanted(me)
    if cur >= stars then return end
    local ok1 = call("PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->", me, math.min(stars, 6))
    local after = Game.wanted(me)
    if after < stars then
        -- not applied: apply it now
        local ok2 = call("PLAYER::SET_PLAYER_WANTED_LEVEL_NOW", "h,b->", me, false)
        local after2 = Game.wanted(me)
        Game.log(string.format("wanted level %d -> %d after SET (call ok=%s), %d after SET_NOW (call ok=%s)",
            cur, after, tostring(ok1), after2, tostring(ok2)))
    else
        Game.log(string.format("wanted level raised %d -> %d", cur, after))
    end
end

-- A witness reports you: the police are sent to the caller's position and you get at least
-- `stars`. Found with viral_heat_test (key 4): _CREATE_LAW_DISPATCH_RESPONSE_FOR_COORDS opens a
-- police incident exactly at the given spot (with the game's own "police called" sound), and with
-- a star the search circle appears there. Clearing the stars first does NOT work: the circle jumps
-- back to the old crime scene.
function Game.report_sighting(me: string, stars: number, caller: string?)
    local x, y, z = nil, nil, nil
    if caller and Game.exists(caller) then x, y, z = Game.coords(caller) end
    if not x then x, y, z = Game.coords(me) end
    if not x then return end
    local ok, id = call("LAW::_CREATE_LAW_DISPATCH_RESPONSE_FOR_COORDS", "h,v3,i32,i32,u32,i32,b->i32",
        me, x, y, z, 0, 0, 0, 0, false)
    Game.raise_wanted_to(me, stars)
    Game.log(string.format("report: police sent to %.0f,%.0f (%s, incident %s)", x, y, tostring(ok), tostring(id)))
end

-- kept so viral.luau needs no change; nothing to do any more
function Game.report_tick(_me: string) end

-- Phone --------------------------------------------------------------------------------------
function Game.phone_state(h: string): number
    local _, st = call("MOBILE::_GET_MOBILE_PHONE_STATE_FOR_PED", "h->i32", h)
    return tonumber(st) or -1
end

function Game.give_phone(h: string)
    -- cell 2 is ignored by the 1.0.2.1 stub; zeros = defaults
    call("MOBILE::_CREATE_MOBILE_PHONE_FOR_PED", "h,b,i32,f32,b,u64,b->", h, false, 0, 0.0, false, 0, false)
end

function Game.set_phone_state(h: string, state: number)
    call("MOBILE::_SET_MOBILE_PHONE_STATE_FOR_PED", "h,i32->", h, state)
end

function Game.take_phone(h: string)
    call("MOBILE::_DESTROY_MOBILE_PHONE_FOR_PED", "h,b,b->", h, false, false)
end

-- Tasks --------------------------------------------------------------------------------------
function Game.hold_still(h: string, on: boolean)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, on)
end

function Game.face(h: string, target: string)
    -- -1 = keep turning to face the target until told otherwise
    call("TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32,f32,f32,f32->", h, target, -1, 0.0, 0.0, 0.0)
end

function Game.clear_tasks(h: string)
    call("TASK::CLEAR_PED_TASKS", "h,b->", h, false)
end

function Game.flee(h: string, from: string)
    call("TASK::TASK_FLEE_PED", "h,h,i32,u64->", h, from, 0, "0x0000000000000000")
end

function Game.hands_up(h: string, from: string, seconds: number)
    call("TASK::TASK_HANDS_UP", "h,i32,h,i32,i32->", h, math.floor(seconds * 1000), from, -1, 0)
end

function Game.on_mission(): boolean
    if type(vise.gameui) ~= "table" then return false end
    local ok, flag = pcall(vise.gameui.mission_flag)
    return ok and flag == true
end

return Game
