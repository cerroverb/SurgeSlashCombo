-- Surge Slash Combo and Rage Slash for the great sword, version 0.1 (prototype).
-- Y = Falling Slash, B = Vortex Slash, Y + B = Rising Slash. LT + Y + B swaps between the Rise and the Wilds moveset.
-- The Surge animations have a bank of their own and play on the game's Wide Slash action.
-- Works with Great Sword Boost through the GS_ globals, they are nil without it.
-- Bank loading after Long Sword Boost, starting an action after Charge Blade Boost, key reading after NoFocusMode.
-- Checked first: if a game update renames it, nothing of this mod may stay half active.
local INPUT = sdk.find_type_definition("app.cPlayerCommandController"); INPUT = INPUT and INPUT:get_method("mergeAndUpdateInput")
assert(INPUT, "Surge Slash Combo does not fit this version of the game")
local CONFIG = "gs_surge_combo.json"
local cfg = { enabled = true, surge = true, swap_combo = true, rage = true, rage_rise_timing = false, rage_shortcut = false, offset_hold = false, online = false, log = false, scroll = 1,
    scrolls = { { surge = true, rage = true }, { surge = false, rage = false } } }
do
    local s = json.load_file(CONFIG)
    if type(s) == "table" then for k, v in pairs(cfg) do if type(s[k]) == type(v) then cfg[k] = s[k] end end end
    if cfg.scroll ~= 2 then cfg.scroll = 1 end
    local rise = type(cfg.scrolls[1]) == "table" and cfg.scrolls[1] or {}
    cfg.scrolls[1] = { surge = rise.surge ~= false, rage = rise.rage ~= false }
end

-- The hits in this bank use the game's own Wide Slash and Rising Slash hit data. Rising Slash III also has the weakest offset hit of the
-- Offset Rising Slash while the sword comes out of the ground.
local BANK, PATH = 9500, "gs_surge/motion/gs_surge_v31.motbank"
local CARRIER = "app.Wp00Action.cSideSlash"
local NEUTRAL = { cIdle = true, cMove = true, cMoveStop = true, cIdleTurn = true, cAttackToWalk = true, cAttackToWalkLater = true }
local FIRST = { F = 213, V = 214, R = 215 }
local INFO = {
    [213] = { s = 1, cancel = 74 }, [216] = { s = 2, cancel = 64 }, [217] = { s = 3, restart = 190, clink = { 323, 62 } },
    [214] = { s = 1, cancel = 75 }, [218] = { s = 2, cancel = 70 }, [219] = { s = 3, restart = 195, clink = { 324, 97 } },
    [215] = { s = 1, cancel = 80 }, [220] = { s = 2, cancel = 80 }, [221] = { s = 3, restart = 185, clink = { 325, 68 } },
}
-- NEXT[current][button] = { next motion, entry frame, link motion, link length }
local NEXT = {
    -- entry frames are where the next move's pose lines up with the end of its link animation
    [213] = { F = { 216, 30, 300, 44 }, V = { 218, 29, 308, 33 }, R = { 220, 38, 309, 42 } },
    [214] = { F = { 216, 0 },           V = { 218, 30, 302, 46 }, R = { 220, 11 } },
    [215] = { F = { 216, 40, 311, 54 }, V = { 218, 0 },           R = { 220, 31, 304, 37 } },
    [216] = { F = { 217, 68, 301, 50 }, V = { 219, 0 },           R = { 221, 59, 317, 61 } },
    [218] = { F = { 217, 0 },           V = { 219, 33, 303, 57 }, R = { 221, 0 } },
    [220] = { F = { 217, 69, 312, 78 }, V = { 219, 32, 313, 39 }, R = { 221, 47, 305, 42 } },
}
-- Chain windows, press buffers and blends, read from Rise's great sword state machine (greatsword.motfsm2, the
-- PlayerFsm2Command conditions on each Surge move: StartFrame, EndFrame, PreFrame, and the transition's blend frames).
-- from/to = frames of the move in which the hand-over can happen (to = 0: until the move ends); pre = how many frames
-- before `from` a press is already accepted; again = the string starts over at stage I (no link animation).
local LATE216 = { F = { 217, 30, 319, 30 }, R = { 221, 30, 322, 30 }, V = { 219, 34, 321, 30, { id = 303, from = 47, len = 57 } } }
local RISE = {
    [213] = { { from = 74, to = 126, pre = 30, blend = 10 }, { from = 185, to = 0, pre = 20, blend = 10, again = true } },
    [214] = { { from = 75, to = 150, pre = 20, blend = 10 }, { from = 190, to = 0, pre = 40, blend = { F = 10, V = 10, R = 20 }, again = true } },
    [215] = { { from = 80, to = 145, pre = { F = 30, V = 30, R = 35 }, blend = 10 }, { from = 165, to = 0, pre = 20, blend = 10, again = true } },
    [216] = { { from = 64, to = 80, pre = { F = 10, V = 20, R = 20 }, blend = { F = 10, V = 6, R = 6 } },
              { from = 110, to = 125, pre = 30, blend = 10, next = LATE216 }, { from = 126, to = 0, pre = 16, blend = 10, again = true } },
    [218] = { { from = 70, to = 125, pre = 20, blend = 10 }, { from = 155, to = 0, pre = 30, blend = 10, again = true } },
    [220] = { { from = 80, to = 130, pre = { F = 20, V = 20, R = 25 }, blend = 10 }, { from = 165, to = 0, pre = 30, blend = 10, again = true } },
}
-- A clip carries one swing sound and one hitbox. Moves with two spins play their first spin from a second clip
-- (pre) and switch to the main clip at frame `at`; only when entered before frame `before`.
local SPLIT = { [218] = { pre = 252, before = 36, at = 40 }, [219] = { pre = 248, before = 20, at = 45 } }
-- Falling Slash I has two other openings in Rise: out of a sheathed draw (its own first 99 frames) and out of a dodge
-- (a 44-frame lead-in, then the draw version). Both carry on into the normal Falling Slash I recovery.
local DRAW, DODGE_IN = 326, 327
local DRAW_FROM = 3       -- makes up for the two frames the hand-over no longer skips, so the hit lands at the same time
local DRAW_BLEND = 6      -- the body blends in from the run; the clip's draw flag keeps the sword on the back meanwhile, so this must end before its frame 10
INFO[DRAW] = { s = 1, cancel = 74 }; NEXT[DRAW] = NEXT[213]
-- stage III (Rise): Y inside the window = Strong Charge (Rise: its transition blends in over `blend` frames); after the
-- window closes nothing happens until the restart frame.
RISE[217] = { { from = 132, to = 189, pre = 30, blend = 10, charge = true, only = "F" }, { from = 190, to = 0, pre = 20, blend = { F = 20, V = 10, R = 20 }, again = true } }
RISE[219] = { { from = 90, to = 160, pre = 30, blend = 10, charge = true, only = "F" }, { from = 195, to = 0, pre = 20, blend = 10, again = true } }
RISE[221] = { { from = 120, to = 170, pre = 30, blend = 15, charge = true, only = "F" }, { from = 185, to = 0, pre = 20, blend = { F = 20, V = 10, R = 20 }, again = true } }
RISE[DRAW] = { { from = 74, to = 0, pre = 30, blend = 14 } }
-- When the Boost Driver may cut in: { a press is remembered from, the driver starts at }. The beta's rows for the Wide and Rising Slash,
-- moved with the other follow-up windows of each Surge animation. Without it the driver would start in the middle of a swing.
GS_SURGE_DRIVER_WINDOW = { [213] = { 40, 64 }, [214] = { 33, 61 }, [215] = { 60, 78 }, [216] = { 26, 50 }, [217] = { 52, 78 }, [218] = { 38, 62 }, [219] = { 48, 74 }, [220] = { 39, 57 }, [221] = { 81, 99 }, [326] = { 30, 57 }, [329] = { 50, 110 } }
-- From which frame the boost can be switched off during a slash. In the beta that is where a move's dodge window opens.
GS_SURGE_SWITCH_FROM = { [213] = 90, [214] = 85, [215] = 90, [216] = 95, [217] = 135, [218] = 70, [219] = 105, [220] = 90, [221] = 135, [326] = 90, [329] = 125 }
-- on the way into the next slash there is none, as in the beta
do
    local never = { math.huge, math.huge }
    for _, id in ipairs({ 248, 252, DODGE_IN, 337 }) do GS_SURGE_DRIVER_WINDOW[id] = never end
    local function links(list) for _, n in pairs(list) do if n[3] then GS_SURGE_DRIVER_WINDOW[n[3]] = never end if n[5] then GS_SURGE_DRIVER_WINDOW[n[5].id] = never end end end
    for _, list in pairs(NEXT) do links(list) end; links(LATE216)
    for id, w in pairs(GS_SURGE_DRIVER_WINDOW) do if w == never then GS_SURGE_SWITCH_FROM[id] = math.huge end end
end
-- Out of the game's offset charge (a tapped Y+B after an Offset Rising Slash) the sword is as far from the Rising Slash's
-- first pose as after a Rising Slash III, so Rise's blend for that restart is used.
-- Out of a Boost move: the game's own default blend into its slashes. The shorter start blend would snap there.
local BOOST_BANK, BOOST_BLEND = 9511, 10
local GAME_SLASH = { [213] = true, [214] = true, [215] = true, [216] = true, [217] = true, [218] = true, [219] = true, [220] = true }      -- bank 20: out of these the game fades over 10 frames too
local BOOST_FADE = 1.0       -- seconds: the step after a Boost move is still fading out of its pose for this long
local START_BLEND, OFFSET_START_BLEND = 6, RISE[221][2].blend.R
-- The game has no Y+B follow-up after its Offset Rising Slash. These are the frames of its own follow-ups there (charge, Wide Slash):
-- a press counts from `pre`, the move starts between `from` and `to`.
local OFFSET_SLASH = { cParrySlash = true, cParrySlashForward = true }
local OFFSET_OUT = { pre = 61, from = 78, to = 140 }
-- After an offset move the hunter faces far away from where a Surge slash starts, and a plain blend pulls the arms through the body.
-- Part of one of Rise's link animations turns the hunter first: { link, its first frame, its last frame, frame of the slash, blend }.
local WAY_BLEND = 14
local AFTER_OFFSET = { F = { blend = 20 }, V = { 313, 8, 22, 15, 10 }, R = { 302, 0, 14, 24, 6 } }
local AFTER_CROSS = { F = { blend = 20 }, V = { 325, 0, 14, 18, 10 }, R = { 323, 8, 26, 27, 10 } }
local WAYS = {
    [20] = { [476] = AFTER_OFFSET, [477] = AFTER_OFFSET, [483] = AFTER_CROSS },
    [BOOST_BANK] = {
        [310] = { F = { 308, 0, 14, 21, 12 }, V = AFTER_OFFSET.V, R = { 324, 20, 34, 27, 10 } },
        [311] = { F = { 313, 12, 26, 9, 12 }, V = { 325, 0, 14, 18, 10 }, R = { 304, 4, 18, 12, 10 } },
        [312] = AFTER_CROSS,
    },
}
local CONT = { [DRAW] = { at = 97, next = 213 } }
local OFFHOLD = { [215] = 29, [220] = 31, [221] = 49 }   -- last frame before the sword meets the ground in each Rising Slash
local HOLD = 10         -- Y+B still held this long after a Rising Slash starts = offset charge instead (60ths of a second)
local BUFFER = 25      -- frames an early press is remembered
local CHORD = 2        -- frames to wait for the second button of Y+B

