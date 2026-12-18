--!nonstrict
-- viral_posts.luau - Snapmatic posts about you: the card notice shown when a clip goes up.
-- PARKED: switched off with Config.POSTS_ENABLED = false (see viral_posts_README.md).
-- While off, viral_fame.luau shows the original tip instead. CTRL+SHIFT+5 still previews a card.
-- All texts live here: 100 user names, 200 captions (by what happened), 50 view lines (by fame).
-- Add or change lines freely; nothing else depends on how many there are.

local Config = require("viral_config")
local Game = require("viral_game")

local Posts = {}

-- 100 made-up Snapmatic users (Vice City / Leonida flavour) ---------------------------------
Posts.USERS = {
    "flamingo_frank", "vicecitybarbie", "ocean_drive_ozzy", "leonida_lex", "keysqueen305",
    "palm_n_pixels", "gatorbait_gus", "neonnights_nia", "sunburnt_steve", "little_haiti_lou",
    "port_gellhorn_pat", "swampboy_zeke", "brickell_bri", "mangrove_mike", "starfish_stace",
    "hurricanehank", "flamingoflo", "bayside_benny", "vc_vibes_only", "tanlines_tina",
    "grassrivers_greg", "kayakkev", "jetski_jess", "cubanito_carlos", "pinkpalace_pam",
    "dade_dave", "ambrosia_amy", "kingsbay_kev", "coconut_chris", "mojito_maria",
    "airboat_al", "beachbum_bobby", "lilsunshine_vc", "vicecityvic", "gator_grandma",
    "nightowl_naomi", "fishermans_fred", "hialeah_hector", "humidhannah", "cruiseship_carl",
    "southbeach_sav", "pastel_pete", "sandcastle_sam", "spicey_selena", "redneck_rick99",
    "keylime_kelly", "boardwalk_brad", "lowrider_luis", "shellshock_shay", "skate_park_sol",
    "drunkuncle_don", "mallrat_madison", "bodega_bob", "tide_pool_tara", "manatee_marty",
    "bikini_bandit_b", "vcpd_watcher", "crimewatch_cassie", "nosy_neighbor_ned", "breakingvc",
    "leonidaleaks", "streetcam_steph", "dashcam_derek", "viral_valentina", "clipqueen_cleo",
    "filmitfiona", "tropicaltrev", "heatwave_hal", "sunset_sophia", "dockside_dimitri",
    "humid_hugo", "glitterglenda", "vape_lord_vinnie", "gymrat_gabe", "crossfit_crystal",
    "yachtlife_yuri", "brokeinvc", "influencer_izzy", "realtor_rhonda", "tourist_tom_uk",
    "spring_break_ben", "college_kid_cody", "abuela_lupe", "tia_marisol", "primo_paco",
    "bigmike_vc", "smalltown_sue", "bait_shop_billy", "rollerblade_rae", "taco_truck_tony",
    "cafe_con_leche", "parrotheadpaul", "orchid_olivia", "busstop_barry", "ferryman_phil",
    "dolphin_dana", "rainbow_rico", "noodle_nate", "humbletina", "late_shift_lena",
}

