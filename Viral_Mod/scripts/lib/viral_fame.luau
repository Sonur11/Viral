--!nonstrict
-- viral_fame.luau - clips waiting to be posted, fame per character, saving into story saves.

local Config = require("viral_config")
local Game = require("viral_game")
local Posts = require("viral_posts")

local Fame = {}

-- fame per character model (Jason and Lucia are famous separately)
local fame: { [string]: number } = {}
-- where clips of each character were filmed (newest last, at most Config.SPOTS_KEEP)
local spots: { [string]: { { number } } } = {}
local pending: { { at: number, value: number, who: string, kind: string } } = {}
local save_gen = -1
local dirty = false
local last_save_try = 0

-- Saving --------------------------------------------------------------------------------------
-- Payload: "v2", then "model=fame" lines and "@model=x,y" lines (clip spots). v1 had no spots.
local function encode(): string
    local lines = { "v2" }
    for who, v in pairs(fame) do
        if v > 0.05 then
            table.insert(lines, who .. "=" .. string.format("%.2f", v))
            for _, p in ipairs(spots[who] or {}) do
                table.insert(lines, string.format("@%s=%.0f,%.0f", who, p[1], p[2]))
            end
        end
    end
    return table.concat(lines, "\n")
end

local function decode(payload: string?)
    fame = {}
    spots = {}
    if type(payload) ~= "string" then return end
    local version = string.match(payload, "^(v%d+)")
    if version ~= "v1" and version ~= "v2" then
        Game.log("save: unknown format '" .. tostring(version) .. "', starting fresh")
        return
    end
    for who, v in string.gmatch(payload, "\n([^=@\n]+)=([%d%.]+)") do
        fame[who] = math.clamp(tonumber(v) or 0, 0, Config.MAX_FAME)
    end
    for who, x, y in string.gmatch(payload, "\n@([^=\n]+)=(%-?[%d%.]+),(%-?[%d%.]+)") do
        spots[who] = spots[who] or {}
        table.insert(spots[who], { tonumber(x) or 0, tonumber(y) or 0 })
    end
end

local function sync_save(now: number)
    if type(vise.gameui) ~= "table" or type(vise.gameui.save_get) ~= "function" then return end
    local ok, gen, payload = pcall(vise.gameui.save_get, Config.SAVE_NAME)
    if not ok or type(gen) ~= "number" then return end
    if gen ~= save_gen then
        -- a story save was loaded (or first look): its data wins
        save_gen = gen
        decode(payload)
        pending = {}
        dirty = false
        Game.log("save: loaded generation " .. gen .. " -> " .. (payload and #payload or 0) .. " bytes")
        return
    end
    if dirty and now - last_save_try > 5 then
        last_save_try = now
        local okset, done = pcall(vise.gameui.save_set, Config.SAVE_NAME, save_gen, encode())
        if okset and done == true then dirty = false end
    end
end

-- Fame --------------------------------------------------------------------------------------
local function tier_of(v: number): number
    local t = 1
    for i, row in ipairs(Config.TIERS) do
        if v >= row[1] then t = i end
    end
    return t
end

function Fame.get(who: string): number
    return fame[who] or 0
end

local grace_until: { [string]: number } = {}

function Fame.grace_left(who: string): number
    return math.max(0, (grace_until[who] or 0) - vise.time.clock())
end

function Fame.add(who: string, amount: number, quiet: boolean?)
    local before = fame[who] or 0
    if amount > 0 then
        local t = vise.time.clock()
        local running = (grace_until[who] or 0) > t
        grace_until[who] = t + (if running then Config.GRACE_AGAIN else Config.GRACE_FIRST)
    end
    local after = math.clamp(before + amount, 0, Config.MAX_FAME)
    fame[who] = after
    if after <= 0 then spots[who] = nil end
    dirty = true
    local t0, t1 = tier_of(before), tier_of(after)
    if t1 > t0 and not quiet then
        Game.notice(Config.TIERS[t1][2], 5)
    end
    Game.log(string.format("fame %s: %.1f -> %.1f", who, before, after))
end

function Fame.set(who: string, v: number)
    fame[who] = math.clamp(v, 0, Config.MAX_FAME)
    if fame[who] <= 0 then spots[who] = nil end
    dirty = true
end

-- Remember where a clip of `who` was filmed.
function Fame.add_spot(who: string, x: number, y: number)
    local list = spots[who] or {}
    table.insert(list, { x, y })
    while #list > Config.SPOTS_KEEP do table.remove(list, 1) end
    spots[who] = list
    dirty = true
end

-- Distance to the nearest clip spot of `who` (math.huge if none).
function Fame.spot_distance(who: string, x: number, y: number): number
    local best = math.huge
    for _, p in ipairs(spots[who] or {}) do
        local dx, dy = x - p[1], y - p[2]
        local d = math.sqrt(dx * dx + dy * dy)
        if d < best then best = d end
    end
    return best
end

-- Death or arrest: back to nobody, and clips not yet posted are gone too.
function Fame.reset(who: string, why: string)
    local before = fame[who] or 0
    fame[who] = 0
    spots[who] = nil
    grace_until[who] = nil
    dirty = true
    for i = #pending, 1, -1 do
        if pending[i].who == who then table.remove(pending, i) end
    end
    Game.log(string.format("fame %s reset (%s): %.1f -> 0", who, why, before))
end

function Fame.tier_text(who: string): string
    local v = Fame.get(who)
    local t = tier_of(v)
    return if t == 1 then "Nobody knows you yet." else Config.TIERS[t][2]
end

-- Clips ---------------------------------------------------------------------------------------
-- value: fame this clip is worth once posted
-- kind: what the clip shows ("shots", "fight", "police", "general"), picks the caption
function Fame.queue_clip(who: string, value: number, kind: string?)
    local delay = Config.UPLOAD_DELAY_MIN + math.random() * (Config.UPLOAD_DELAY_MAX - Config.UPLOAD_DELAY_MIN)
    table.insert(pending, { at = vise.time.clock() + delay, value = value, who = who, kind = kind or "general" })
    Game.log(string.format("clip queued: worth %.1f, posted in %.0f s", value, delay))
end

function Fame.pending_count(): number
    return #pending
end

-- decay: fame lost per minute right now (0 while you are causing trouble)
function Fame.tick(now: number, dt: number, decay: number)
    sync_save(now)
    local posted, posted_who = 0, ""
    for i = #pending, 1, -1 do
        local c = pending[i]
        if now >= c.at then
            table.remove(pending, i)
            if Config.POSTS_ENABLED then
                Fame.add(c.who, c.value)
                Posts.announce(c.kind, c.value, Fame.get(c.who))
            else
                Fame.add(c.who, c.value, true)
                posted += 1
                posted_who = c.who
            end
        end
    end
    if posted > 0 then
        -- the original tip (used while the Snapmatic cards are parked)
        local text = if posted == 1 then "Someone posted a video of you." else posted .. " videos of you were posted."
        Game.notice(text .. " " .. Fame.tier_text(posted_who), 5)
    end
    Posts.tick(now)
    if decay > 0 and dt > 0 then
        for who, v in pairs(fame) do
            if v > 0 and now >= (grace_until[who] or 0) then
                fame[who] = math.max(0, v - decay * dt / 60)
                if fame[who] <= 0 then spots[who] = nil end -- forgotten: the old clips don't matter any more
                dirty = true
            end
        end
    end
end

return Fame