local st = { now = 0, unit = 1, active = false, cur = nil, link = nil, want = nil, wantAt = -999, pendAt = nil, pendY = false, pendB = false,
    starting = nil, startAt = 0, status = "idle", lastErr = "", swapPend = nil, swapLock = false, rHold = nil, chargeLink = nil, variant = nil, lastName = "", own = false, pass = false, startFrame = 0, upg = nil, upgrade = false, pressN = nil, notice = nil, noticeUntil = 0 }

-- RB + Y + B rarely lands in one frame. Until it is clear that a lone Y or B was meant, and while the Rise draw only covers the
-- game's draw, the Boost Driver may still start. Boost reads "no window" as "at once".
do
    local real = {}
    for _, id in ipairs({ FIRST.F, FIRST.V, DRAW }) do real[id], GS_SURGE_DRIVER_WINDOW[id] = GS_SURGE_DRIVER_WINDOW[id], nil end
    setmetatable(GS_SURGE_DRIVER_WINDOW, { __index = function(_, id)
        local open; if id == DRAW then open = st.drawOver else open = st.upg end
        return not open and real[id] or nil
    end })
end

-- Lines stay in memory and are saved between moves: touching the disk on a button press can make that frame late.
local logLines, logSaved = {}, 0
local function logf(fmt, ...)
    if cfg.log and #logLines < 2000 then logLines[#logLines + 1] = string.format("%d " .. fmt .. "\n", st.now, ...) end
end
local function save_log()
    if #logLines == 0 then return end
    local f = io.open("gs_surge_log.txt", "a"); if f then f:write(table.concat(logLines)); f:close() end
    logLines, logSaved = {}, os.clock()
end
if re.on_script_reset then re.on_script_reset(save_log) end
logf("--- script loaded %s", os.date("%Y-%m-%d %H:%M:%S"))

-- st.unit = how many 60ths of a second one step lasts, so these mean the same at every frame rate
local function steps(frames) return math.floor(frames / st.unit + 0.5) end
local function hold_steps() return steps(HOLD) end

local function enum(tn, name, fallback)
    local ok, v = pcall(function() return sdk.find_type_definition(tn):get_field(name):get_data(nil) end)
    if ok and type(v) == "number" then return v end
    logf("enum %s.%s not found, using %s", tn, name, tostring(fallback)); return fallback
end
local KEY_Y, KEY_B, KEY_DRAW = enum("app.PlayerKey.PAD", "ATTACK_00", 0), enum("app.PlayerKey.PAD", "ATTACK_01", 1), enum("app.PlayerKey.PAD", "WEAPON_ON", 4)
local MODE, CURVE = enum("via.motion.InterpolationMode", "CrossFade", 1), enum("via.motion.InterpolationCurve", "Smooth", 1)
local CHANGE = "changeMotion(System.UInt32, System.UInt32, System.Single, System.Single, via.motion.InterpolationMode, via.motion.InterpolationCurve)"
local motion_t = sdk.typeof("via.motion.Motion")
local pad_t = sdk.find_type_definition("via.hid.GamePad")
local BTN_LT, BTN_RB = enum("via.hid.GamePadButton", "LTrigBottom", 512), enum("via.hid.GamePadButton", "RTrigTop", 1024)

-- LT is read from the pad itself: other mods (NoFocusMode) rewrite the game's own focus key.
local function lt_held()
    local ok, held = pcall(function()
        local dev = sdk.call_native_func(sdk.get_native_singleton("via.hid.GamePad"), pad_t, "get_MergedDevice")
        local b = dev and dev:get_Button()
        return type(b) == "number" and (math.floor(b) & (BTN_LT | BTN_RB)) == BTN_LT     -- with RB it is the Boost Driver
    end)
    return ok and held or false
end

local function save() json.dump_file(CONFIG, cfg) end
local res, holder

local attachedTo
local function ensure_bank(m, other)     -- other = record of another player's hunter, nothing for the own one
    if m:call("findMotionBank", BANK) then return true end
    if other then
        if other.attached then return false end
        other.attached = true
    else
        if attachedTo == m:get_address() then return false end   -- attached, still loading
        attachedTo = m:get_address()
    end
    if not holder then
        res = sdk.create_resource("via.motion.MotionBankResource", PATH); if not res then st.lastErr = "animation files not found"; error("bank resource missing: " .. PATH) end
        res = res:add_ref(); holder = res:create_holder("via.motion.MotionBankResourceHolder"):add_ref()
    end
    local n = m:call("getDynamicMotionBankCount")
    local d = sdk.create_instance("via.motion.DynamicMotionBank"):add_ref()
    d:call("set_MotionBank", holder)
    m:call("setDynamicMotionBankCount", n + 1); m:call("setDynamicMotionBank", n, d); m:call("setupMotionBank")
    local ok = m:call("findMotionBank", BANK) ~= nil
    logf("bank attached at slot %d, found=%s", n, tostring(ok)); return ok
end

-- Online: the game only tells other players which action runs, and every Surge move runs on the same few actions.
-- So the clip is sent along in the game's own message for changes inside an action.
local online = {}
do
    local MARK, VERSION, FIRST_CLIP, BOOST_MARK = 0x5E, 1, 200, 0xB5      -- the marks are agreed with the Great Sword Boost mod
    local SEND = "sendPacket_ActionInternalSync(System.Boolean, System.UInt32)"
    -- Other actions (idle, guard, tackle) read this number themselves and would misbehave in a game without the mod.
    local CARRIERS = {}
    for _, name in ipairs({ "cSideSlash", "cStrongCharge", "cIdleToParryCharge", "cParryCharge", "cSpiritCharge", "cSpiritVerticalSlash", "cSpiritVerticalSlash2" }) do
        CARRIERS["app.Wp00Action." .. name] = true
    end
    local waiting
    local function send_waiting()
        local player = sdk.get_managed_singleton("app.PlayerManager"):call("getMasterPlayer")
        local action = player:call("get_Character"):call("get_BaseActionController"):call("get_CurrentAction")
        if not action or not CARRIERS[action:get_type_definition():get_full_name()] then return end
        local network = player:call("get_Entity"):call("get_MasterControllerEntity"):call("get_Network")
        network:call(SEND, true, MARK << 24 | VERSION << 16 | waiting)
    end
    function online.queue(id, frame, interp)
        waiting = (id - FIRST_CLIP) << 8 | math.min(math.floor(frame / 2), 127) << 1 | (interp > 0 and 1 or 0)
    end
    -- The message carries the action that runs at this moment, so it goes out after the action has really changed.
    re.on_pre_application_entry("LateUpdateBehavior", function()
        if not waiting or online.err then return end
        local ok, err = pcall(send_waiting); waiting = nil
        if not ok then online.err = tostring(err); logf("ERROR online, sending switched off: %s", online.err) end
    end)
    function online.is_boost(value) return value >> 24 == BOOST_MARK end
    function online.is_ours(value) return value >> 16 == MARK << 8 | VERSION end
    function online.unpack(value) return (value >> 8 & 0xFF) + FIRST_CLIP, (value >> 1 & 0x7F) * 2, (value & 1) * 8 end
end

local function change(layer, id, frame, interp, bank)
    layer:call(CHANGE, bank or BANK, id, frame + 0.0, interp + 0.0, MODE, CURVE)
end
local function play(layer, id, frame, interp, bank)      -- own hunter
    change(layer, id, frame, interp, bank)
    if cfg.online and (bank or BANK) == BANK then online.queue(id, frame, interp) end
end

-- Start the carrier action directly (method from the Charge Blade Boost mod): ace.ACTION_ID category 2 = weapon action.
local LAYER_BASE = enum("app.AppActionDef.LAYER", "BASE", 0)
local action_id_t = sdk.find_type_definition("ace.ACTION_ID")
local REQUESTS = { "changeActionRequestWithDamageCheck(app.AppActionDef.LAYER, ace.ACTION_ID, System.Boolean)",
    "changeActionRequest(app.AppActionDef.LAYER, ace.ACTION_ID, System.Boolean)" }