-- 200 captions, by what you were doing -------------------------------------------------------
Posts.CAPTIONS = {
    shots = { -- 55
        "bro just started SHOOTING in broad daylight",
        "nah im moving out of this city",
        "we were literally just getting coffee",
        "everybody get down get DOWN",
        "this is why i dont go downtown",
        "who lets this guy have a gun",
        "the audacity of this man",
        "gunshots on my lunch break again",
        "somebody call the cops??",
        "vice city never disappoints i guess",
        "my hands are still shaking",
        "is this a movie or real life",
        "not again not on my street",
        "ran so fast i lost a shoe",
        "he did NOT care who was watching",
        "this city is a warzone fr",
        "hiding behind a taco truck rn",
        "pray for my nerves",
        "just a normal tuesday in vc",
        "i heard it before i saw it",
        "this dude is unhinged",
        "full send in the middle of traffic",
        "they gotta catch this guy",
        "posting so people know to stay away",
        "absolute chaos on the block",
        "he looked right at me after",
        "my dog is never going outside again",
        "insane. just insane.",
        "i swear the cops are 5 min away minimum",
        "who is this guy and why is he like this",
        "caught it all on camera",
        "hold my phone steady hold it steady",
        "vice city stays undefeated in crazy",
        "im shaking omg",
        "this is the third time this month",
        "please tell me this is a prank",
        "zoom in on his face",
        "the way he just walked off after",
        "somebody identify this man",
        "real life action movie no budget",
        "we need more police around here",
        "glass everywhere bro",
        "i was 10 feet away. TEN.",
        "bullets flying and i still filmed it",
        "my mom is gonna see this and freak",
        "he reloaded like it was nothing",
        "everybody running except me apparently",
        "this is why florida man is a meme",
        "leonida moment",
        "never a dull day huh",
        "watch till the end",
        "the sound is so loud in person",
        "share so they catch him",
        "who raised this guy",
        "absolutely deranged behaviour",
    },
    fight = { -- 45
        "bro threw hands for no reason",
        "ref where are you",
        "this escalated so fast",
        "he got knocked OUT",
        "fight in front of the store again",
        "somebody stop them lmao",
        "nah that punch was personal",
        "i didnt even see what started it",
        "street fight at 2pm on a weekday",
        "bro moves like a pro boxer",
        "he picked the wrong guy",
        "the crowd just watched lol",
        "that man needs anger management",
        "ref stop the fight",
        "sir this is a bus stop",
        "he just walked away after",
        "one hit and it was over",
        "i heard that from across the street",
        "violence in 4k",
        "random dude snapped",
        "everybody filming nobody helping lol",
        "bro took it way too far",
        "the uppercut tho",
        "watch the guy in the back",
        "they were arguing about parking i think",
        "i feel bad for the other guy",
        "this is why i stay inside",
        "free fight at the beach today",
        "somebody check on him",
        "that was a whole beatdown",
        "he did not miss once",
        "do not mess with this man",
        "pure chaos outside my job",
        "vice city fight club",
        "he looked so calm doing it",
        "bro is built different and angry",
        "the tourists were NOT ready",
        "my jaw dropped",
        "imagine starting a fight in front of 20 phones",
        "caught the whole thing",
        "that slap echoed",
        "somebody call security",
        "he really said catch these hands",
        "leonida violence never sleeps",
        "who is this man",
    },
    police = { -- 45
        "cops are EVERYWHERE right now",
        "helicopter over my house again",
        "he is running from like 6 cop cars",
        "high speed chase right past us",
        "they still havent caught him lol",
        "sirens for 20 minutes straight",
        "vcpd is losing this one",
        "this man is on the run",
        "the whole street is blocked off",
        "police scanner going crazy",
        "he blew right past the roadblock",
        "this is the guy from the news",
        "wanted man spotted near the mall",
        "cops asking everyone if they saw him",
        "i think hes headed downtown",
        "they got the dogs out",
        "dude is giving the cops a workout",
        "real life police chase im shaking",
        "spike strips didnt even work",
        "every cop in leonida is here",
        "the helicopter spotlight on my roof",
        "this is going on the news for sure",
        "is he gonna get away??",
        "the cops look so tired",
        "he waved at the cops lmaooo",
        "stay inside everyone",
        "roads closed because of this guy",
        "police said do not approach",
        "this the same guy from yesterday?",
        "they almost had him",
        "cops 0 him 1",
        "sirens woke up my whole family",
        "if you see him call it in",
        "vcpd needs better cars fr",
        "he made a u turn in front of 5 cops",
        "this chase has been going for an hour",
        "local hero or local menace",
        "news van just pulled up",
        "my street is a crime scene now",
        "breaking: he is still out there",
        "they think he went into the swamp",
        "lock your doors people",
        "most wanted energy",
        "the cops ran right past him lol",
        "how is he still free",
    },
    general = { -- 55
        "is this the guy from the video??",
        "saw HIM today in person",
        "this man is everywhere lately",
        "vice city's most famous menace",
        "ok who is this actually",
        "he has a fanbase now apparently",
        "caught him in the wild",
        "my cousin says he lives near here",
        "this is the third clip of him this week",
        "someone make a compilation",
        "bro is famous for all the wrong reasons",
        "i knew it was him from the walk",
        "he really thinks he cant be seen",
        "spotted near the beach",
        "this guy needs his own show",
        "every time i open the app its him",
        "the main character of vice city",
        "he is not even trying to hide",
        "the legend himself",
        "plot twist: he lives on my street",
        "can someone explain who this is",
        "story time: i saw him at the gas station",
        "this man is a walking headline",
        "the internet has a new villain",
        "i would NOT want to be his neighbour",
        "trending for a reason",
        "everybody posting this guy",
        "remember this face",
        "he is giving final boss",
        "leonida's problem child",
        "somehow this is the 4th time i see him",
        "he got that wanted poster face",
        "i blurred nothing. look at him",
        "repost so everyone sees",
        "spreading the word",
        "is this ai or real",
        "the clips just keep coming",
        "local celebrity, sort of",
        "no thoughts just chaos",
        "he lives rent free in this city",
        "big news in the group chat",
        "my feed is just him now",
        "sending this to my whole family",
        "this deserves more views",
        "everyone keep your eyes open",
        "the vibes are off today",
        "oh its HIM again",
        "this is the dude everyone talks about",
        "keep scrolling if you want peace",
        "i cant believe i got this",
        "first post in months and its this",
        "nobody believes me so here's proof",
        "watch his face at the end",
        "documenting history i guess",
        "pin this",
    },
}

-- 50 view lines, 10 per fame tier. {v} views, {l} likes, {c} comments, {s} shares, {r} rank ----
Posts.VIEW_LINES = {
    { -- fame 0-19: a few people watched
        "{v} views", "{v} views · {l} likes", "{v} views, mostly locals", "{l} likes so far",
        "{c} comments: \"who is that?\"", "{v} views · shared {s} times", "{v} views in the last hour",
        "{v} views · getting noticed", "{l} likes · {c} comments", "{v} views on Snapmatic",
    },
    { -- 20-39: spreading around the neighbourhood
        "{v} views and climbing", "{v} views · {l} likes · {c} comments", "shared {s} times in local groups",
        "{v} views · people are tagging friends", "{v} views · picking up fast", "{l} likes in under an hour",
        "{v} views · {s} shares", "{c} comments arguing about you", "{v} views · reposted by a local page",
        "{v} views · going around Vice City",
    },
    { -- 40-59: trending
        "{v} views · trending in Vice City", "#{r} trending in Leonida", "{v} views · {l} likes",
        "{v} views · {s} reposts", "{v} views · {c} comments and counting", "trending · {v} views",
        "{v} views · picked up by meme pages", "{l} likes · #{r} on the local feed", "{v} views · everyone's sharing it",
        "{v} views · the comments are wild",
    },
    { -- 60-79: viral
        "{v} views · VIRAL", "{v} views · {l} likes · #{r} in Leonida", "{v} views · stitched {s} times",
        "{v} views · news pages are reposting", "{v} views · {c} comments", "#{r} trending nationwide",
        "{v} views · on every feed in the state", "{v} views · {s} shares in an hour", "VIRAL · {v} views",
        "{v} views · people are making edits of you",
    },
    { -- 80-100: infamous
        "{v} views · #{r} worldwide", "{v} views · everybody has seen this", "{v} views · {l} likes · on the news",
        "{v} views · most viewed clip this week", "#{r} worldwide · {v} views", "{v} views · {c} comments · {s} shares",
        "{v} views · you're a meme now", "{v} views · talk shows are playing it", "{v} views · record for Vice City",
        "{v} views · the whole internet knows your face",
    },
}

-- Numbers ------------------------------------------------------------------------------------
local function short(n: number): string
    if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
    if n >= 1e4 then return string.format("%.0fK", n / 1e3) end
    if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
    return tostring(math.floor(n))
end