local carrier_index, charge_index, parry_index, parry_index2, parry_hit_index, spirit1_index, spirit_charge_index
local REDIRECT, up_index = {}, nil
local function read_move_numbers(list)
    local ok, err = pcall(function()
        local names, fields = {}, sdk.find_type_definition(list):get_fields()
        local function number_of(f) local v = f:get_data(nil); return type(v) == "number" and v or v and v:get_field("_Index") end
        local seen = {}
        for _, f in ipairs(fields) do if f:is_static() then seen[f:get_name()] = number_of(f) end end
        if not seen.SIDE_SLASH or seen.SIDE_SLASH == seen.VERTICAL_SLASH then return end      -- not filled in by the game yet
        for _, f in ipairs(fields) do
            local v = f:is_static() and number_of(f)
            if v then
                local n = f:get_name()
                names[#names + 1] = n .. "=" .. tostring(v)
                local key = n:gsub("_", ""):upper()
                if key == "SIDESLASH" and not carrier_index then carrier_index = v; REDIRECT[v] = "V" end
                if key == "PARRYCHARGE" and not parry_index then parry_index = v end
                if key == "PARRYSLASHHITL" then parry_hit_index = v end
                if key == "IDLETOPARRYCHARGE" and not parry_index2 then parry_index2 = v end
                if (key == "STORNGCHARGE" or key == "STRONGCHARGE") and not charge_index then charge_index = v end   -- the game spells it STORNG
                if key == "SPIRITVERTICALSLASH" then spirit1_index = v end
                if key == "SPIRITCHARGE" then spirit_charge_index = v end
                if key == "UPSLASH" and not up_index then up_index = v; REDIRECT[v] = "R" end
                if (key == "IDLETOCHARGE" or key == "CHARGE" or key == "VERTICALSLASH") and REDIRECT[v] == nil and not names["f" .. key] then names["f" .. key] = true; REDIRECT[v] = "F" end
            end
        end
    end)
    logf("carrier index: %s, strong charge index: %s, offset charge index: %s/%s %s", tostring(carrier_index), tostring(charge_index), tostring(parry_index), tostring(parry_index2), ok and "" or tostring(err))
end
read_move_numbers("app.Wp00Action.ID")
local function request_action(hunter, index, what)
    if not index then return false end
    for i, sig in ipairs(REQUESTS) do
        st.own = true
        local ok, res = pcall(function()
            local id = ValueType.new(action_id_t)
            id:set_field("_Category", 2); id:set_field("_Index", index)
            return hunter:call(sig, LAYER_BASE, id, false)
        end)
        st.own = false
        logf("%s request %d: ok=%s result=%s", what, i, tostring(ok), tostring(res))
        if ok and res == true then return true end
    end
    return false
end

-- Surge Rising Slash out of the game's Offset Rising Slash. Returns true while it keeps the buttons from the game.
local function offset_to_rising(hunter, bothOn, pressed)
    local object = hunter:get_GameObject()
    local motion = object and object:call("getComponent(System.Type)", motion_t)
    local layer = motion and motion:call("getLayer", 0); if not layer then return false end
    local frame = layer:call("get_Frame")
    if bothOn and pressed and frame >= OFFSET_OUT.pre and frame <= OFFSET_OUT.to then
        st.risingAsked, st.pressN = true, st.now
    end
    if not st.risingAsked then return false end
    if frame < OFFSET_OUT.from then return true end
    st.risingAsked = nil
    if request_action(hunter, carrier_index, "carrier (Y+B after the offset)") then
        st.starting, st.startAt, st.startFrame, st.startId, st.variant = "R", st.now, 0, nil, "offset"
    end
    return true
end

-- The game only goes on from a landed offset out of its own offset slash, so it is asked for here.
-- The state must have been free before the offset part of the slash, or an older offset would count.
local RISE_OFFSET = { id = 221, from = 78, to = 110, success = enum("app.HunterDef.PARRY_STATE", "SUCCESS", 3) }
local function landed_offset(hunter, frame)
    if frame > RISE_OFFSET.to or not parry_hit_index then return false end
    local weapon = hunter:call("get_WeaponHandling")
    local landed = weapon:call("get_ParryState") == RISE_OFFSET.success
    if frame < RISE_OFFSET.from then st.parryFree = not landed; return false end
    if not landed or not st.parryFree then return false end
    st.parryFree = nil
    weapon:call("set_IsParryInfoContinue", true)      -- the follow-up needs the monster that was hit
    return request_action(hunter, parry_hit_index, "landed offset of Rising Slash III")
end

local function enter_move(layer, id, enter, interp)
    local sp = SPLIT[id]
    if sp and enter < sp.before then
        play(layer, sp.pre, enter, interp); st.link = { id = sp.pre, len = sp.at + 2, next = id, enter = sp.at, seam = true }
    else play(layer, id, enter, interp) end
end

-- Returns false when the slash has no way in of its own and simply blends.
local function way_in(layer, button)
    local w = st.way and st.way[button]
    if not w or not w[1] then return false end
    play(layer, w[1], w[2], WAY_BLEND)
    st.link = { id = w[1], len = w[3] + 2, next = FIRST[button], enter = w[4], out = w[5], way = true }
    st.blend = w[4] + w[5]
    logf("way in: %d f%d-%d, then %d f%d", w[1], w[2], w[3], FIRST[button], w[4])
    return true
end

local function reset(why)
    if st.active or st.starting then logf("end: %s", why) end
    st.active, st.cur, st.link, st.starting, st.want, st.rHold, st.upg, st.way = false, nil, nil, nil, nil, nil, nil, nil
    st.status = "idle (" .. why .. ")"; st.startId = nil; st.wantSeen = nil
end

-- Two movesets: 1 = Rise (the Monster Hunter Rise moves ticked in the menu), 2 = Wilds (the unchanged game, nothing replaced).
local function set_name(i)
    if i ~= 1 then return "WILDS MOVESET" end
    local sc = cfg.scrolls[1]
    if not sc.surge and not sc.rage then return "RISE MOVESET (nothing ticked)" end
    return "RISE MOVESET: " .. (sc.surge and "SURGE COMBO" or "") .. ((sc.surge and sc.rage) and " + " or "") .. (sc.rage and "RAGE SLASH" or "")
end
local function apply_scroll()
    cfg.scrolls[2] = { surge = false, rage = false }
    local sc = cfg.scrolls[cfg.scroll] or cfg.scrolls[1]
    cfg.surge, cfg.rage = sc.surge and true or false, sc.rage and true or false
end
-- the Rise draw slash goes over the game's draw; that one is noted, in case it has to come back
local function lay_draw(layer)
    local bank, id = layer:call("get_MotionBankID"), layer:call("get_MotionID")
    play(layer, DRAW, DRAW_FROM, DRAW_BLEND); st.drawOver = { frame = DRAW_FROM, seen = st.now, layer = layer, bank = bank, id = id }
end
local function swap_moveset()
    local d = st.drawOver
    if d and not st.starting and not st.active then       -- swapped while drawing: without its attack the draw slash would be an empty swing
        pcall(function()
            if d.layer:call("get_MotionBankID") == BANK and d.layer:call("get_MotionID") == DRAW then change(d.layer, d.id, d.layer:call("get_Frame"), 4, d.bank) end
        end)
        st.drawOver = nil
    end
    cfg.scroll = (cfg.scroll == 1) and 2 or 1; apply_scroll(); save()
    st.notice = set_name(cfg.scroll)
    st.noticeUntil = os.clock() + 1.8
    st.swapPend, st.swapLock, st.want, st.pendAt = nil, true, nil, nil
    logf("moveset swapped: %s", st.notice)
end

-- ===== Rage Slash (Rise) in place of the True Charged Slash. Independent of the Surge moveset. =====
-- The game's own True Charge and True Charged Slash actions run untouched (charge levels, damage, both hits, the
-- power-up when the first hit lands, weapon effects); only the animations are replaced. The clip packs the game's
-- first hit, phase change and second hit into the single Rise swing, so the game still reads it as a True Charged Slash.
-- Rise: the release can be aimed with the stick, including a full turn-around (which has its own wind-up).
local RAGE = { entry = { 335, 122 }, entryWide = { 336, 97 }, entryTackle = { 342, 54 }, loop = { 340, 60 }, slash = 329, back = { 337, 41, 22 }, turnFrames = 34, maxDegPerFrame = 5.73, riseEntryFrame = 71 }
local TURN = "turnDirection_MotionSequence(via.vec3, System.Single)"
-- Rise: a short link and one charge loop lie between the tackle and the full charge pose. The sword rolls in the hand where
-- they meet, so the link is left early and blended. Clip = next clip, its length, frames before the end, blend.
RAGE.after = { [342] = { 341, 69, 8, 12 } }
local rg = { phase = nil, id = nil, len = 0, frame = 0, turnUntil = 0, turned = false, dir = nil, err = false }
local function rage_end_turn(hunter)
    if rg.turned then rg.turned = false; pcall(function() hunter:call("disableActionTurnDirection") end) end
end
local function stick_dir(controller)
    local ok, d = pcall(function() return controller:get_field("_InputWorldDir") end)
    if ok and d and d.x * d.x + d.z * d.z > 0.04 then return d end
end
-- Rise: the character does NOT rotate while charging. The direction held on the stick is applied when the slash is
-- released, during its wind-up. Here the turn is spread evenly over the wind-up frames so it reads as part of the swing.
local function rage_turn(hunter, obj, d, remaining)
    if rg.err or not d then return end
    local len = math.sqrt(d.x * d.x + d.z * d.z); local tx, tz = d.x / len, d.z / len
    local ok, err = pcall(function()
        local okf, f = pcall(function() return obj:get_Transform():call("get_AxisZ") end)
        if okf and f then
            local fx, fz = f.x, f.z
            local fl = math.sqrt(fx * fx + fz * fz)
            if fl > 0.001 then
                fx, fz = fx / fl, fz / fl
                local dot = math.max(-1, math.min(1, fx * tx + fz * tz))
                local ang = math.acos(dot); local step = math.rad(RAGE.maxDegPerFrame) * st.unit
                if ang > step then
                    local cross = fx * tz - fz * tx
                    local a = (cross >= 0) and step or -step
                    local c, sn = math.cos(a), math.sin(a)
                    tx, tz = fx * c - fz * sn, fx * sn + fz * c
                end
            end
        end
        hunter:call(TURN, Vector3f.new(tx, 0, tz), 180.0); rg.turned = true
    end)
    if not ok then rg.err = true; logf("rage: turning failed: %s", tostring(err)) end
end

local function rage_step(controller, hunter, short, prevName, fromHook)
    local charging = short == "cSpiritCharge"
    local slashing = short == "cSpiritVerticalSlash" or short == "cSpiritVerticalSlash2"
    if not charging and not slashing then
        if rg.phase then logf("rage: ended in %s", tostring(short)); rage_end_turn(hunter); rg.phase = nil end
        return
    end
    rg.hunter, rg.controller = hunter, controller
    local obj = hunter:get_GameObject()
    local m = obj and obj:call("getComponent(System.Type)", motion_t); if not m then return end
    if not ensure_bank(m) then return end
    local layer = m:call("getLayer", 0); if not layer then return end
    local bank, id, frame = layer:call("get_MotionBankID"), layer:call("get_MotionID"), layer:call("get_Frame")
    local ours = bank == BANK and id == rg.id
    if charging then
        if rg.phase ~= "entry" and rg.phase ~= "loop" then
            local e = (prevName == "cStrongSideSlash" or prevName == "cSpiritSideSlash") and RAGE.entryWide
                or prevName == "cTackle" and RAGE.entryTackle or RAGE.entry
            rg.phase, rg.id, rg.len, rg.frame = "entry", e[1], e[2], 0
            rg.t0, rg.yOff = st.now, nil
            play(layer, rg.id, 0, 8); logf("rage: charge entry %d over %d:%d (from %s)", rg.id, bank, id, tostring(prevName))
        elseif not ours then
            play(layer, rg.id, rg.frame + 1, 0)     -- the game changed its own charge animation (level up): put ours back
        elseif rg.phase == "entry" and RAGE.after[rg.id] then
            local nx = RAGE.after[rg.id]
            if frame >= rg.len - nx[3] then rg.id, rg.len = nx[1], nx[2]; play(layer, rg.id, 0, nx[4]); frame = 0 end
        elseif rg.phase == "entry" and frame >= rg.len - 2 then
            rg.phase, rg.id, rg.len = "loop", RAGE.loop[1], RAGE.loop[2]; play(layer, rg.id, 0, 0); frame = 0
        elseif rg.phase == "loop" and frame >= rg.len - 2 then
            play(layer, rg.id, 0, 0); frame = 0
        end
        if ours then rg.frame = frame end
        if not rg.yOff and not fromHook and rg.t0 then
            local okk, on = pcall(function() return controller:get_MergedVirtualInput():getKey(KEY_Y):get_On() end)
            if okk and on == false then
                rg.yOff = true
                -- The game does not see the release under the Rise animation, so its True Charged Slash is asked for here.
                if spirit1_index then request_action(hunter, spirit1_index, "rage release") end
            end
        end
        return      -- no turning during the charge (as in Rise)
    end
    -- release
    if rg.phase ~= "slash" and rg.phase ~= "back" then
        local d = stick_dir(controller)
        local backward = false
        if d then
            pcall(function()
                local f = obj:get_Transform():call("get_AxisZ")
                local dot = (f.x * d.x + f.z * d.z) / math.sqrt(d.x * d.x + d.z * d.z)
                backward = dot < -0.5; logf("rage: aim dot %.2f", dot)
            end)
        end
        rg.dir = d
        -- Released early, the body still faces up to 100 degrees away from the slash. A short blend makes it spin round.
        local early = rg.phase == "entry" and rg.id ~= 341 and rg.len - rg.frame > 24
        if backward then
            rg.phase, rg.id, rg.len, rg.frame = "back", RAGE.back[1], RAGE.back[2], 0; play(layer, rg.id, 0, early and 14 or 6)
            rg.turnUntil = st.now + steps(RAGE.back[2])
        else
            rg.phase, rg.id, rg.len, rg.frame = "slash", RAGE.slash, 312, 0; play(layer, rg.id, 0, early and 14 or 8)
            rg.turnUntil = st.now + steps(RAGE.turnFrames)
        end
        logf("rage: release (%s%s) over %d:%d in %s", rg.phase, early and ", early" or "", bank, id, short)
        return
    end
    if not ours then play(layer, rg.id, rg.frame + (fromHook and 1 or 2), 0)     -- the game restarted its own animation (second stage): put ours back
    elseif rg.phase == "back" and frame >= rg.len - 2 then
        rg.phase, rg.id, rg.len = "slash", RAGE.slash, 312; play(layer, rg.id, RAGE.back[3], 0); frame = RAGE.back[3]
    end
    if ours then rg.frame = frame end
    if fromHook then return end
    -- Rise turns at a constant 5.73 degrees a frame from the first frame of the release until it faces the stick.
    if rg.dir and st.now <= rg.turnUntil then rage_turn(hunter, obj, rg.dir, rg.turnUntil - st.now + 1)
    elseif st.now > rg.turnUntil then rage_end_turn(hunter) end
end

-- Action Guide: the game converts the id of the current move in one place. The mod's own ids go in there, so the guide shows
-- the Surge moves and Rage Slash. Their names and prompts are in the mod's ActionGuide files, which are required.
local GUIDE_BASE, GUIDE_SIDE = 95000000, 225253952
-- vanilla guide id -> its variant, per option set (1 = Surge on, 2 = Rage on, 3 = both); generated with the data files
local GUIDE_VAR = {
    [1] = { [-2072799872] = 95001000, [-1804493312] = 95001002, [-1769468672] = 95001003, [-1673173760] = 95001005, [-1048909184] = 95001009, [-646299520] = 95001014, [-421454208] = 95001015, [6220] = 95001022, [8457] = 95001023, [9436] = 95001024, [22640] = 95001026, [25464] = 95001027, [146633456] = 95001030, [190453744] = 95001031, [225253952] = 95001033, [276684864] = 95001034, [506494304] = 95001036, [965163840] = 95001039, [1055490688] = 95001040, [1078484480] = 95001041, [1081794688] = 95001042, [1449509120] = 95001046, [1652940800] = 95001048, [2095506176] = 95001051 },
    [2] = { [-1769468672] = 95002003, [-1688233344] = 95002004, [-1634469120] = 95002006, [-1298833664] = 95002007, [-1156222080] = 95002008, [18420] = 95002025, [218188736] = 95002032, [559772672] = 95002037, [1248748160] = 95002043, [1405301888] = 95002045, [1449509120] = 95002046, [2095506176] = 95000329 },
    [3] = { [-2072799872] = 95003000, [-1804493312] = 95003002, [-1769468672] = 95003003, [-1688233344] = 95003004, [-1673173760] = 95003005, [-1634469120] = 95003006, [-1298833664] = 95003007, [-1156222080] = 95003008, [-1048909184] = 95003009, [-646299520] = 95003014, [-421454208] = 95003015, [6220] = 95003022, [8457] = 95003023, [9436] = 95003024, [18420] = 95003025, [22640] = 95003026, [25464] = 95003027, [146633456] = 95003030, [190453744] = 95003031, [218188736] = 95003032, [225253952] = 95003033, [276684864] = 95003034, [506494304] = 95003036, [559772672] = 95003037, [965163840] = 95003039, [1055490688] = 95003040, [1078484480] = 95003041, [1081794688] = 95003042, [1248748160] = 95003043, [1405301888] = 95003045, [1449509120] = 95003046, [1652940800] = 95003048, [2095506176] = 95000330 },
}
local function guide_convert(id)
    if not cfg.enabled or GS_BRACER_BUSY == true then return nil end
    if st.active and st.cur and id == GUIDE_SIDE then
        local m = st.cur; if m == DRAW or m == DODGE_IN then m = 213 end
        if INFO[m] then return GUIDE_BASE + m end
    end
    local set = GUIDE_VAR[(cfg.surge and 1 or 0) + (cfg.rage and not GS_BRACER_BOOST and 2 or 0)]
    return set and set[id]
end
-- The boost mod asks for the Surge id first and then marks it as boosted. Otherwise the guide shows the normal moves while boosted.
GS_SURGE_GUIDE = guide_convert
do
    local t = sdk.find_type_definition("app.GUIActionGuideParamGetter")
    local m = t and t:get_method("getConvertPLActionGuideID")
    if m then
        local pl, bad
        sdk.hook(m, function(args) pl = args[2] end, function(ret)
            if bad or not pl then return ret end
            local ok, err = pcall(function()
                local o = sdk.to_managed_object(pl)
                if not o or not st.gs then return end
                local id = guide_convert(o:get_field("ActionGuideID"))
                if id then o:set_field("ActionGuideID", id) end
            end)
            if not ok then bad = true; logf("ERROR guide: %s", tostring(err)) end
            return ret
        end)
    else logf("guide: getConvertPLActionGuideID not found") end
end
local LEN = { [213] = 196, [214] = 198, [215] = 177, [216] = 139, [217] = 211, [218] = 170, [219] = 213, [220] = 194, [221] = 231, [248] = 213, [252] = 170,
    [300] = 44, [301] = 50, [302] = 46, [303] = 57, [304] = 37, [305] = 42, [308] = 33, [309] = 42, [311] = 54, [312] = 78, [313] = 39, [317] = 61, [319] = 30,
    [321] = 30, [322] = 30, [323] = 62, [324] = 97, [325] = 68, [326] = 99, [327] = 44, [329] = 312, [335] = 122, [336] = 97, [337] = 41, [338] = 34, [340] = 60, [341] = 69, [342] = 54 }      -- frames of every clip
-- the carrier action is running: put the first animation of the asked move on it
local function begin(layer, bank, id, frame)
    local first = FIRST[st.starting]; st.link = nil
    if st.starting == "F" and st.variant == "draw" and st.drawOver then
        first = DRAW; local f = st.drawOver.frame + (st.now - st.drawOver.seen) * (st.drawOver.rate or 1)
        if st.drawOver.sameFrame and bank == BANK and id == DRAW then logf("draw: carried on at f%.0f (taken over in the same frame the attack began)", frame)
        else play(layer, DRAW, f, 0); logf("draw: carried on at f%.0f", f) end   -- already running since the draw began: carry on, no restart, no blend
        st.drawOver = nil
    elseif st.starting == "F" and st.variant == "draw" then first = DRAW; play(layer, DRAW, 16, 14)   -- Rise's first 13 frames have the sword still on the back (it flips 176 deg into the hand at 14); Wilds has already spent ~12 frames drawing by now
    elseif st.starting == "F" and st.variant == "dodge" then
        first = DRAW; play(layer, DODGE_IN, 0, 6); st.link = { id = DODGE_IN, len = 44, next = DRAW, enter = 42 }
    elseif st.startId or not way_in(layer, st.starting) then
        first = st.startId or first
        local plain = not st.startId and st.way and st.way[st.starting]
        local blend = plain and plain.blend or st.startId and 8 or (st.variant == "offset" and OFFSET_START_BLEND or st.fromBoost and BOOST_BLEND or START_BLEND)
        st.blend = (st.startFrame or 0) + blend
        play(layer, first, st.startFrame or 0, blend); logf("start blend %d frames%s", blend, st.fromBoost and " (out of another slash)" or "")
    end
    st.active, st.cur, st.variant, st.startId = true, first, nil, nil
    logf("start %s -> %d (native was %d:%d f%.0f)", st.starting, st.cur, bank, id, frame)
    st.inLink = bank == 20 and id ~= 214
    st.starting, st.want, st.startFrame = nil, nil, 0; st.status = "playing " .. st.cur
end
-- Begun out of an offset or Boost move, the game's action still has its Wide Slash to come and would play it after the Surge slash.
-- The end of the Surge slash goes back on instead, and the action ends there as usual.
re.on_pre_application_entry("UpdateMotion", function()
    if not st.inLink or not st.active then return end
    pcall(function()
        local layer = st.hunterObj:get_GameObject():call("getComponent(System.Type)", motion_t):call("getLayer", 0)
        if layer:call("get_MotionBankID") ~= 20 or layer:call("get_MotionID") ~= 214 then return end
        st.inLink = false
        if st.seenId == st.cur and st.seenFrame >= LEN[st.cur] - 8 then play(layer, st.cur, st.seenFrame, 0); logf("wide slash after %d dropped", st.cur) end
    end)
end)
-- The game never asks for Y + B out of a Boost move, only for Y or B. Without this note the Rising Slash would come out as a Falling Slash.
local CHORD_MEMORY = 0.8
local function note_chord(controller)
    local input = controller:get_MergedVirtualInput(); local kY, kB = input:getKey(KEY_Y), input:getKey(KEY_B)
    if kY:get_OnTrigger() or kB:get_OnTrigger() then st.chordAt = kY:get_On() and kB:get_On() and os.clock() or nil end