local function pick(list)
    return list[math.random(#list)]
end

-- Views per fame tier (0-19, 20-39, 40-59, 60-79, 80-100): lowest and highest number.
Posts.VIEW_RANGES = {
    { 100, 700 },
    { 800, 5000 },
    { 8000, 30000 },
    { 40000, 65000 },
    { 75000, 120000 },
}

-- views by fame tier; within the range, better clips (more points) land higher
local function view_line(fame: number, value: number): string
    local tier = math.clamp(math.floor(fame / 20) + 1, 1, #Posts.VIEW_LINES)
    local range = Posts.VIEW_RANGES[math.min(tier, #Posts.VIEW_RANGES)]
    local u = math.clamp(math.random() * 0.7 + math.clamp(value / 22, 0, 1) * 0.3, 0, 1)
    local v = range[1] * (range[2] / range[1]) ^ u
    local repl = {
        v = short(v),
        l = short(v * (0.05 + math.random() * 0.07)),
        c = short(math.max(2, v * (0.005 + math.random() * 0.01))),
        s = short(math.max(1, v * (0.01 + math.random() * 0.03))),
        r = tostring(math.max(1, math.floor(50 - fame * 0.48 + math.random() * 5))),
    }
    return (string.gsub(pick(Posts.VIEW_LINES[tier]), "{(%a)}", function(k) return repl[k] or "" end))
end

-- Icon: your own picture file if it exists (Config.POST_ICON, inside the scripts folder),
-- otherwise nothing, and the card shows the game's own social app icon.
local icon_key: any = nil
local icon_tried = false
local function icon(): any
    if icon_tried then return icon_key end
    icon_tried = true
    if type(vise.gameui) ~= "table" or type(vise.gameui.picture_load) ~= "function" then return nil end
    local ok, key, why = pcall(vise.gameui.picture_load, Config.POST_ICON, "viral_snapmatic_icon")
    if ok and key and key ~= false then
        icon_key = key
        Game.log("posts: icon loaded from " .. Config.POST_ICON)
    else
        Game.log("posts: no icon at " .. Config.POST_ICON .. " (" .. tostring(if ok then why else key) .. "), using the game's own")
    end
    return icon_key
end

-- HUD type 12 ("card") was picked in-game as closest to the real Snapmatic notification.

-- The card understands <font size='N'> (tested in-game; other tags show as plain text).
local function sized(text: string, size: number): string
    return "<font size='" .. size .. "'>" .. text .. "</font>"
end

-- Queue: one card at a time ------------------------------------------------------------------
local queue: { { title: string, line: string, force: boolean? } } = {}
local next_show = 0

-- kind: "shots" | "fight" | "police" | "general"; value: fame the clip is worth
-- force: show the card even while Snapmatic cards are switched off (preview key)
function Posts.announce(kind: string, value: number, fame: number, force: boolean?)
    local captions = Posts.CAPTIONS[kind] or Posts.CAPTIONS.general
    local user = pick(Posts.USERS)
    local item = {
        title = sized("Snapmatic  @" .. user, Config.POST_TITLE_SIZE),
        line = sized("\"" .. pick(captions) .. "\" · " .. view_line(fame, value), Config.POST_TEXT_SIZE),
        force = force,
    }
    if #queue >= Config.POST_QUEUE_MAX then table.remove(queue, 1) end -- keep the newest
    table.insert(queue, item)
end

function Posts.tick(now: number)
    if #queue == 0 or now < next_show then return end
    local item = table.remove(queue, 1)
    next_show = now + Config.POST_CARD_GAP
    if type(vise.gameui) ~= "table" or not vise.gameui.available() then return end
    if not Config.POSTS_ENABLED and not item.force then return end
    local ok, id, err = pcall(vise.gameui.notice, "card", item.title, item.line, icon(), Config.POST_CARD_SECONDS)
    if not ok or not id then
        Game.log("posts: card refused (" .. tostring(if ok then err else id) .. "), falling back to tip")
        Game.notice(item.title .. ": " .. item.line, Config.POST_CARD_SECONDS)
    end
end

return Posts