end
local function step(controller, hunter)
    local clock = os.clock(); local took = (clock - (st.clock or clock)) * 60; st.clock = clock
    if took > 0.1 and took < 6 then st.unit = st.unit + (took - st.unit) * 0.1 end
    st.now = st.now + 1; st.hunterObj = hunter; st.controllerObj = controller; st.idle = false
    -- the Great Sword Boost mod owns the great sword while one of its moves runs. "open": a move asked for after it may already be starting.
    local bracer = GS_BRACER_BUSY
    if bracer then
        st.boostAt = os.clock()
        if st.active or st.starting and bracer == true then reset("boost bracer move") end
        st.pendAt, st.want, st.upg, st.upgrade, st.swapPend, st.chargeLink, st.drawOver, st.drawAt, st.drawTried, st.pass, st.lastName = nil, nil, nil, false, nil, nil, nil, nil, nil, false, ""
        if rg.phase then rage_end_turn(hunter); rg.phase = nil end
        if bracer == "open" then note_chord(controller) end
        return
    end
    if not cfg.enabled then
        st.idle = true
        if st.active or st.starting then reset("disabled") end
        if rg.phase then rage_end_turn(hunter); rg.phase = nil end
        return
    end
    st.gs = hunter:get_WeaponType() == 0
    if hunter:get_WeaponType() ~= 0 then if st.active or st.starting then reset("not great sword") end return end
    if not carrier_index and st.now % 60 == 0 then read_move_numbers("app.Wp00Action.SetID") end      -- the Ascendance beta has the numbers only there
    local action = hunter:get_BaseActionController():get_CurrentAction()
    local full = action and action:get_type_definition():get_full_name() or "none"
    local short = full:match("^app%.Wp00Action%.(.+)$")
    local prevName = st.lastName; st.lastName = full:match("%.(c%w+)$") or ""
    st.idle = st.lastName == "cIdle" and not st.active and not st.starting
    st.scsFrame = nil
    if cfg.rage and cfg.rage_rise_timing and short == "cStrongVerticalSlash" then
        pcall(function()
            local o = hunter:get_GameObject(); local m = o and o:call("getComponent(System.Type)", motion_t); local l = m and m:call("getLayer", 0)
            st.scsFrame = l and l:call("get_Frame")
        end)
    end
    if cfg.rage or rg.phase then
        local okr, errr = pcall(rage_step, controller, hunter, cfg.rage and short or nil, prevName)
        if not okr and tostring(errr) ~= st.lastErr then st.lastErr = tostring(errr); logf("ERROR rage: %s", st.lastErr) end
    end
    if not short then
        if st.active or st.starting then reset("action " .. full) end
        st.drawOver, st.drawAt, st.drawTried = nil, nil, nil
        -- Sword sheathed: have the bank loaded before the first draw slash, or its start shows the game's draw instead.
        if cfg.surge and st.now % 30 == 0 then pcall(function()
            local o = hunter:get_GameObject(); local m = o and o:call("getComponent(System.Type)", motion_t)
            if m and ensure_bank(m) then st.bankReady = true end
        end) end
        return
    end

    local input = controller:get_MergedVirtualInput()
    local kY, kB = input:getKey(KEY_Y), input:getKey(KEY_B)
    local yOn, bOn, yT, bT = kY:get_On(), kB:get_On(), kY:get_OnTrigger(), kB:get_OnTrigger()

    -- Rage Slash out of the Strong Charged Slash: the game only takes a fresh Y press inside its window (remembered
    -- from frame 54, usable 60-133). A Y that is already held then starts the charge too, as in Rise.
    if cfg.rage and short == "cStrongVerticalSlash" and spirit_charge_index then
        if yOn and not st.rageHeld then
            local obj = hunter:get_GameObject()
            local mm = obj and obj:call("getComponent(System.Type)", motion_t); local ly = mm and mm:call("getLayer", 0)
            local f = ly and ly:call("get_Frame") or 0
            if ly and ly:call("get_MotionBankID") == 20 and f >= (cfg.rage_rise_timing and not GS_BRACER_BOOST and RAGE.riseEntryFrame or 60) and f <= 133 then
                st.rageHeld = true
                logf("Y held at f%.0f of the Strong Charged Slash: starting the Rage charge", f)
                request_action(hunter, spirit_charge_index, "rage charge (Y held)")
            end
        end
    elseif st.rageHeld then st.rageHeld = nil end

    -- The wind-up is only carried on by the charge it led into. Kept longer, the next Rising Slash would start just before its hit.
    if st.offLast and short ~= "cParryCharge" and short ~= "cIdleToParryCharge" and st.now - st.offLast.at > 15 then st.offLast = nil end
    -- Strong Charge reached from a stage III move: show the Rise transition while the game's charge is already running
    if st.chargeLink then
        local c = st.chargeLink
        if short ~= (c.action or "cStrongCharge") then
            if c.started or st.now - c.at > 15 then st.chargeLink = nil end
        else
            local obj = hunter:get_GameObject()
            local m = obj and obj:call("getComponent(System.Type)", motion_t); local layer = m and m:call("getLayer", 0)
            if layer then
                local bank, id, frame = layer:call("get_MotionBankID"), layer:call("get_MotionID"), layer:call("get_Frame")
                if not c.started then
                    c.started = true; c.native = (bank == 21) and id or (c.def or 12)   -- 21:12 = the game's strong charge pose
                    play(layer, c.id, c.from or 0, c.blend or 8, c.bank)
                    logf("charge transition %d playing over %d:%d", c.id, bank, id)
                elseif bank == (c.bank or BANK) and id == c.id then
                    c.frame = frame
                    if c.off and st.offLast then st.offLast.frame = frame end
                    if frame >= c.len - 2 then play(layer, c.native or 12, 0, c.out or 10, 21); st.chargeLink = nil; logf("charge transition done") end
                elseif c.off and bank == 21 then
                    c.native = id; play(layer, c.id, (c.frame or c.from) + 1, 0, c.bank)   -- the game moved on to its next charge loop: keep the wind-up showing
                else
                    logf("charge transition ended early at %d:%d f%.0f", bank, id, frame); st.chargeLink = nil
                end
            end
        end
    end

    if st.swapLock then return end      -- just swapped: watch_swap keeps Y and B until both are let go
    local lt = cfg.swap_combo and (yT or bT or st.pendAt) and lt_held()      -- the pad is only asked while a press is being read

    if cfg.surge and not st.bankReady then pcall(function()
        st.bankReady = ensure_bank(hunter:get_GameObject():call("getComponent(System.Type)", motion_t))
    end) end
    if not cfg.surge or not st.bankReady then      -- no animations, no Surge: the buttons stay with the game
        st.drawOver, st.drawAt, st.drawTried = nil, nil, nil
        -- Wilds moveset: only watch for LT + Y + B from a neutral stance. A lone Y or B with LT held is
        -- held back for CHORD frames, then handed to the game unchanged.
        if st.active or st.starting then reset("moveset off") end
        local p = st.swapPend
        if not p and lt and NEUTRAL[short] and (yT or bT) then p = { at = st.now, y = false, b = false }; st.swapPend = p end
        if p then
            p.y, p.b = p.y or yOn, p.b or bOn
            if p.y and p.b then kY:clear(); kB:clear(); swap_moveset()
            elseif st.now - p.at >= CHORD then
                st.swapPend = nil
                local k = p.y and kY or kB
                if k:get_On() then k:set_OnTrigger(true) end
            else kY:clear(); kB:clear() end
        end
        return
    end

    -- Y+B was handed to the game (offset entry): leave the buttons alone until they are let go
    if st.pass and not st.starting then
        if yOn or bOn then st.pendAt = nil; return end
        st.pass = false
    end

    -- Rise swings from the first frame of the draw, so its clip lies over the game's draw and carries on into the attack.
    if short == "cWpMoveOn" then   -- only the moving draw is a draw attack; a standing Y (cWpOn) just draws the sword, as in the unmodded game
        st.drawAt = st.drawAt or st.now
        local d = st.drawOver
        if (d or (yOn and st.now - st.drawAt <= 4)) and not st.active then
            local o = hunter:get_GameObject()
            local mm = o and o:call("getComponent(System.Type)", motion_t); local ly = mm and mm:call("getLayer", 0)
            if ly and ensure_bank(mm) then
                if not d then
                    lay_draw(ly); logf("draw: Rise draw slash laid over %s (was %d:%d)", short, st.drawOver.bank, st.drawOver.id)
                elseif ly:call("get_MotionBankID") == BANK and ly:call("get_MotionID") == DRAW then
                    local f = ly:call("get_Frame")
                    if f > d.frame and st.now > d.seen then d.rate = (f - d.frame) / (st.now - d.seen) end   -- below 60 fps a step is more than one animation frame
                    d.frame, d.seen = f, st.now
                else local f = d.frame + (st.now - d.seen) * (d.rate or 1); play(ly, DRAW, f, 0); logf("draw: game put its own animation back, Rise clip restored at f%.0f", f) end
            end
        end
    elseif st.drawOver and st.now - st.drawOver.seen > 6 then st.drawOver = nil end
    if short == "cWpMoveOn" then
        -- The Rise clip replaces the animation that asks for the attack, so the attack is started here, tap or hold.
        if (yOn or st.drawOver) and not st.drawTried and not st.starting and not st.active and carrier_index and st.now - st.drawAt >= 9 then
            st.drawTried = true
            st.starting, st.startAt, st.startFrame, st.variant, st.startId = "F", st.now, 0, "draw", nil
            logf("draw: starting the attack at draw frame %d (%s)", st.now - st.drawAt, yOn and "Y held" or "tap")
            if not request_action(hunter, carrier_index, "carrier (held draw)") then st.starting, st.variant = nil, nil end
        end
    else st.drawAt, st.drawTried = nil, nil end

    if OFFSET_SLASH[short] and not st.active and not st.starting then
        local taken = offset_to_rising(hunter, yOn and bOn, yT or bT)
        if taken then kY:clear(); kB:clear(); return end
    else st.risingAsked = nil end

    local owns = st.active or st.starting or NEUTRAL[short]
    if not owns then st.pendAt = nil; return end

    -- A lone Y or B from neutral starts at once (no waiting to see whether it becomes Y+B). If the other button lands
    -- within CHORD frames the move that just began is swapped for the Rising Slash, which is not visible that early.
    if st.upg then
        if st.now > st.upg.untilN then st.upg = nil
        elseif (st.upg.first == "F" and bOn) or (st.upg.first == "V" and yOn) then
            st.upgrade = st.upg.blend or 4
            st.upg, st.pendAt, st.want = nil, nil, nil
            yT, bT = false, false
        end
    end
    -- collect a press; mid-combo (or with LT held) wait CHORD frames so Y+B is not read as Y then B
    if yT or bT then
        if not st.pendAt then st.pendAt, st.pendY, st.pendB = st.now, false, false; st.pressN = st.now end
    end
    if st.pendAt then
        st.pendY, st.pendB = st.pendY or yOn, st.pendB or bOn
        local fast = not lt and not st.active and not st.starting
        if (st.pendY and st.pendB) or st.now - st.pendAt >= CHORD or fast then
            st.want = (st.pendY and st.pendB) and "R" or (st.pendY and "F" or "V")
            if fast and st.want ~= "R" then st.upg = { untilN = st.pendAt + CHORD, first = st.want } end
            st.wantAt, st.pendAt = st.now, nil
            if st.want == "R" and lt and not st.active and not st.starting then
                kY:clear(); kB:clear(); swap_moveset(); return
            end
        end
    end
    kY:clear(); kB:clear()     -- the game never sees Y/B while the script owns the combo

    if not st.active and not st.starting and not st.upgrade and not st.want and st.now % 30 ~= 0 then return end     -- sword drawn, nothing asked: no work
    local obj = hunter:get_GameObject()
    local m = obj and obj:call("getComponent(System.Type)", motion_t); local layer = m and m:call("getLayer", 0)
    if not layer then return end
    local bank, id, frame = layer:call("get_MotionBankID"), layer:call("get_MotionID"), layer:call("get_Frame")

    if not st.active and st.now % 30 == 0 then pcall(ensure_bank, m) end   -- have the bank loaded before the first press
    if st.upgrade then
        local blend = st.upgrade; st.upgrade = false
        if st.starting then st.starting = "R"; logf("second button: start becomes Rising")
        elseif st.active and (st.cur == FIRST.F or st.cur == FIRST.V) and (frame < 10 or st.link and st.link.way) then
            st.link = nil
            if not way_in(layer, "R") then play(layer, FIRST.R, 0, st.fromBoost and BOOST_BLEND or blend) end; st.cur = FIRST.R; st.status = "playing " .. st.cur; logf("second button: swapped to Rising at f%.0f", frame)
        end
        st.rHold = (st.pressN or st.now) + hold_steps()
    end
    if st.starting then
        if full == CARRIER then
            if not ensure_bank(m) then
                if st.now - st.startAt > 120 then attachedTo = nil; reset("bank not found") end
                return
            end
            begin(layer, bank, id, frame)
        elseif NEUTRAL[short] and st.now - st.startAt >= 2 and st.askedAgain ~= st.startAt then
            st.askedAgain = st.startAt       -- the game changed its own step in the same frame and dropped the request
            request_action(hunter, carrier_index, "carrier (again)")
        elseif st.now - st.startAt > 20 then reset("carrier did not start, action " .. short)
        end
        return
    end

    if not st.active then
        -- neutral: a committed press starts the carrier (native Wide Slash) by handing the game a B press
        if st.want == "F" and cfg.rage and cfg.rage_shortcut and spirit_charge_index and NEUTRAL[short] and st.now - st.wantAt <= BUFFER then
            -- Test option: Y from standing or walking begins the Rage charge at once.
            st.want, st.upg = nil, nil
            request_action(hunter, spirit_charge_index, "rage charge (test shortcut)")
            return
        end
        if st.want and st.now - st.wantAt <= BUFFER then
            st.starting, st.startAt, st.startFrame, st.variant = st.want, st.now, 0, nil
            st.rHold = st.want == "R" and (st.pressN or st.now) + hold_steps() or nil
            logf("request %s from %s", st.want, short)
            if not request_action(hunter, carrier_index, "carrier") then kB:set_On(true); kB:set_OnTrigger(true) end
        end
        return
    end

    -- Y+B kept held after a Rising Slash began: switch to the game's own offset charge
    -- As in the unchanged game, no second offset charge comes straight out of an offset move.
    if st.rHold and (not cfg.offset_hold or st.way) then st.rHold = nil end
    if st.rHold then
        if not (yOn and bOn) then st.rHold = nil
        elseif st.now >= st.rHold then
            st.rHold = nil
            local cid, cfr = layer:call("get_MotionID"), frame
            local cblend = cid == FIRST.R and math.max(0, (st.blend or 0) - frame) or 0      -- the blend the slash began with may still be running
            local clen = OFFHOLD[cid] and OFFHOLD[cid] + 2
            if not clen then st.rHold = st.now + 1          -- still in the link animation before the Rising Slash: wait for the slash itself
            elseif cfr > OFFHOLD[cid] then clen = nil       -- the sword is already on the ground: it stays a Surge Rising Slash
            else logf("Y+B held: offset charge under %s f%.0f", tostring(st.cur), frame) end
            if not clen then -- nothing to do this frame
            elseif (request_action(hunter, parry_index, "offset charge") or request_action(hunter, parry_index2, "offset charge (from idle)")) then
                kY:set_On(yOn); kB:set_On(bOn); st.pass = true; reset("handed over to offset charge")
                st.chargeLink = { id = cid, bank = BANK, len = clen, from = cfr, blend = cblend, out = 14, action = "cParryCharge", def = 18, at = st.now, started = false, off = true }
                st.offLast = { id = cid, frame = cfr, at = st.now }
                return
            else reset("offset charge refused"); return end
        end
    end

    -- active
    if full ~= CARRIER then
        if st.now - (st.beganAt or -9) > 1 then
            local want = NEUTRAL[short] and st.wantAt == st.now and st.want or nil       -- pressed just as the move ended: it starts the next one
            reset("left carrier for " .. short); st.want = want
        end
        return
    end
    if bank ~= BANK then reset(string.format("motion changed to %d:%d", bank, id)) return end
    -- How far the animation moves per game frame. The game moves a new one on before it is drawn, so joins without a blend start that much earlier.
    if id == st.seenId and frame > st.seenFrame then st.adv = math.min(frame - st.seenFrame, 3) end
    st.seenId, st.seenFrame = id, frame
    local adv = st.adv or 1
    if st.link then
        if id ~= st.link.id then st.link = nil
        elseif frame >= st.link.len - 2 then
            local l = st.link; st.link = nil
            if l.via then      -- second link animation (Rise: 396 -> 381 from f47 -> Vortex Slash III)
                play(layer, l.via.id, l.via.from, 0); st.link = { id = l.via.id, len = l.via.len, next = l.next, enter = l.enter }
            else
                enter_move(layer, l.next, math.max(0, l.way and l.enter + frame - (l.len - 2) or (l.seam and frame or l.enter - 1 + frame - (l.len - 2)) - adv), l.out or 0)
                st.cur = l.next; st.status = "playing " .. st.cur
            end
        end
        return
    end
    if id == RISE_OFFSET.id and landed_offset(hunter, frame) then reset("offset landed") return end
    local cont = CONT[st.cur]
    if cont and id == st.cur and frame >= cont.at then play(layer, cont.next, frame + 1.3 - adv, 0); st.cur = cont.next; st.status = "playing " .. st.cur end
    local info = INFO[st.cur]; if not info then return end
    -- which frame of which animation the current press was made on (hit stop freezes the frame, so it is recorded, not computed)
    if st.want and st.wantSeen ~= st.wantAt then st.wantSeen, st.wantFrame, st.wantMot = st.wantAt, frame, id end
    local fresh = st.want and st.now - st.wantAt <= BUFFER
    local win
    local rise = RISE[st.cur]
    if rise then
        -- Rise's own rule: a press counts for a window if it was made no earlier than `pre` frames before the window
        -- opens; it fires on the first frame inside the window. Outside every window nothing happens.
        fresh = false
        if st.want then
            local pf = (st.wantMot == id) and st.wantFrame or -1000
            for _, w in ipairs(rise) do
                local pre = type(w.pre) == "table" and w.pre[st.want] or w.pre
                if (not w.only or w.only == st.want) and frame >= w.from and (w.to == 0 or frame <= w.to) and pf >= w.from - pre then win = w; fresh = true; break end
            end
        end
    end
    if not fresh then return end
    if win and win.again then
        local bl = type(win.blend) == "table" and win.blend[st.want] or win.blend
        logf("late restart %d f%.0f -%s-> %d (pressed f%.0f)", st.cur, frame, st.want, FIRST[st.want], st.wantFrame or -1)
        st.way = nil; st.rHold = (st.want == "R" and st.now - st.wantAt <= 3) and st.wantAt + hold_steps() or nil
        play(layer, FIRST[st.want], 0, bl); st.cur = FIRST[st.want]; st.status = "playing " .. st.cur
        st.want = nil; return
    end
    if info.s < 3 then
        if frame >= info.cancel then
            local nx = (win and win.next and win.next[st.want]) or NEXT[st.cur][st.want]
            local wb = win and (type(win.blend) == "table" and win.blend[st.want] or win.blend) or 10
            local blend = (st.cur == DRAW) and 14 or wb   -- the draw slash leaves the right hand ~34 cm off where the links expect it (a snap in Rise): blend longer
            if nx[3] then play(layer, nx[3], 0, blend); st.link = { id = nx[3], len = nx[4], next = nx[1], enter = nx[2], via = nx[5] }
            else enter_move(layer, nx[1], nx[2], blend) end
            logf("chain %d f%.0f -%s-> %d%s", st.cur, frame, st.want, nx[1], nx[3] and (" via " .. nx[3]) or "")
            -- offset only for a press made once the move could already be cancelled; an early (buffered) press is always the Surge move
            st.way = nil; st.rHold = (st.want == "R" and st.now - st.wantAt <= 3) and st.wantAt + hold_steps() or nil
            st.cur, st.want = nx[1], nil; st.status = "playing " .. st.cur
        end
    elseif win and win.charge then
        -- Y after a stage III move: Strong Charge (hold Y to charge), as in Rise. From there it is the normal Wilds chain.
        do
            -- As in Rise, the charge starts counting the moment Y is pressed: the Strong Charge action begins now and
            -- the Rise transition animation plays on top of it, then blends into the game's charge pose.
            logf("strong charge from %d f%.0f via %d", st.cur, frame, info.clink[1])
            st.want = nil
            local cl = info.clink
            if request_action(hunter, charge_index, "strong charge") then
                kY:set_On(yOn); reset("handed over to strong charge")
                st.chargeLink = { id = cl[1], len = cl[2], at = st.now, started = false, blend = win.blend }
            end
        end
    elseif frame >= info.restart then
        logf("restart %d f%.0f -%s-> %d", st.cur, frame, st.want, FIRST[st.want])
        st.way = nil; st.rHold = (st.want == "R" and st.now - st.wantAt <= 3) and st.wantAt + hold_steps() or nil
        play(layer, FIRST[st.want], 0, 8); st.cur, st.want = FIRST[st.want], nil; st.status = "playing " .. st.cur
    end
end

-- Late in the standing draw the sword is already in front, so the draw slash would jump there. The normal first slash fits.
local DRAW_DONE = 28
local function draw_is_done(hunter)
    local ok, frame = pcall(function()
        local layer = hunter:get_GameObject():call("getComponent(System.Type)", motion_t):call("getLayer", 0)
        return layer:call("get_Frame")
    end)
    return ok and frame >= DRAW_DONE
end
-- The game's own requests for the first charge, the plain Wide Slash and the plain Rising Slash become Surge moves
-- (covers presses made outside a neutral stance, e.g. out of a dodge). The action is swapped for the carrier in place.
local hookErr, skipRet, skipFail, skipRetFail = false, false, false, false
local function on_request(args)
    local skip = false
    if st.own or not cfg.enabled or GS_BRACER_BUSY == true or GS_BRACER_OWN then return end
    local ok, err = pcall(function()
        local h = sdk.to_managed_object(args[2])
        if not h or not h:get_IsMaster() or h:get_WeaponType() ~= 0 then return end
        if sdk.to_int64(args[3]) ~= LAYER_BASE or (sdk.to_int64(args[5]) & 0xff) ~= 0 then return end
        local id = args[4]
        if sdk.get_native_field(id, action_id_t, "_Category") ~= 2 then return end
        local idx = sdk.get_native_field(id, action_id_t, "_Index")
        -- LT + Y + B swap, second route: the game itself has recognised Y+B (it asks for the Rising Slash or the offset
        -- charge) while LT is held in a neutral stance. Its own Y+B tolerance is wider than the script's 2-frame window.
        if cfg.swap_combo and not st.swapLock and (idx == up_index or idx == parry_index or idx == parry_index2) and not st.active and not st.starting
            and NEUTRAL[st.lastName or ""] and lt_held() then
            logf("game asked for Y+B action %d with LT held in %s: moveset swap", idx, tostring(st.lastName))
            st.pendAt, st.want, st.swapPend = nil, nil, nil
            swap_moveset(); skip, skipFail = true, true; return
        end
        -- In Rise only a dodge follows the Rage Slash, so the game's follow-ups and the Surge openers are dropped.
        if cfg.rage and rg.phase and (st.lastName == "cSpiritVerticalSlash" or st.lastName == "cSpiritVerticalSlash2")
            and (REDIRECT[idx] or idx == carrier_index or idx == up_index or idx == parry_index or idx == parry_index2) then
            skip, skipFail = true, true; return
        end
        if cfg.rage and cfg.rage_rise_timing and not GS_BRACER_BOOST and idx == spirit_charge_index and st.scsFrame and st.scsFrame < RAGE.riseEntryFrame then
            skip, skipFail = true, true; return      -- Rise: the Rage charge cannot start before frame 71 of the Strong Charged Slash
        end
        if cfg.rage and cfg.rage_shortcut and REDIRECT[idx] == "F" and not st.active and not st.starting and spirit_charge_index and NEUTRAL[st.lastName or ""] then
            if request_action(h, spirit_charge_index, "rage charge (test shortcut)") then skip = true; return end
        end
        if cfg.surge and st.bankReady and not cfg.offset_hold and (idx == parry_index or idx == parry_index2) then
            -- Surge set: the Wilds offset charge is off. The animations still carry the game's "offset charge allowed"
            -- window, so a held Y+B would otherwise pull the combo into it.
            if idx == parry_index2 and not st.active and not st.starting and carrier_index and request_action(h, carrier_index, "carrier (Y+B from neutral)") then
                st.starting, st.startAt, st.startFrame, st.startId, st.variant = "R", st.now, 0, nil, nil
                logf("game asked for the offset charge from neutral -> Surge R"); skip = true; return
            end
            skip, skipFail = true, true; return
        end
        if st.active or not cfg.surge or not st.bankReady or not carrier_index then return end
        local t = REDIRECT[idx]; if not t then return end
        local fromBoost = GS_BRACER_BUSY == "open"
        if fromBoost and t ~= "R" and st.chordAt and os.clock() - st.chordAt < CHORD_MEMORY then t, st.chordAt = "R", nil; st.rHold = st.now + hold_steps() end
        if OFFSET_SLASH[st.lastName or ""] and (st.risingAsked or st.starting == "R" or st.chargeLink) then skip, skipFail = true, true; return end   -- Y or B of that Y+B, remembered by the game
        if st.starting and st.now - st.startAt < 3 then return end
        if idx ~= carrier_index then
            -- editing the id in place is ignored by the game: ask for the carrier ourselves and drop the game's request
            if not request_action(h, carrier_index, "carrier (redirect)") then return end
            skip = true
        end
        st.starting, st.startAt, st.startFrame, st.startId = t, st.now, (idx == up_index) and 8 or 0, nil
        if idx == up_index and st.offLast and (st.lastName == "cParryCharge" or st.lastName == "cIdleToParryCharge") then
            -- Y+B let go before the offset charge was ready: the game asks for a plain Rising Slash. Carry on with the
            -- Surge Rising Slash from where its wind-up stopped instead of starting it again.
            st.startId, st.startFrame = st.offLast.id, st.offLast.frame; st.chargeLink = nil
        end
        st.offLast = nil
        local from = st.lastName or ""
        if (OFFSET_SLASH[from] or fromBoost) and t ~= "R" then st.upg = { untilN = st.now + CHORD, first = t, blend = OFFSET_START_BLEND } end
        st.variant = (t == "F" and from:match("^cWp.*On$")) and "draw" or ((t == "F" and from:match("^cDodge")) and "dodge" or nil)
        if st.variant == "draw" and from == "cWpOn" and draw_is_done(h) then st.variant = nil end
        if t == "R" and from == "cParryCharge" then st.variant = "offset" end
        logf("game request %d -> Surge %s (from %s%s)", idx, t, from, st.variant and (", " .. st.variant .. " version") or "")
    end)
    if not ok and not hookErr then hookErr = true; logf("ERROR request hook: %s", tostring(err)) end
    if skip then skipRet, skipRetFail, skipFail = true, skipFail, false; return sdk.PreHookResult.SKIP_ORIGINAL end
end
do
    local ht = sdk.find_type_definition("app.HunterCharacter")
    for _, sig in ipairs(REQUESTS) do
        local mth = ht and ht:get_method(sig)
        if mth then sdk.hook(mth, on_request, function(r) if skipRet then skipRet = false; return sdk.to_ptr(skipRetFail and 0 or 1) end return r end) else logf("hook target missing: %s", sig) end
    end
end

-- When the game itself switches animation during the Rage Slash (release, second stage, charge level-up) its own
-- animation would show for one frame before the per-frame check restores ours: that is a visible flicker.
-- These two hooks run right after the game makes that switch, in the same frame, so the flicker never renders.
pcall(function()
    local m = sdk.find_type_definition("app.Wp00Action.cChargeAttackBase"):get_method("doEnter")
    if m then sdk.hook(m, function(args) rg.enterThis = args[2] end, function(r)
        local this = rg.enterThis; rg.enterThis = nil
        if this and rg.phase and cfg.rage and rg.hunter then pcall(function()
            local a = sdk.to_managed_object(this)
            local n = a:get_type_definition():get_full_name():match("%.(c%w+)$")
            if n ~= "cSpiritVerticalSlash" and n ~= "cSpiritVerticalSlash2" then return end
            local ch = a:call("get_Chara"); if not ch or ch:get_address() ~= rg.hunter:get_address() then return end
            rage_step(rg.controller, rg.hunter, n, nil, true)
        end) end
        return r
    end) end
    local j = sdk.find_type_definition("app.Wp00Action.cChargeBase"):get_method("checkSetJustMotion")
    if j then sdk.hook(j, function(args) rg.justThis = args[2] end, function(r)
        local this = rg.justThis; rg.justThis = nil
        if this and (rg.phase == "entry" or rg.phase == "loop") and cfg.rage and rg.hunter then pcall(function()
            local ch = sdk.to_managed_object(this):call("get_Chara")       -- other hunters charge too
            if ch and ch:get_address() == rg.hunter:get_address() then rage_step(rg.controller, rg.hunter, "cSpiritCharge", nil, true) end
        end) end
        return r
    end) end
end)

-- The carrier action has just begun: the Surge animation goes on in the same frame, so the Wide Slash never shows.
-- Draw attack: when the attack action begins the game shows its own first frame (sword overhead) for one frame before the
-- per-frame code puts the Rise clip back. This hook runs right after the action begins, in the same frame.
pcall(function()
    local td = sdk.find_type_definition(CARRIER); local m = td and td:get_method("doEnter")
    if not m then logf("draw: no doEnter on the carrier action (one-frame pop not covered)"); return end
    sdk.hook(m, function(args)
        st.enterThis, st.fromBoost, st.way = args[2], nil, nil
        -- read before the action begins: afterwards the game's own animation has replaced the Boost one
        if st.starting and st.hunterObj then pcall(function()
            local mm = st.hunterObj:get_GameObject():call("getComponent(System.Type)", motion_t)
            local l0 = mm:call("getLayer", 0); local bank0 = l0:call("get_MotionBankID")
            st.way = WAYS[bank0] and WAYS[bank0][l0:call("get_MotionID")]
            st.fromBoost = bank0 == BOOST_BANK or bank0 == 20 and GAME_SLASH[l0:call("get_MotionID")] and l0:call("get_Frame") > 10 or st.boostAt ~= nil and os.clock() - st.boostAt < BOOST_FADE
        end) end
    end, function(r)
        local this = st.enterThis; st.enterThis = nil
        local d = st.drawOver
        if this and st.starting and GS_BRACER_BUSY ~= true and st.hunterObj then pcall(function()
            local a = sdk.to_managed_object(this)
            if a:get_type_definition():get_full_name() ~= CARRIER then return end
            local ch = a:call("get_Chara"); if not ch or ch:get_address() ~= st.hunterObj:get_address() then return end
            local o = st.hunterObj:get_GameObject()
            local mm = o and o:call("getComponent(System.Type)", motion_t); local ly = mm and mm:call("getLayer", 0)
            if not ly then return end
            if d and st.starting == "F" and st.variant == "draw" then play(ly, DRAW, d.frame + (st.now - d.seen - 1) * (d.rate or 1), 0); d.sameFrame = true   -- the game still moves the clip on before it is drawn; starting any later skips part of the sword's turn
            elseif ensure_bank(mm) then st.beganAt = st.now; begin(ly, ly:call("get_MotionBankID"), ly:call("get_MotionID"), ly:call("get_Frame")) end
        end) end
        return r
    end)
end)

-- Draw attack, first frame: the Rise clip goes on in the same frame the game starts its draw, so the game's draw never shows.
pcall(function()
    local td = sdk.find_type_definition("app.Wp00Action.cWpMoveOn"); local m = td and td:get_method("doEnter")
    if not m then logf("draw: no doEnter on the moving draw (the game's draw shows for one frame)"); return end
    sdk.hook(m, function(args) st.drawThis = args[2] end, function(r)
        local this = st.drawThis; st.drawThis = nil
        if this and cfg.enabled and cfg.surge and not GS_BRACER_BUSY and not st.active and not st.starting and not st.swapLock and st.hunterObj then
            local ok, err = pcall(function()
                local a = sdk.to_managed_object(this)
                if a:get_type_definition():get_full_name() ~= "app.Wp00Action.cWpMoveOn" then return end
                local ch = a:call("get_Chara"); if not ch or ch:get_address() ~= st.hunterObj:get_address() then return end
                if not st.controllerObj:get_MergedVirtualInput():getKey(KEY_Y):get_On() then return end
                local o = st.hunterObj:get_GameObject()
                local mm = o and o:call("getComponent(System.Type)", motion_t); local ly = mm and mm:call("getLayer", 0)
                if not ly or not ensure_bank(mm) then return end
                logf("draw: Rise draw slash from its first frame (over %d:%d)", ly:call("get_MotionBankID"), ly:call("get_MotionID"))
                lay_draw(ly)
            end)
            if not ok then logf("ERROR draw start: %s", tostring(err)) end
        end
        return r
    end)
end)

-- LT + Y + B swaps the movesets, sheathed too. Measured in seconds, so it is equally easy at every frame rate.
-- During a move Y + B stays an attack.
local SWAP_TIME = 0.12
local SWAP_FROM = { cWpOn = true, cWpMoveOn = true, cWpOff = true, cWpMoveOff = true }
for name in pairs(NEUTRAL) do SWAP_FROM[name] = true end
local function watch_swap(controller, hunter)
    local input = controller:get_MergedVirtualInput(); local kY, kB = input:getKey(KEY_Y), input:getKey(KEY_B)
    local yOn, bOn = kY:get_On(), kB:get_On()
    if st.swapLock then                                  -- after a swap Y and B count again once both are let go
        if yOn or bOn then kY:clear(); kB:clear(); input:getKey(KEY_DRAW):clear() else st.swapLock = false end
        st.yWas, st.bWas, st.swapFirst = yOn, bOn, nil; return
    end
    local yNew, bNew = yOn and not st.yWas, bOn and not st.bWas; st.yWas, st.bWas = yOn, bOn
    if not (yNew or bNew) or not cfg.enabled or not cfg.swap_combo or not lt_held() or hunter:get_WeaponType() ~= 0 then return end
    if not st.swapFirst or os.clock() - st.swapFirst > SWAP_TIME then
        local action = hunter:get_BaseActionController():get_CurrentAction()
        local name = action and action:get_type_definition():get_full_name():match("%.(c%w+)$")
        local moving = name and (name:find("^cRun") or name:find("^cWalk") or name:find("^cDash") or name:find("^cStep"))
        st.swapFirst, st.swapIn = (moving or SWAP_FROM[name or ""]) and os.clock() or nil, name
    end
    if not (yOn and bOn) then return end
    if st.swapFirst then kY:clear(); kB:clear(); input:getKey(KEY_DRAW):clear(); st.swapFirst = nil; swap_moveset()      -- sheathed, Y also draws the sword
    else logf("LT + Y + B without a swap, during %s", tostring(st.swapIn)) end
end

local merging
sdk.hook(INPUT, function(args)
    merging = sdk.to_managed_object(args[2])
end, function(retval)
    local controller = merging; merging = nil
    GS_SURGE_MOVES = cfg.enabled and cfg.surge and st.bankReady or false         -- tells the boost mod that Y, B and Y + B belong to the Surge slashes
    GS_SURGE_RAGE = cfg.enabled and cfg.rage           -- tells the boost mod that the charge after a Strong Charged Slash is animated here
    local hunter
    local ok, err = pcall(function()
        local h = controller and controller:get_Character()
        if not h or not h:get_IsMaster() or not h:get_IsUserControl() then return end
        hunter = h; watch_swap(controller, h)
    end)
    if GS_BRACER_STEP then GS_BRACER_STEP() end        -- the boost mod reads the buttons before this one hides them
    if ok and hunter then ok, err = pcall(step, controller, hunter) end
    if not ok and tostring(err) ~= st.lastErr then st.lastErr = tostring(err); logf("ERROR %s", st.lastErr); st.active, st.starting = false, nil end
    if #logLines > 0 and st.idle and os.clock() - logSaved > 3 then save_log() end
    return retval
end)

-- Online, receiving side: plays the clip another copy of this mod named, on that player's hunter. Never touches the own hunter.
do
    local ACTION_WAIT, BANK_WAIT = 0.5, 5.0      -- seconds: for the game to start the action, and for the animations to load the first time
    local CHARGE_LINK = { [323] = true, [324] = true, [325] = true }
    local others = {}                           -- by address of the hunter

    local function runs_action(other)
        local id = other.hunter:call("get_BaseActionController"):call("get_CurrentActionID")
        return sdk.get_native_field(id, action_id_t, "_Category") == other.category and sdk.get_native_field(id, action_id_t, "_Index") == other.index
    end
    -- clips that hand over to one of the game's own charge animations: frame, motion in bank 21, blend (as on the own hunter)
    local function lead_of(other)
        if CHARGE_LINK[other.clip] then return LEN[other.clip] - 2, 12, 10 end
        if OFFHOLD[other.clip] and (other.index == parry_index or other.index == parry_index2) then return OFFHOLD[other.clip], 18, 14 end
    end
    local function step_other(address, other)
        local waited = os.clock() - other.since
        if not runs_action(other) then
            if other.started or waited > ACTION_WAIT then others[address] = nil end
            return
        end
        local object = other.hunter:call("get_GameObject")
        local motion = object and object:call("getComponent(System.Type)", motion_t); local layer = motion and motion:call("getLayer", 0)
        if not layer or other.hunter:call("get_WeaponType") ~= 0 then others[address] = nil; return end
        if not ensure_bank(motion, other) then
            if waited > BANK_WAIT then others[address] = nil; logf("online: animations did not load for another hunter") end
            return
        end
        local showing = layer:call("get_MotionBankID") == BANK and layer:call("get_MotionID") == other.clip
        local frame = showing and layer:call("get_Frame")
        if not other.started then
            other.started = true
            -- the sender repeats a clip when its game interrupted it: leave it alone if it already runs here at about the same frame
            if not showing or math.abs(frame - other.frame) > 8 then change(layer, other.clip, other.frame, other.blend) end
        elseif showing then
            other.frame = frame
            local at, id, blend = lead_of(other)
            if at and frame >= at then change(layer, id, 0, blend, 21); others[address] = nil end
        elseif other.frame >= LEN[other.clip] - 2 then others[address] = nil
        else other.frame = other.frame + 1; change(layer, other.clip, other.frame, 0) end
    end
    re.on_pre_application_entry("UpdateMotion", function()       -- before the skeletons move, so the game's own animation never shows
        for address, other in pairs(others) do
            local ok, err = pcall(step_other, address, other)
            if not ok then others[address] = nil; logf("ERROR online, clip %d dropped: %s", other.clip, tostring(err)) end
        end
    end)

    local function receive(network, packet, value)
        local clip, frame, blend = online.unpack(value)
        local hunter = cfg.enabled and LEN[clip] and network:call("get_Character"); if not hunter then return end
        others[hunter:get_address()] = { hunter = hunter:add_ref(), clip = clip, frame = frame, blend = blend, since = os.clock(),
            category = packet:get_field("ActionCategory"), index = packet:get_field("ActionIndex") }
        logf("online: clip %d from frame %d on another hunter", clip, frame)
    end
    local t = sdk.find_type_definition("app.cReplicaHunterNetwork"); local m = t and t:get_method("receivePacket_ActionInternalSync")
    if m then sdk.hook(m, function(args)
        local ours = false
        local ok, err = pcall(function()
            local packet = sdk.to_managed_object(args[3]); local value = packet:get_field("MarkedValue") & 0xFFFFFFFF
            ours = online.is_ours(value)
            if ours then receive(sdk.to_managed_object(args[2]), packet, value)
            elseif online.is_boost(value) then       -- the other mod animates that hunter now: two clips would fight every frame
                local hunter = sdk.to_managed_object(args[2]):call("get_Character")
                if hunter then others[hunter:get_address()] = nil end
            end
        end)
        if not ok then logf("ERROR online, message not read: %s", tostring(err)) end
        if ours then return sdk.PreHookResult.SKIP_ORIGINAL end      -- the number means nothing to the game
    end, function(r) return r end) else logf("online: receiver not in this game version") end
end

-- on-screen notice after a swap
local font
re.on_frame(function()
    if not st.notice then return end
    if os.clock() > st.noticeUntil then st.notice = nil return end
    pcall(function()
        font = font or imgui.load_font(nil, 40)
        local size = imgui.get_display_size()
        imgui.push_font(font)
        local w = #st.notice * 21
        local x, y = size.x * 0.5 - w * 0.5, size.y * 0.72
        draw.filled_rect(x - 28, y - 14, w + 56, 68, 0xC0000000)
        draw.text(st.notice, x, y, cfg.surge and 0xFF40C8FF or 0xFFFFFFFF)
        imgui.pop_font()
    end)
end)

apply_scroll()
re.on_draw_ui(function()
    if not imgui.tree_node("Surge Slash Combo and Rage Slash") then return end
    local function box(label, list, key)
        local changed, v = imgui.checkbox(label, list[key])
        if changed then list[key] = v; apply_scroll(); save() end
    end
    box("Enabled", cfg, "enabled")
    if st.lastErr ~= "" then imgui.text("Last error: " .. st.lastErr) end
    imgui.text("Active moveset: " .. (cfg.enabled and cfg.scroll == 1 and "Rise" or "Wilds (unchanged game)"))
    box("LT + Y + B swaps between the Rise and the Wilds moveset", cfg, "swap_combo")
    box("Surge Slash Combo", cfg.scrolls[1], "surge")
    box("Rage Slash", cfg.scrolls[1], "rage")
    box("Hold Y + B on a Rising Slash for the Wilds offset charge", cfg, "offset_hold")
    box("Rage Slash charge starts later, as in Rise", cfg, "rage_rise_timing")
    if imgui.tree_node("Testing") then
        if imgui.button("Swap moveset now") then swap_moveset() end
        box("Online: show my moves to players who also have this mod", cfg, "online")
        if online.err then imgui.text("   stopped after an error: " .. online.err) end
        box("Y from standing or walking starts the Rage Slash charge", cfg, "rage_shortcut")
        box("Write a log file (for reporting problems)", cfg, "log")
        imgui.text("Status: " .. st.status)
        imgui.tree_pop()
    end
    imgui.tree_pop()
end)
