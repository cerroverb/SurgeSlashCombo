-- Surge Slash Combo and Rage Slash for the great sword, v159.
-- Bank loading after Long Sword Boost, starting an action after Charge Blade Boost, key reading after NoFocusMode.

-- Checked first so a type renamed by a game update leaves nothing half active.
local INPUT = sdk.find_type_definition("app.cPlayerCommandController")
INPUT = INPUT and INPUT:get_method("mergeAndUpdateInput")
assert(INPUT, "Surge Slash Combo does not fit this version of the game")
local CONFIG = "gs_surge_combo.json"
local cfg = {
    enabled = true,
    surge = true,
    swap_combo = true,
    rage = true,
    rage_rise_timing = false,
    rage_shortcut = false,
    offset_hold = false,
    online = false,
    log = false,
    scroll = 1,
    scrolls = { { surge = true, rage = true }, { surge = false, rage = false } },
}
do
    local s = json.load_file(CONFIG)
    if type(s) == "table" then
        for k, v in pairs(cfg) do
            if type(s[k]) == type(v) then cfg[k] = s[k] end
        end
    end
    if cfg.scroll ~= 2 then cfg.scroll = 1 end
    local rise = type(cfg.scrolls[1]) == "table" and cfg.scrolls[1] or {}
    cfg.scrolls[1] = { surge = rise.surge ~= false, rage = rise.rage ~= false }
end

-- Ascendance's own action requests are marked so the request hook leaves them to the game.
local ascendance = { asking = false }
do
    -- Ascendance 1.0.0 moved these two modules.
    local MOVED = { wp00 = "player.wp00", boost = "player.common.boost" }
    local function module(name)
        local m = package.loaded["ascendance." .. name] or package.loaded["ascendance." .. (MOVED[name] or name)]
        return type(m) == "table" and m or nil
    end
    local function on()
        local core = module("core")
        return core ~= nil and type(core.cfg) == "table" and core.cfg.enabled == true
    end
    function ascendance.busy()
        local wp00 = module("wp00")
        return on() and wp00 ~= nil and wp00.host ~= nil
    end
    -- Rise's Rage charge sits where Ascendance charges out of a landed Strong Charged Slash.
    function ascendance.rage_charge()
        local wp00 = module("wp00")
        return on() and wp00 ~= nil and wp00.host ~= nil and wp00.host.name == "hit_true"
    end
    -- The charge only counts from ActionFlag1 of its start animation (Ascendance wp00.lua charge.wait).
    function ascendance.charge_hold(bank, id)
        local data = module("data.wp00")
        local m = data and bank == data.bank and data.motions[id]
        local flag = m and m.flags and m.flags.ActionFlag1
        return flag and flag[1][1]
    end
    function ascendance.boosted()
        local boost = module("boost")
        return on() and boost ~= nil and boost.active == true
    end
    function ascendance.watch()
        local core = module("core")
        if not core or ascendance.watched == core or type(core.request_action) ~= "function" then return end
        local request = core.request_action
        core.request_action = function(...)
            ascendance.asking = true
            local ok, result = pcall(request, ...)
            ascendance.asking = false
            if not ok then error(result, 0) end
            return result
        end
        ascendance.watched = core
    end
end
-- Great Sword Boost shares its state through the GS_ globals, nil without it.
local partner = {}
function partner.busy() return ascendance.busy() or GS_BRACER_BUSY == true end
function partner.open() return GS_BRACER_BUSY == "open" end
function partner.boosted() return ascendance.boosted() or GS_BRACER_BOOST == true end
function partner.asking() return ascendance.asking or GS_BRACER_OWN == true end

-- Rising Slash III also carries the weakest Offset Rising Slash hit while the sword leaves the ground.
local BANK, PATH = 9500, "gs_surge/motion/gs_surge_v40.motbank"
local CARRIER = "app.Wp00Action.cSideSlash"
local NEUTRAL = { cIdle = true, cMove = true, cMoveStop = true, cIdleTurn = true, cAttackToWalk = true, cAttackToWalkLater = true }
local FIRST = { F = 213, V = 214, R = 215 }
local INFO = {
    [213] = { s = 1, cancel = 74 }, [216] = { s = 2, cancel = 64 }, [217] = { s = 3, restart = 190, clink = { 323, 62 } },
    [214] = { s = 1, cancel = 75 }, [218] = { s = 2, cancel = 70 }, [219] = { s = 3, restart = 195, clink = { 324, 97 } },
    [215] = { s = 1, cancel = 80 }, [220] = { s = 2, cancel = 80 }, [221] = { s = 3, restart = 185, clink = { 325, 68 } },
}
-- The game's charge poses in bank 21 that a Surge wind-up hands over to, for own and other hunters alike.
local HANDOVER = { charge = { motion = 12, blend = 10 }, offset = { motion = 18, blend = 14 } }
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
-- From Rise's greatsword.motfsm2 PlayerFsm2Command conditions. to = 0 runs to the move's end, again restarts at stage I.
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
-- A clip carries one swing sound and one hitbox, so two-spin moves play their first spin from a second clip.
local SPLIT = { [218] = { pre = 252, before = 36, at = 40 }, [219] = { pre = 248, before = 20, at = 45 } }
-- Rise opens Falling Slash I from a sheathed draw (99 frames) or a dodge (44-frame lead-in).
local DRAW, DODGE_IN = 326, 327
local DRAW_FROM = 3   -- keeps the hit at Rise's time after the hand-over
-- Must end before clip frame 10, while the draw flag still keeps the sword on the back.
local DRAW_BLEND = 6
INFO[DRAW] = { s = 1, cancel = 74 }
NEXT[DRAW] = NEXT[213]
-- Rise stage III: Y inside the window is a Strong Charge, after it nothing happens until the restart frame.
RISE[217] = { { from = 132, to = 189, pre = 30, blend = 10, charge = true, only = "F" },
              { from = 190, to = 0, pre = 20, blend = { F = 20, V = 10, R = 20 }, again = true } }
RISE[219] = { { from = 90, to = 160, pre = 30, blend = 10, charge = true, only = "F" },
              { from = 195, to = 0, pre = 20, blend = 10, again = true } }
RISE[221] = { { from = 120, to = 170, pre = 30, blend = 15, charge = true, only = "F" },
              { from = 185, to = 0, pre = 20, blend = { F = 20, V = 10, R = 20 }, again = true } }
RISE[DRAW] = { { from = 74, to = 0, pre = 30, blend = 14 } }
-- Boost Driver cut-in per Surge clip, from the beta's Wide and Rising Slash rows. Without it the driver starts mid-swing.
GS_SURGE_DRIVER_WINDOW = {
    [213] = { 40, 64 }, [214] = { 33, 61 }, [215] = { 60, 78 }, [216] = { 26, 50 }, [217] = { 52, 78 }, [218] = { 38, 62 },
    [219] = { 48, 74 }, [220] = { 39, 57 }, [221] = { 81, 99 }, [326] = { 30, 57 }, [329] = { 50, 110 },
}
-- In the beta the boost can be switched off once a move's dodge window opens.
GS_SURGE_SWITCH_FROM = {
    [213] = 90, [214] = 85, [215] = 90, [216] = 95, [217] = 135, [218] = 70,
    [219] = 105, [220] = 90, [221] = 135, [326] = 90, [329] = 125,
}
-- The beta has no Boost Driver window on the way into the next slash.
do
    local never = { math.huge, math.huge }
    for _, id in ipairs({ 248, 252, DODGE_IN, 337 }) do
        GS_SURGE_DRIVER_WINDOW[id] = never
    end
    local function links(list)
        for _, n in pairs(list) do
            if n[3] then GS_SURGE_DRIVER_WINDOW[n[3]] = never end
            if n[5] then GS_SURGE_DRIVER_WINDOW[n[5].id] = never end
        end
    end
    for _, list in pairs(NEXT) do
        links(list)
    end
    links(LATE216)
    for id, w in pairs(GS_SURGE_DRIVER_WINDOW) do
        if w == never then GS_SURGE_SWITCH_FROM[id] = math.huge end
    end
end
-- Offset charge starts take Rise's stage III restart blend and Boost moves the game's blend. The start blend would snap.
local BOOST_BANK, BRACER_BANK, BOOST_BLEND = 520, 9511, 10
-- bank 20: out of these the game fades over 10 frames too
local GAME_SLASH = { [213] = true, [214] = true, [215] = true, [216] = true, [217] = true, [218] = true, [219] = true, [220] = true }
local BOOST_FADE = 1.0   -- seconds: the step after a Boost move is still fading out of its pose for this long
local START_BLEND, OFFSET_START_BLEND = 6, RISE[221][2].blend.R
-- The game has no Y+B after its Offset Rising Slash, so these are its own follow-up frames there.
local OFFSET_SLASH = { cParrySlash = true, cParrySlashForward = true }
local OFFSET_OUT = { pre = 61, from = 78, to = 140 }
-- After an offset move a Rise link turns the hunter first: { link, first, last, slash frame, blend, later slash }.
local WAY_BLEND = 14
local AFTER_OFFSET = { F = { blend = 20 }, V = { 313, 8, 22, 15, 10 }, R = { 302, 0, 14, 24, 6 } }
local AFTER_CROSS = { F = { blend = 20 }, V = { 325, 0, 14, 18, 10 }, R = { 323, 8, 26, 27, 10 } }
local WAYS = {
    -- Rise links 394 (Y+B after Strong Charged Slash 237) and 393 (B after Strong Wide Slash 216).
    [20] = { [476] = AFTER_OFFSET, [477] = AFTER_OFFSET, [483] = AFTER_CROSS, [237] = { R = { 338, 0, 33, 38, 0, 220 } },
             [216] = { V = { 343, 0, 29, 30, 0, 218 } } },
    [BOOST_BANK] = {
        [50] = { F = { 308, 0, 14, 21, 12 }, V = AFTER_OFFSET.V, R = { 324, 20, 34, 27, 10 } },
        [56] = { F = { 313, 12, 26, 9, 12 }, V = { 325, 0, 14, 18, 10 }, R = { 304, 4, 18, 12, 10 } },
        [53] = AFTER_CROSS,
    },
    [BRACER_BANK] = {
        [310] = { F = { 308, 0, 14, 21, 12 }, V = AFTER_OFFSET.V, R = { 324, 20, 34, 27, 10 } },
        [311] = { F = { 313, 12, 26, 9, 12 }, V = { 325, 0, 14, 18, 10 }, R = { 304, 4, 18, 12, 10 } },
        [312] = AFTER_CROSS,
    },
}
-- Stage II out of a strong slash, by the game's action: the Rise button, the Wilds animation and Rise's window in frames.
local STAGE2 = {
    slash = {
        cStrongVerticalSlash = { button = "R", anim = 237, from = 70, to = 158 },
        cStrongSideSlash = { button = "V", anim = 216, from = 152, to = 174 },
    },
    walk = { cAttackToWalk = true, cAttackToWalkLater = true },
}
local CONT = { [DRAW] = { at = 97, next = 213 } }
-- last frame before the sword meets the ground in each Rising Slash
local OFFHOLD = { [215] = 29, [220] = 31, [221] = 49 }
-- Shorter holds turned ordinary presses into the offset charge.
local HOLD = 20
local BUFFER = 25   -- frames an early press is remembered
local CHORD = 2   -- frames to wait for the second button of Y+B

local st = {
    now = 0, unit = 1, active = false, cur = nil, link = nil, want = nil, wantAt = -999, pendAt = nil, pendY = false, pendB = false,
    starting = nil, startAt = 0, status = "idle", lastErr = "", swapLock = false, rHold = nil, chargeLink = nil, variant = nil,
    lastName = "", own = false, pass = false, startFrame = 0, upg = nil, upgrade = false, pressN = nil, notice = nil, noticeUntil = 0,
}

-- RB + Y + B rarely lands in one frame, so the Boost Driver may still start until a lone Y or B is clear.
do
    local real = {}
    for _, id in ipairs({ FIRST.F, FIRST.V, DRAW }) do real[id], GS_SURGE_DRIVER_WINDOW[id] = GS_SURGE_DRIVER_WINDOW[id], nil end
    setmetatable(GS_SURGE_DRIVER_WINDOW, { __index = function(_, id)
        local open
        if id == DRAW then
            open = st.drawOver
        else
            open = st.upg
        end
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
    local f = io.open("gs_surge_log.txt", "a")
    if f then
        f:write(table.concat(logLines))
        f:close()
    end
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
    logf("enum %s.%s not found, using %s", tn, name, tostring(fallback))
    return fallback
end
local KEY_Y = enum("app.PlayerKey.PAD", "ATTACK_00", 0)
local KEY_B = enum("app.PlayerKey.PAD", "ATTACK_01", 1)
local KEY_DRAW = enum("app.PlayerKey.PAD", "WEAPON_ON", 4)
local MODE, CURVE = enum("via.motion.InterpolationMode", "CrossFade", 1), enum("via.motion.InterpolationCurve", "Smooth", 1)
local CHANGE = "changeMotion(System.UInt32, System.UInt32, System.Single, System.Single, via.motion.InterpolationMode, via.motion.InterpolationCurve)"
local motion_t = sdk.typeof("via.motion.Motion")
local function motion_of(hunter)
    local object = hunter:get_GameObject()
    local motion = object and object:call("getComponent(System.Type)", motion_t)
    return motion, motion and motion:call("getLayer", 0)
end
-- A held stick walks out of the Strong Charged Slash into cAttackToWalk at about frame 84, inside Rise's window.
function STAGE2.track(hunter, short)
    local s = STAGE2.slash[short]
    if not s and not (st.walkOut and STAGE2.walk[short]) then st.walkOut = nil return end
    local _, ly = motion_of(hunter)
    if not ly or ly:call("get_MotionBankID") ~= 20 then st.walkOut = nil return end
    local id, f = ly:call("get_MotionID"), ly:call("get_Frame")
    local w = st.walkOut
    if s then
        if id ~= s.anim then st.walkOut = nil return end
        if not w or w.slash ~= s or w.clip then w = { slash = s } st.walkOut = w end
        w.frame = f
    elseif not w.clip then
        w.clip, w.start = id, f
    end
end
-- the strong slash a walk-out came from, while the slash's own frame is still inside its stage II window
function STAGE2.carried(l0)
    local w = st.walkOut
    if not w or not w.clip or l0:call("get_MotionID") ~= w.clip then return nil end
    local f = w.frame + l0:call("get_Frame") - w.start
    return f >= w.slash.from and f <= w.slash.to and w.slash or nil
end
local pad_t = sdk.find_type_definition("via.hid.GamePad")
local BTN_LT, BTN_RB = enum("via.hid.GamePadButton", "LTrigBottom", 512), enum("via.hid.GamePadButton", "RTrigTop", 1024)

-- LT is read from the pad itself: other mods (NoFocusMode) rewrite the game's own focus key.
local function lt_held()
    local dev = sdk.call_native_func(sdk.get_native_singleton("via.hid.GamePad"), pad_t, "get_MergedDevice")
    local b = dev and dev:get_Button()
    return type(b) == "number" and (math.floor(b) & (BTN_LT | BTN_RB)) == BTN_LT   -- with RB it is the Boost Driver
end

local function save() json.dump_file(CONFIG, cfg) end
local res, holder

local attachedTo
local function ensure_bank(m, other)   -- other = record of another player's hunter, nothing for the own one
    if m:call("findMotionBank", BANK) then return true end
    if other then
        if other.attached then return false end
        other.attached = true
    else
        if attachedTo == m:get_address() then return false end   -- attached, still loading
        attachedTo = m:get_address()
    end
    if not holder then
        res = sdk.create_resource("via.motion.MotionBankResource", PATH)
        if not res then
            st.lastErr = "animation files not found"
            error("bank resource missing: " .. PATH)
        end
        res = res:add_ref()
        holder = res:create_holder("via.motion.MotionBankResourceHolder"):add_ref()
    end
    local n = m:call("getDynamicMotionBankCount")
    local d = sdk.create_instance("via.motion.DynamicMotionBank"):add_ref()
    d:call("set_MotionBank", holder)
    m:call("setDynamicMotionBankCount", n + 1)
    m:call("setDynamicMotionBank", n, d)
    m:call("setupMotionBank")
    local ok = m:call("findMotionBank", BANK) ~= nil
    logf("bank attached at slot %d, found=%s", n, tostring(ok))
    return ok
end

-- Online the game only sends the action, so the clip rides in its message for changes inside an action.
local online = {}
do
    -- online.lua of Ascendance, Great Sword Boost
    local MARK, VERSION, FIRST_CLIP, BOOST_MARK, BRACER_MARK = 0x5E, 1, 200, 0xA5, 0xB5
    local SEND = "sendPacket_ActionInternalSync(System.Boolean, System.UInt32)"
    -- Other actions (idle, guard, tackle) read this number themselves and would misbehave in a game without the mod.
    local CARRIERS = {}
    local carrier_names = { "cSideSlash", "cStrongCharge", "cIdleToParryCharge", "cParryCharge", "cSpiritCharge",
        "cSpiritVerticalSlash", "cSpiritVerticalSlash2" }
    for _, name in ipairs(carrier_names) do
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
        local ok, err = pcall(send_waiting)
        waiting = nil
        if not ok then
            online.err = tostring(err)
            logf("ERROR online, sending switched off: %s", online.err)
        end
    end)
    function online.is_boost(value) return value >> 24 == BOOST_MARK or value >> 24 == BRACER_MARK end
    function online.is_ours(value) return value >> 16 == MARK << 8 | VERSION end
    function online.unpack(value) return (value >> 8 & 0xFF) + FIRST_CLIP, (value >> 1 & 0x7F) * 2, (value & 1) * 8 end
end

local function change(layer, id, frame, interp, bank)
    layer:call(CHANGE, bank or BANK, id, frame + 0.0, interp + 0.0, MODE, CURVE)
end
local function play(layer, id, frame, interp, bank)   -- own hunter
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
        local charges, fields = {}, sdk.find_type_definition(list):get_fields()
        local function number_of(f)
            local v = f:get_data(nil)
            return type(v) == "number" and v or v and v:get_field("_Index")
        end
        local seen = {}
        for _, f in ipairs(fields) do if f:is_static() then seen[f:get_name()] = number_of(f) end end
        -- not filled in by the game yet
        if not seen.SIDE_SLASH or seen.SIDE_SLASH == seen.VERTICAL_SLASH then return end
        for _, f in ipairs(fields) do
            local v = f:is_static() and number_of(f)
            if v then
                local n = f:get_name()
                local key = n:gsub("_", ""):upper()
                if key == "SIDESLASH" and not carrier_index then
                    carrier_index = v
                    REDIRECT[v] = "V"
                end
                if key == "PARRYCHARGE" and not parry_index then parry_index = v end
                if key == "PARRYSLASHHITL" then parry_hit_index = v end
                if key == "IDLETOPARRYCHARGE" and not parry_index2 then parry_index2 = v end
                -- the game spells it STORNG
                if (key == "STORNGCHARGE" or key == "STRONGCHARGE") and not charge_index then charge_index = v end
                if key == "SPIRITVERTICALSLASH" then spirit1_index = v end
                if key == "SPIRITCHARGE" then spirit_charge_index = v end
                if key == "UPSLASH" and not up_index then
                    up_index = v
                    REDIRECT[v] = "R"
                end
                if (key == "IDLETOCHARGE" or key == "CHARGE" or key == "VERTICALSLASH") and REDIRECT[v] == nil and not charges[key] then
                    charges[key] = true
                    REDIRECT[v] = "F"
                end
            end
        end
    end)
    logf("carrier index: %s, strong charge index: %s, offset charge index: %s/%s %s", tostring(carrier_index),
        tostring(charge_index), tostring(parry_index), tostring(parry_index2), ok and "" or tostring(err))
end
read_move_numbers("app.Wp00Action.ID")
local function request_action(hunter, index, what)
    if not index then return false end
    for i, sig in ipairs(REQUESTS) do
        st.own = true
        local ok, result = pcall(function()
            local id = ValueType.new(action_id_t)
            id:set_field("_Category", 2)
            id:set_field("_Index", index)
            return hunter:call(sig, LAYER_BASE, id, false)
        end)
        st.own = false
        logf("%s request %d: ok=%s result=%s", what, i, tostring(ok), tostring(result))
        if ok and result == true then return true end
    end
    return false
end

-- Surge Rising Slash out of the game's Offset Rising Slash. Returns true while it keeps the buttons from the game.
local function offset_to_rising(hunter, bothOn, pressed)
    local _, layer = motion_of(hunter)
    if not layer then return false end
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

-- The game only goes on from an offset landed in its own offset slash, and the state must be free before it.
local RISE_OFFSET = { id = 221, from = 78, to = 110, success = enum("app.HunterDef.PARRY_STATE", "SUCCESS", 3) }
local function landed_offset(hunter, frame)
    if frame > RISE_OFFSET.to or not parry_hit_index then return false end
    local weapon = hunter:call("get_WeaponHandling")
    local landed = weapon:call("get_ParryState") == RISE_OFFSET.success
    if frame < RISE_OFFSET.from then
        st.parryFree = not landed
        return false
    end
    if not landed or not st.parryFree then return false end
    st.parryFree = nil
    weapon:call("set_IsParryInfoContinue", true)   -- the follow-up needs the monster that was hit
    return request_action(hunter, parry_hit_index, "landed offset of Rising Slash III")
end

local function enter_move(layer, id, enter, interp)
    local sp = SPLIT[id]
    if sp and enter < sp.before then
        play(layer, sp.pre, enter, interp)
        st.link = { id = sp.pre, len = sp.at + 2, next = id, enter = sp.at, seam = true }
    else
        play(layer, id, enter, interp)
    end
end

-- Returns false when the slash has no way in of its own and simply blends.
local function way_in(layer, button)
    local w = st.way and st.way[button]
    if not w or not w[1] then return false end
    local link, from, to, slash_at, blend, slash = table.unpack(w)
    play(layer, link, from, WAY_BLEND)
    st.link = { id = link, len = to + 2, next = slash or FIRST[button], enter = slash_at, out = blend, way = true }
    st.blend = slash_at + blend
    logf("way in: %d f%d-%d, then %d f%d", link, from, to, st.link.next, slash_at)
    return true
end

-- A buffered press older than this is always the Surge move.
local FRESH_PRESS = 3
local function take_move(id)
    st.way = nil
    st.rHold = (st.want == "R" and st.now - st.wantAt <= FRESH_PRESS) and st.wantAt + hold_steps() or nil
    st.cur, st.want = id, nil
    st.status = "playing " .. st.cur
end

local function reset(why)
    if st.active or st.starting then logf("end: %s", why) end
    st.active, st.cur, st.link, st.starting, st.want, st.rHold, st.upg, st.way = false, nil, nil, nil, nil, nil, nil, nil
    st.moveTurn = nil   -- a string that starts straight in a turning move must not take over an old turn
    st.status = "idle (" .. why .. ")"
    st.startId = nil
    st.wantSeen = nil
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
-- the Rise draw slash goes over the game's draw, which is noted in case it has to come back
local function lay_draw(layer)
    local bank, id = layer:call("get_MotionBankID"), layer:call("get_MotionID")
    play(layer, DRAW, DRAW_FROM, DRAW_BLEND)
    st.drawOver = { frame = DRAW_FROM, seen = st.now, layer = layer, bank = bank, id = id }
end
local function swap_moveset()
    local d = st.drawOver
    if d and not st.starting and not st.active then
        -- swapped while drawing: without its attack the draw slash would be an empty swing
        pcall(function()
            if d.layer:call("get_MotionBankID") == BANK and d.layer:call("get_MotionID") == DRAW then
                change(d.layer, d.id, d.layer:call("get_Frame"), 4, d.bank)
            end
        end)
        st.drawOver = nil
    end
    cfg.scroll = (cfg.scroll == 1) and 2 or 1
    apply_scroll()
    save()
    st.notice = set_name(cfg.scroll)
    st.noticeUntil = os.clock() + 1.8
    st.swapLock, st.want, st.pendAt = true, nil, nil
    logf("moveset swapped: %s", st.notice)
end

-- ===== Rage Slash (Rise): only the True Charged Slash animations change, the game's actions and damage stay. =====
local RAGE = {
    entry = { 335, 122 }, entryWide = { 336, 97 }, entryTackle = { 342, 54 }, loop = { 340, 60 }, slash = 329, back = { 337, 41, 22 },
    turnFrames = 34, maxDegPerFrame = 5.73, riseEntryFrame = 71,
    charge = { 341, 69 }, blend = 10,
}
-- Rise's charge timer stays at 0 until these entry frames (AddTameTime 50, 50 and 30, seen counting from 49 and 29).
RAGE.timerFrom = { [335] = 49, [336] = 49, [342] = 29 }
local TURN = "turnDirection_MotionSequence(via.vec3, System.Single)"
-- The tackle-to-charge link is left early where the sword rolls in the hand: next clip, length, frames before end, blend.
RAGE.after = { [342] = { 341, 69, 8, 12 } }
-- The game's just-charge clip runs on an unused layer at near-zero weight so its flash and sound events still fire.
RAGE.just = { layer = 11, weight = 0.01, frames = 40, phase = 3 }
function RAGE.game_just(hunter)
    local action = hunter:get_BaseActionController():get_CurrentAction()
    return action and action:get_field("_Phase") == RAGE.just.phase and action
end
function RAGE.start_just(motion, action)
    local clip, layer = action:get_field("_JustChargeMotion"), motion:call("getLayer", RAGE.just.layer)
    layer:call("set_BlendRate", RAGE.just.weight)
    layer:call("set_Enabled", true)
    change(layer, clip & 0xFFF, 0, 0, clip >> 12)
end
function RAGE.stop_just(motion) motion:call("getLayer", RAGE.just.layer):call("set_Enabled", false) end
local rg = { phase = nil, id = nil, len = 0, frame = 0, turnUntil = 0, turned = false, dir = nil, err = false }
-- Rise's Rage boost (PlayerUserDataGreatSword _GekkoDamageRate and _GekkoDamageCharge). meat is Rise's _MeatCoef.
RAGE.boost = { rate = { 1.1, 1.2, 1.3, 1.4, 1.5 }, need = { 5, 10, 15, 20, 25 }, meat = { 1, 1, 1.2, 1.3 }, overcharge = 2, cut = 0.5, hitFrames = 3 }
function RAGE.boost.health(hunter) return hunter:call("get_HunterHealth"):call("get_HealthMgr"):call("get_Health") end
function RAGE.boost.track(hunter)
    local hp = RAGE.boost.health(hunter)
    -- only health lost right after a hit counts, so poison and other damage over time do not build the boost
    if rg.hp and hp < rg.hp and rg.hitAt and st.now - rg.hitAt <= RAGE.boost.hitFrames then rg.taken = rg.taken + rg.hp - hp end
    rg.hp = hp
    local handling = hunter:call("get_WeaponHandling")
    rg.level = handling:get_field("_IsOverheat") and RAGE.boost.overcharge or handling:get_field("_ChargeLevel")
end
function RAGE.boost.at_release()
    local i = (rg.level or 0) + 1
    local raw = (rg.taken or 0) / (1 - RAGE.boost.cut)
    local rate = (raw >= RAGE.boost.need[i] and RAGE.boost.rate[i] or 1) * RAGE.boost.meat[i]
    rg.taken, rg.level = 0, nil   -- a later release without its own charge must not reuse this one
    rg.boost = rate ~= 1 and rate or nil
    logf("rage: %.1f damage taken during the charge, level %d, release x%.2f", raw, i - 1, rate)
end
-- Rise's charge times in seconds (levels 1 to 3, then the overcharge), 1.5 is Rise's KyoTameTimeRateStyleChange.
local RISE_CHARGE = { times = { 0, 46 / 60, 90 / 60, 128 / 60, 164 / 60 }, wait = 15, game = {},
    kinds = { cStrongCharge = { rate = 1.5, field = "_ChargeParam_Strong" }, cSpiritCharge = { rate = 1, field = "_ChargeParam_Spirit" } } }
function RISE_CHARGE.game_times(field)
    if RISE_CHARGE.game[field] ~= nil then return RISE_CHARGE.game[field] end
    local ok, err = pcall(RISE_CHARGE.read_times, field)
    if not ok then
        logf("ERROR charge times %s not read, the game's own times stay: %s", field, tostring(err))
        RISE_CHARGE.game[field] = false
    end
    return RISE_CHARGE.game[field]
end
function RISE_CHARGE.read_times(field)
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local param = manager:call("get_Catalog"):call("get_Wp00ActionParam")
    local charge = param:get_field(field)
    local list, times, overheat = charge:get_field("_Time"), { 0 }, charge:get_field("_OverheatTime")
    for i = 0, list:get_size() - 1 do
        local t = list:get_element(i)
        -- a float array element comes boxed as System.Single
        if type(t) ~= "number" then t = t:get_field("m_value") end
        if t > times[#times] then times[#times + 1] = t end
    end
    times[#times + 1] = overheat
    local fits = #times == #RISE_CHARGE.times and overheat > times[#times - 1]
    logf("charge times %s: %s%s", field, table.concat(times, " "), fits and "" or ", not three levels and an overheat: Rise's times are not used")
    RISE_CHARGE.game[field] = fits and times or false
end
function RISE_CHARGE.to_game(rise, game)
    local r = RISE_CHARGE.times
    for i = 2, #r do
        if rise < r[i] then return game[i - 1] + (rise - r[i - 1]) * (game[i] - game[i - 1]) / (r[i] - r[i - 1]) end
    end
    return game[#game] + rise - r[#r]
end
function RISE_CHARGE.step(hunter, short)
    local kind = RISE_CHARGE.kinds[short]
    if kind and not st.riseCharge and short == "cSpiritCharge" and cfg.rage and not partner.boosted() then
        st.riseCharge = { kind = short, at = st.now }
    end
    local c = st.riseCharge
    if not c then return end
    if short ~= c.kind then
        if c.last or st.now - c.at > RISE_CHARGE.wait then st.riseCharge = nil end
        return
    end
    local game = RISE_CHARGE.game_times(kind.field)
    if not game then return end
    local handling = hunter:call("get_WeaponHandling")
    local t = handling:get_field("_ChargeTimer")
    local from = rg.phase == "entry" and RAGE.timerFrom[rg.id]
    c.rise = (c.rise or 0) + ((from and rg.frame < from) and 0 or math.max(t - (c.last or 0), 0) * kind.rate)
    c.last = RISE_CHARGE.to_game(c.rise, game)
    handling:set_field("_ChargeTimer", c.last)
end
local function rage_end_turn(hunter)
    if rg.turned then
        rg.turned = false
        pcall(function() hunter:call("disableActionTurnDirection") end)
    end
end
-- A cancelled charge must not leave the game's full-charge clip running.
function RAGE.finish(hunter)
    rage_end_turn(hunter)
    rg.phase = nil
    if rg.justAt then
        rg.justAt = nil
        RAGE.stop_just(hunter:get_GameObject():call("getComponent(System.Type)", motion_t))
    end
end
local function stick_dir(controller)
    local ok, d = pcall(function() return controller:get_field("_InputWorldDir") end)
    if ok and d and d.x * d.x + d.z * d.z > 0.04 then return d end
end
-- Rise's stick turns per move: degrees a frame, total, first frame, turning link frames and clip frames.
local MOVE_TURN = {
    [218] = { rate = 3, most = 45, first = 12, link = { 2, 3 }, clips = { [252] = true, [218] = true }, from = 31, to = 999 },
    [219] = { rate = 2.8, most = 45, first = 2.8, clips = { [219] = true, [248] = true }, from = 34, to = 51 },
    [216] = { rate = 1.5, most = 15, first = 1.5, clips = { [216] = true }, from = 32, to = 42 },   -- Falling Slash II
    [221] = { rate = 0.7, most = 45, first = 0.7, clips = { [221] = true }, from = 50, to = 114 },   -- Rising Slash III
}
-- The link turns once per Rise link frame, which lasts more than one game frame above 60 fps.
function MOVE_TURN.turns(rule, t, id, frame)
    if rule.clips[id] then return frame >= rule.from and frame < rule.to end
    if not (rule.link and st.link and id == st.link.id and frame >= rule.link[1]) then return false end
    t.linkSteps = (t.linkSteps or 0) + 1
    return t.linkSteps <= rule.link[2] - rule.link[1] + 1
end
-- facing (fx, fz) turned by `rad` toward the side where (tx, tz) lies
function MOVE_TURN.rotate_toward(fx, fz, tx, tz, rad)
    local a = fx * tz - fz * tx >= 0 and rad or -rad
    return fx * math.cos(a) - fz * math.sin(a), fx * math.sin(a) + fz * math.cos(a)
end
function MOVE_TURN.step(controller, hunter, id, frame)
    local move = st.link and st.link.next or st.cur
    local rule = id and MOVE_TURN[move]
    local t = st.moveTurn
    if not rule then
        if t then
            st.moveTurn = nil
            pcall(function() hunter:call("disableActionTurnDirection") end)
        end
        return
    end
    if not t or t.move ~= move then
        t = { move = move, left = rule.most, step = rule.first }
        st.moveTurn = t
    end
    if t.left <= 0 or not MOVE_TURN.turns(rule, t, id, frame) then return end
    local d = stick_dir(controller)
    if not d then return end
    local f = hunter:get_GameObject():get_Transform():call("get_AxisZ")
    local len, fl = math.sqrt(d.x * d.x + d.z * d.z), math.sqrt(f.x * f.x + f.z * f.z)
    local tx, tz, fx, fz = d.x / len, d.z / len, f.x / fl, f.z / fl
    local ang = math.deg(math.acos(math.max(-1, math.min(1, fx * tx + fz * tz))))
    local deg = math.min(t.step * st.unit, t.left, ang)
    t.step, t.left = rule.rate, t.left - deg
    local nx, nz = MOVE_TURN.rotate_toward(fx, fz, tx, tz, math.rad(deg))
    hunter:call(TURN, Vector3f.new(nx, 0, nz), 180.0)
end
-- Rise does not turn while charging, it turns during the release wind-up.
local function rage_turn(hunter, obj, d, remaining)
    if rg.err or not d then return end
    local len = math.sqrt(d.x * d.x + d.z * d.z)
    local tx, tz = d.x / len, d.z / len
    local ok, err = pcall(function()
        local okf, f = pcall(function() return obj:get_Transform():call("get_AxisZ") end)
        if okf and f then
            local fx, fz = f.x, f.z
            local fl = math.sqrt(fx * fx + fz * fz)
            if fl > 0.001 then
                fx, fz = fx / fl, fz / fl
                local dot = math.max(-1, math.min(1, fx * tx + fz * tz))
                local ang = math.acos(dot)
                local step = math.rad(RAGE.maxDegPerFrame) * st.unit
                if ang > step then tx, tz = MOVE_TURN.rotate_toward(fx, fz, tx, tz, step) end
            end
        end
        hunter:call(TURN, Vector3f.new(tx, 0, tz), 180.0)
        rg.turned = true
    end)
    if not ok then
        rg.err = true
        logf("rage: turning failed: %s", tostring(err))
    end
end

local function rage_step(controller, hunter, short, prevName, fromHook)
    local charging = short == "cSpiritCharge"
    local slashing = short == "cSpiritVerticalSlash" or short == "cSpiritVerticalSlash2"
    if not charging and not slashing then
        rg.holdTimer = nil
        if rg.phase then
            logf("rage: ended in %s", tostring(short))
            RAGE.finish(hunter)
        end
        return
    end
    rg.hunter, rg.controller = hunter, controller
    local obj = hunter:get_GameObject()
    local m = obj and obj:call("getComponent(System.Type)", motion_t)
    if not m then return end
    if not ensure_bank(m) then return end
    local layer = m:call("getLayer", 0)
    if not layer then return end
    rg.layer = layer
    if rg.justAt and st.now - rg.justAt >= steps(RAGE.just.frames) then
        rg.justAt = nil
        RAGE.stop_just(m)
    end
    local bank, id, frame = layer:call("get_MotionBankID"), layer:call("get_MotionID"), layer:call("get_Frame")
    local ours = bank == BANK and id == rg.id
    if charging then
        if rg.phase ~= "entry" and rg.phase ~= "loop" then
            -- A Rage animation started before Ascendance sees its frame keeps the charge at level 0.
            local hold = ascendance.rage_charge() and ascendance.charge_hold(bank, id)
            if hold then
                local timer = hunter:call("get_WeaponHandling"):get_field("_ChargeTimer")
                local moving = rg.holdTimer ~= nil and timer > rg.holdTimer
                rg.holdTimer = timer
                if frame < hold or not moving then return end
            end
            rg.holdTimer = nil
            local e = (prevName == "cStrongSideSlash" or prevName == "cSpiritSideSlash") and RAGE.entryWide
                or prevName == "cTackle" and RAGE.entryTackle or RAGE.entry
            rg.phase, rg.id, rg.len, rg.frame, rg.justPlayed = "entry", e[1], e[2], 0, nil
            rg.t0, rg.yOff, rg.taken, rg.hp, rg.level, rg.boost, rg.hitAt = st.now, nil, 0, nil, nil, nil, nil
            local from = hold and math.floor(frame) or 0
            play(layer, rg.id, from, 8)
            logf("rage: charge entry %d at f%d over %d:%d (from %s)", rg.id, from, bank, id, tostring(prevName))
        elseif not ours then
            local just = not rg.justPlayed and RAGE.game_just(hunter)
            if just then
                rg.justPlayed, rg.justAt = st.now, st.now
                RAGE.start_just(m, just)
            end
            play(layer, rg.id, fromHook and rg.hookFrame or rg.frame + 1, 0)   -- the game changed its own charge animation (level up): put ours back
        elseif rg.phase == "entry" and RAGE.after[rg.id] then
            local nx = RAGE.after[rg.id]
            if frame >= rg.len - nx[3] then
                rg.id, rg.len = nx[1], nx[2]
                play(layer, rg.id, 0, nx[4])
                frame = 0
            end
        -- Rise leaves loop 155 for 158 at GreatSwordTameLvJustMotion, 20 frames before level 3. Blending in the frame the game's own clip is replaced would cut the blend.
        elseif rg.id == RAGE.charge[1] and rg.justPlayed and st.now > rg.justPlayed then
            rg.phase, rg.id, rg.len = "loop", RAGE.loop[1], RAGE.loop[2]
            play(layer, rg.id, 0, RAGE.blend)
            frame = 0
        elseif rg.phase == "entry" and frame >= rg.len - 2 then
            local again = rg.id == RAGE.charge[1]
            rg.id, rg.len = RAGE.charge[1], RAGE.charge[2]
            play(layer, rg.id, 0, again and 0 or RAGE.blend)
            frame = 0
        elseif rg.phase == "loop" and frame >= rg.len - 2 then
            play(layer, rg.id, 0, 0)
            frame = 0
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
        -- after the release request, so a failed read can only switch the boost off, never hold the charge
        if not fromHook and not RAGE.boost.off then
            local ok, err = pcall(RAGE.boost.track, hunter)
            if not ok then
                logf("ERROR rage boost off, health not read: %s", tostring(err))
                RAGE.boost.off = true
            end
        end
        return   -- no turning during the charge (as in Rise)
    end
    if rg.phase ~= "slash" and rg.phase ~= "back" then
        local d = stick_dir(controller)
        local backward = false
        if d then
            pcall(function()
                local f = obj:get_Transform():call("get_AxisZ")
                local dot = (f.x * d.x + f.z * d.z) / math.sqrt(d.x * d.x + d.z * d.z)
                backward = dot < -0.5
                logf("rage: aim dot %.2f", dot)
            end)
        end
        rg.dir = d
        RAGE.boost.at_release()
        -- Released early, the body still faces up to 100 degrees away from the slash. A short blend makes it spin round.
        local early = rg.phase == "entry" and rg.id ~= 341 and rg.len - rg.frame > 24
        if backward then
            rg.phase, rg.id, rg.len, rg.frame = "back", RAGE.back[1], RAGE.back[2], 0
            play(layer, rg.id, 0, early and 14 or 6)
            rg.turnUntil = st.now + steps(RAGE.back[2])
        else
            rg.phase, rg.id, rg.len, rg.frame = "slash", RAGE.slash, 312, 0
            play(layer, rg.id, 0, early and 14 or 8)
            rg.turnUntil = st.now + steps(RAGE.turnFrames)
        end
        logf("rage: release (%s%s) over %d:%d in %s", rg.phase, early and ", early" or "", bank, id, short)
        return
    end
    if not ours then
        -- the game restarted its own animation (second stage): put ours back
        play(layer, rg.id, fromHook and rg.hookFrame or rg.frame + 2, 0)
    elseif rg.phase == "back" and frame >= rg.len - 2 then
        rg.phase, rg.id, rg.len = "slash", RAGE.slash, 312
        play(layer, rg.id, RAGE.back[3], 0)
        frame = RAGE.back[3]
    end
    if ours then rg.frame = frame end
    if fromHook then return end
    -- Rise turns at a constant 5.73 degrees a frame from the first frame of the release until it faces the stick.
    if rg.dir and st.now <= rg.turnUntil then
        rage_turn(hunter, obj, rg.dir, rg.turnUntil - st.now + 1)
    elseif st.now > rg.turnUntil then
        rage_end_turn(hunter)
    end
end

-- The game converts the current move's guide id in one place, so the mod's ids go in there.
local GUIDE_BASE, GUIDE_SIDE = 95000000, 225253952
-- vanilla guide id -> its variant, per option set (1 = Surge on, 2 = Rage on, 3 = both, +4 = offset hold on), generated with the data files
local GUIDE_VAR = {
    [1] = { [-2072799872] = 95001000, [-1804493312] = 95001002, [-1769468672] = 95001003, [-1673173760] = 95001005, [-1048909184] = 95001009, [-1022273984] = 95001010, [-646299520] = 95001014, [-421454208] = 95001015, [-101683424] = 95001017, [1095] = 95001019, [3721] = 95001021, [6220] = 95001025, [8457] = 95001027, [9253] = 95001028, [9436] = 95001029, [15826] = 95001031, [17223] = 95001033, [17893] = 95001034, [22190] = 95001036, [22640] = 95001037, [23303] = 95001039, [24136] = 95001040, [25464] = 95001042, [29119] = 95001046, [146633456] = 95001049, [190453744] = 95001050, [225253952] = 95001052, [276684864] = 95001053, [506494304] = 95001055, [965163840] = 95001058, [1055490688] = 95001060, [1078484480] = 95001061, [1081794688] = 95001062, [1329235968] = 95001064, [1405301888] = 95001065, [1449509120] = 95001066, [1652940800] = 95001068, [1696071296] = 95001069, [2095506176] = 95001072 },
    [2] = { [-1769468672] = 95002003, [-1688233344] = 95002004, [-1634469120] = 95002006, [-1298833664] = 95002007, [-1156222080] = 95002008, [18420] = 95002035, [31921] = 95002047, [218188736] = 95002051, [559772672] = 95002056, [1248748160] = 95002063, [1405301888] = 95002065, [1449509120] = 95002066, [2095506176] = 95000329 },
    [3] = { [-2072799872] = 95003000, [-1804493312] = 95003002, [-1769468672] = 95003003, [-1688233344] = 95003004, [-1673173760] = 95003005, [-1634469120] = 95003006, [-1298833664] = 95003007, [-1156222080] = 95003008, [-1048909184] = 95003009, [-1022273984] = 95003010, [-646299520] = 95003014, [-421454208] = 95003015, [-101683424] = 95003017, [1095] = 95003019, [3721] = 95003021, [6220] = 95003025, [8457] = 95003027, [9253] = 95003028, [9436] = 95003029, [15826] = 95003031, [17223] = 95003033, [17893] = 95003034, [18420] = 95003035, [22190] = 95003036, [22640] = 95003037, [23303] = 95003039, [24136] = 95003040, [25464] = 95003042, [29119] = 95003046, [31921] = 95003047, [146633456] = 95003049, [190453744] = 95003050, [218188736] = 95003051, [225253952] = 95003052, [276684864] = 95003053, [506494304] = 95003055, [559772672] = 95003056, [965163840] = 95003058, [1055490688] = 95003060, [1078484480] = 95003061, [1081794688] = 95003062, [1248748160] = 95003063, [1329235968] = 95003064, [1405301888] = 95003065, [1449509120] = 95003066, [1652940800] = 95003068, [1696071296] = 95003069, [2095506176] = 95000330 },
    [5] = { [-2072799872] = 95005000, [-1804493312] = 95005001, [-1769468672] = 95005002, [-1673173760] = 95005003, [-1048909184] = 95005004, [-1022273984] = 95005005, [-646299520] = 95005006, [-421454208] = 95005007, [-101683424] = 95005008, [1095] = 95005009, [3721] = 95005010, [9253] = 95005011, [15826] = 95005012, [17223] = 95005013, [17893] = 95005014, [22190] = 95005015, [22640] = 95005016, [23303] = 95005017, [24136] = 95005018, [25464] = 95005019, [29119] = 95005020, [146633456] = 95005021, [190453744] = 95005022, [225253952] = 95005023, [276684864] = 95005024, [506494304] = 95005025, [965163840] = 95005026, [1055490688] = 95005027, [1078484480] = 95005028, [1081794688] = 95005029, [1329235968] = 95005030, [1405301888] = 95005031, [1449509120] = 95005032, [1652940800] = 95005033, [1696071296] = 95005034, [2095506176] = 95005035 },
    [7] = { [-2072799872] = 95007000, [-1804493312] = 95007001, [-1769468672] = 95007002, [-1688233344] = 95007003, [-1673173760] = 95007004, [-1634469120] = 95007005, [-1298833664] = 95007006, [-1156222080] = 95007007, [-1048909184] = 95007008, [-1022273984] = 95007009, [-646299520] = 95007010, [-421454208] = 95007011, [-101683424] = 95007012, [1095] = 95007013, [3721] = 95007014, [9253] = 95007015, [15826] = 95007016, [17223] = 95007017, [17893] = 95007018, [18420] = 95007019, [22190] = 95007020, [22640] = 95007021, [23303] = 95007022, [24136] = 95007023, [25464] = 95007024, [29119] = 95007025, [31921] = 95007026, [146633456] = 95007027, [190453744] = 95007028, [218188736] = 95007029, [225253952] = 95007030, [276684864] = 95007031, [506494304] = 95007032, [559772672] = 95007033, [965163840] = 95007034, [1055490688] = 95007035, [1078484480] = 95007036, [1081794688] = 95007037, [1248748160] = 95007038, [1329235968] = 95007039, [1405301888] = 95007040, [1449509120] = 95007041, [1652940800] = 95007042, [1696071296] = 95007043, [2095506176] = 95000330 },
}
-- Rise's move names per language (via.Language), keyed by the first half of each name's text id, generated with the data files
local GUIDE_TEXT = {
    [5809403848746413132] = { [0] = "降流斬りⅠ", [1] = "Falling Slash I", [2] = "Attaque plongeante I", [3] = "Fendente in caduta I", [4] = "Fallhieb I", [5] = "Tajo en caída I", [6] = "Падающий удар 1", [7] = "Spadające cięcie I", [10] = "Corte Descendente I", [11] = "강류베기Ⅰ", [12] = "降流斬Ⅰ", [13] = "降流斩Ⅰ", [21] = "ضربة السقوط 1", [32] = "Tajo en caída I" },
    [6393487595660771239] = { [0] = "降流斬りⅡ", [1] = "Falling Slash II", [2] = "Attaque plongeante II", [3] = "Fendente in caduta II", [4] = "Fallhieb II", [5] = "Tajo en caída II", [6] = "Падающий удар 2", [7] = "Spadające cięcie II", [10] = "Corte Descendente II", [11] = "강류베기Ⅱ", [12] = "降流斬Ⅱ", [13] = "降流斩Ⅱ", [21] = "ضربة السقوط 2", [32] = "Tajo en caída II" },
    [6663856334307056289] = { [0] = "降流斬りⅢ", [1] = "Falling Slash III", [2] = "Attaque plongeante III", [3] = "Fendente in caduta III", [4] = "Fallhieb III", [5] = "Tajo en caída III", [6] = "Падающий удар 3", [7] = "Spadające cięcie III", [10] = "Corte Descendente III", [11] = "강류베기Ⅲ", [12] = "降流斬Ⅲ", [13] = "降流斩Ⅲ", [21] = "ضربة السقوط 3", [32] = "Tajo en caída III" },
    [6017714150026367438] = { [0] = "渦流斬りⅠ", [1] = "Vortex Slash I", [2] = "Attaque vortex I", [3] = "Fendente vorticante I", [4] = "Strudelhieb I", [5] = "Tajo torbellino I", [6] = "Удар-вихрь 1", [7] = "Spiralne cięcie I", [10] = "Corte Vórtice I", [11] = "와류베기Ⅰ", [12] = "渦流斬Ⅰ", [13] = "涡流斩Ⅰ", [21] = "ضربة الدوامة 1", [32] = "Tajo torbellino I" },
    [6073363242866183670] = { [0] = "渦流斬りⅡ", [1] = "Vortex Slash II", [2] = "Attaque vortex II", [3] = "Fendente vorticante II", [4] = "Strudelhieb II", [5] = "Tajo torbellino II", [6] = "Удар-вихрь 2", [7] = "Spiralne cięcie II", [10] = "Corte Vórtice II", [11] = "와류베기Ⅱ", [12] = "渦流斬Ⅱ", [13] = "涡流斩Ⅱ", [21] = "ضربة الدوامة 2", [32] = "Tajo torbellino II" },
    [6479327803139101790] = { [0] = "渦流斬りⅢ", [1] = "Vortex Slash III", [2] = "Attaque vortex III", [3] = "Fendente vorticante III", [4] = "Strudelhieb III", [5] = "Tajo torbellino III", [6] = "Удар-вихрь 3", [7] = "Spiralne cięcie III", [10] = "Corte Vórtice III", [11] = "와류베기Ⅲ", [12] = "渦流斬Ⅲ", [13] = "涡流斩Ⅲ", [21] = "ضربة الدوامة 3", [32] = "Tajo torbellino III" },
    [6325590909045629418] = { [0] = "昇流斬りⅠ", [1] = "Rising Slash I", [2] = "Attaque montante I", [3] = "Montante I", [4] = "Aufwärtshieb I", [5] = "Tajo ascendente I", [6] = "Восходящий удар 1", [7] = "Cięcie w górę I", [10] = "Corte Ascendente I", [11] = "승류베기Ⅰ", [12] = "昇流斬Ⅰ", [13] = "升流斩Ⅰ", [21] = "ضربة قاطعة من الأرض 1", [32] = "Tajo ascendente I" },
    [5890243130388912372] = { [0] = "昇流斬りⅡ", [1] = "Rising Slash II", [2] = "Attaque montante II", [3] = "Montante II", [4] = "Aufwärtshieb II", [5] = "Tajo ascendente II", [6] = "Восходящий удар 2", [7] = "Cięcie w górę II", [10] = "Corte Ascendente II", [11] = "승류베기Ⅱ", [12] = "昇流斬Ⅱ", [13] = "升流斩Ⅱ", [21] = "ضربة قاطعة من الأرض 2", [32] = "Tajo ascendente II" },
    [6043018206598620199] = { [0] = "昇流斬りⅢ", [1] = "Rising Slash III", [2] = "Attaque montante III", [3] = "Montante III", [4] = "Aufwärtshieb III", [5] = "Tajo ascendente III", [6] = "Восходящий удар 3", [7] = "Cięcie w górę III", [10] = "Corte Ascendente III", [11] = "승류베기Ⅲ", [12] = "昇流斬Ⅲ", [13] = "升流斩Ⅲ", [21] = "ضربة قاطعة من الأرض 3", [32] = "Tajo ascendente III" },
    [6330940291145463629] = { [0] = "激昂斬", [1] = "Rage Slash", [2] = "Attaque enragée", [3] = "Fendente furioso", [4] = "Wuthieb", [5] = "Tajo furioso", [6] = "Гневный удар", [7] = "Wściekłe cięcie", [10] = "Corte de Ira", [11] = "격앙참", [12] = "激昂斬", [13] = "激昂斩", [21] = "ضربة قاطعة غاضبة", [32] = "Tajo furioso" },
}
local GUIDE_ROWS, GUIDE_NAMES = "app.user_data.ActionGuideData_Wp00", "app.user_data.ActionGuideData_Wp00Name"
local guideOwn, guideIds = {}, {}
local function guide_own_id(id) return id >= GUIDE_BASE and id < GUIDE_BASE + 8000 end
-- A guide file fills its rows a frame after the first request, and only while something holds it.
local function guide_file(kind, path)
    if guideOwn[kind] then return guideOwn[kind] end
    local file = sdk.create_userdata(kind, path)
    if not guideOwn[path] then guideOwn[path] = file:add_ref() end
    if file:get_field("_Values") then guideOwn[kind] = file end
    return guideOwn[kind]
end
local function guide_add_names(liveNames, ownNames)
    local live, own = liveNames:get_field("_Values"), ownNames:get_field("_Values")
    local count, known, added = live:get_size(), {}, {}
    for i = 0, count - 1 do known[live:get_element(i):get_field("_Action")] = true end
    for i = 0, own:get_size() - 1 do
        local id = own:get_element(i):get_field("_Action")
        guideIds[id] = guide_own_id(id) or nil
        if guideIds[id] and not known[id] then
            local name = own:get_element(i):call("MemberwiseClone"):add_ref()
            name:set_field("_Index", count + #added)
            added[#added + 1] = name
        end
    end
    if #added == 0 then return end
    local grown = sdk.create_managed_array(sdk.find_type_definition("ace.user_data.ExcelUserData.cData"), count + #added):add_ref()
    for i = 0, count - 1 do grown[i] = live:get_element(i) end
    for i, name in ipairs(added) do grown[count + i - 1] = name end
    liveNames:set_field("_Values", grown)
end
-- Surge's rows and names come from its own files and go into the tables the game holds, whichever mod supplied those.
local function surge_rows_loaded()
    local setting = sdk.get_managed_singleton("app.VariousDataManager"):call("get_Setting"):call("get_ActionGuideSetting")
    local live = setting:get_field("_ActionGuideData_Wp00"):get_field("ActionGuideIDToTransitionActionList")
    if live:call("get_Count") == 0 then return false end
    local ownNames = guide_file(GUIDE_NAMES, "gs_surge/guide/actionguidedata_wp00name.user")
    local ownRows = guide_file(GUIDE_ROWS, "gs_surge/guide/actionguidedata_wp00.user")
    if not ownNames or not ownRows then return false end
    local liveNames = setting:get_field("_ActionGuideName_Wp00")
    local renamed = liveNames:get_address() ~= guideOwn.namesIn
    if renamed then
        guide_add_names(liveNames, ownNames)
        -- The game's own init gives each row its next move's position in the name table it is handed.
        ownRows:call("init(" .. GUIDE_NAMES .. ")", liveNames)
        guideOwn.namesIn = liveNames:get_address()
    end
    if renamed or not live:call("ContainsKey", GUIDE_BASE + 213) then
        local own = ownRows:get_field("ActionGuideIDToTransitionActionList")
        for id in pairs(guideIds) do
            if own:call("ContainsKey", id) then live:call("set_Item", id, own:call("get_Item", id)) end
        end
    end
    return true
end
local function guide_convert(id)
    if not cfg.enabled or partner.busy() or not surge_rows_loaded() then return nil end
    if st.active and st.cur and id == GUIDE_SIDE then
        -- During a link out of a Wilds move the guide already names the move the link leads into.
        local m = st.link and st.link.way and st.link.next or st.cur
        if m == DRAW or m == DODGE_IN then m = 213 end
        if INFO[m] then return GUIDE_BASE + m end
    end
    local set = GUIDE_VAR[(cfg.surge and 1 or 0) + (cfg.rage and not partner.boosted() and 2 or 0) + (cfg.surge and cfg.offset_hold and 4 or 0)]
    local variant = set and set[id]
    return guideIds[variant] and variant
end
-- Great Sword Boost asks for the Surge id first and then marks it as boosted. Otherwise the guide shows the normal moves while boosted.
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
            if not ok then
                bad = true
                logf("ERROR guide: %s", tostring(err))
            end
            return ret
        end)
    else
        logf("guide: getConvertPLActionGuideID not found")
    end
end
-- Wilds has no text for Rise's move names, so they are written into the guide's text fields after the game sets them.
do
    local t = sdk.find_type_definition("app.GUIBaseApp")
    local m = t and t:get_method("setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)")
    if m then
        local gui, guiType = sdk.get_native_singleton("via.gui.GUISystem"), sdk.find_type_definition("via.gui.GUISystem")
        local field, names
        sdk.hook(m, function(args)
            names = GUIDE_TEXT[sdk.to_valuetype(args[4], "System.Guid"):read_qword(0)]
            field = names and sdk.to_managed_object(args[3])
        end, function(ret)
            if names then
                field:call("set_Message(System.String)", names[sdk.call_native_func(gui, guiType, "get_MessageLanguage")] or names[1])
                names = nil
            end
            return ret
        end)
    else
        logf("guide: setMessageApp not found")
    end
end
local LEN = {
    [213] = 196, [214] = 198, [215] = 177, [216] = 139, [217] = 211, [218] = 170, [219] = 213, [220] = 194, [221] = 231,
    [248] = 213, [252] = 170,
    [300] = 44, [301] = 50, [302] = 46, [303] = 57, [304] = 37, [305] = 42, [308] = 33, [309] = 42, [311] = 54, [312] = 78,
    [313] = 39, [317] = 61, [319] = 30,
    [321] = 30, [322] = 30, [323] = 62, [324] = 97, [325] = 68, [326] = 99, [327] = 44, [329] = 312, [335] = 122, [336] = 97,
    [337] = 41, [338] = 34, [340] = 60, [341] = 69, [342] = 54,
}
-- the carrier action is running: put the first animation of the asked move on it
local function begin(layer, bank, id, frame)
    local first = FIRST[st.starting]
    st.link = nil
    if st.starting == "F" and st.variant == "draw" and st.drawOver then
        first = DRAW
        local f = st.drawOver.frame + (st.now - st.drawOver.seen) * (st.drawOver.rate or 1)
        if st.drawOver.sameFrame and bank == BANK and id == DRAW then
            logf("draw: carried on at f%.0f (taken over in the same frame the attack began)", frame)
        else
            -- already running since the draw began: carry on, no restart, no blend
            play(layer, DRAW, f, 0)
            logf("draw: carried on at f%.0f", f)
        end
        st.drawOver = nil
    elseif st.starting == "F" and st.variant == "draw" then
        -- Rise's first 13 frames keep the sword on the back, while the game's draw is already about 12 frames in
        first = DRAW
        play(layer, DRAW, 16, 14)
    elseif st.starting == "F" and st.variant == "dodge" then
        first = DRAW
        play(layer, DODGE_IN, 0, 6)
        st.link = { id = DODGE_IN, len = 44, next = DRAW, enter = 42 }
    elseif st.startId or not way_in(layer, st.starting) then
        first = st.startId or first
        local plain = not st.startId and st.way and st.way[st.starting]
        local blend = plain and plain.blend or st.startId and 8 or (st.variant == "offset" and OFFSET_START_BLEND or st.fromBoost and BOOST_BLEND or START_BLEND)
        st.blend = (st.startFrame or 0) + blend
        play(layer, first, st.startFrame or 0, blend)
        logf("start blend %d frames%s", blend, st.fromBoost and " (out of another slash)" or "")
    end
    st.active, st.cur, st.variant, st.startId = true, first, nil, nil
    logf("start %s -> %d (native was %d:%d f%.0f)", st.starting, st.cur, bank, id, frame)
    st.inLink = bank == 20 and id ~= 214
    st.starting, st.want, st.startFrame = nil, nil, 0
    st.status = "playing " .. st.cur
end
-- After an offset or Boost start the game's action still has its Wide Slash to come, so the Surge end goes back on.
re.on_pre_application_entry("UpdateMotion", function()
    if not st.inLink or not st.active then return end
    local ok, err = pcall(function()
        local _, layer = motion_of(st.hunterObj)
        if layer:call("get_MotionBankID") ~= 20 or layer:call("get_MotionID") ~= 214 then return end
        st.inLink = false
        if st.seenId == st.cur and st.seenFrame >= LEN[st.cur] - 8 then
            play(layer, st.cur, st.seenFrame, 0)
            logf("wide slash after %d dropped", st.cur)
        end
    end)
    if not ok and tostring(err) ~= st.lastErr then
        st.lastErr = tostring(err)
        logf("ERROR wide slash check: %s", st.lastErr)
    end
end)
-- The game never asks for Y + B out of a Boost move, only for Y or B. Without this note the Rising Slash would come out as a Falling Slash.
local CHORD_MEMORY = 0.8
local function note_chord(controller)
    local input = controller:get_MergedVirtualInput()
    local kY, kB = input:getKey(KEY_Y), input:getKey(KEY_B)
    if kY:get_OnTrigger() or kB:get_OnTrigger() then st.chordAt = kY:get_On() and kB:get_On() and os.clock() or nil end
end
local function step(controller, hunter)
    local clock = os.clock()
    local took = (clock - (st.clock or clock)) * 60
    st.clock = clock
    if took > 0.1 and took < 6 then st.unit = st.unit + (took - st.unit) * 0.1 end
    st.now = st.now + 1
    st.hunterObj = hunter
    st.controllerObj = controller
    st.idle = false
    local open = partner.open()
    if open or GS_BRACER_BUSY == true or ascendance.busy() and not (cfg.rage and ascendance.rage_charge()) then
        st.boostAt = os.clock()
        if st.active or st.starting and not open then reset("boost move") end
        st.pendAt, st.want, st.upg, st.upgrade, st.chargeLink, st.drawOver, st.drawAt, st.drawTried, st.pass, st.lastName = nil, nil, nil, false, nil, nil, nil, nil, false, ""
        if rg.phase then RAGE.finish(hunter) end
        if open then note_chord(controller) end
        return
    end
    if not cfg.enabled then
        st.idle = true
        if st.active or st.starting then reset("disabled") end
        if rg.phase then RAGE.finish(hunter) end
        return
    end
    st.gs = hunter:get_WeaponType() == 0
    if hunter:get_WeaponType() ~= 0 then if st.active or st.starting then reset("not great sword") end return end
    -- the Ascendance beta has the numbers only there
    if not carrier_index and st.now % 60 == 0 then read_move_numbers("app.Wp00Action.SetID") end
    local action = hunter:get_BaseActionController():get_CurrentAction()
    local full = action and action:get_type_definition():get_full_name() or "none"
    local short = full:match("^app%.Wp00Action%.(.+)$")
    local prevName = st.lastName
    st.lastName = full:match("%.(c%w+)$") or ""
    STAGE2.track(hunter, short)
    st.idle = st.lastName == "cIdle" and not st.active and not st.starting
    st.scsFrame = nil
    if cfg.rage and cfg.rage_rise_timing and short == "cStrongVerticalSlash" then
        pcall(function()
            local _, l = motion_of(hunter)
            st.scsFrame = l and l:call("get_Frame")
        end)
    end
    if cfg.rage or rg.phase then
        -- A charge begun boosted is Ascendance's Destruction. Only a Rage charge already running when the boost begins stays.
        local rage = cfg.rage and (rg.phase or not ascendance.boosted())
        local okr, errr = pcall(rage_step, controller, hunter, rage and short or nil, prevName)
        if not okr and tostring(errr) ~= st.lastErr then
            st.lastErr = tostring(errr)
            logf("ERROR rage: %s", st.lastErr)
        end
    end
    RISE_CHARGE.step(hunter, short)
    if not short then
        if st.active or st.starting then reset("action " .. full) end
        st.drawOver, st.drawAt, st.drawTried = nil, nil, nil
        -- Sword sheathed: the bank must be loaded before the first draw slash, or its start shows the game's draw.
        if cfg.surge and st.now % 30 == 0 then pcall(function()
            local o = hunter:get_GameObject()
            local m = o and o:call("getComponent(System.Type)", motion_t)
            if m and ensure_bank(m) then st.bankReady = true end
        end) end
        return
    end

    local input = controller:get_MergedVirtualInput()
    local kY, kB = input:getKey(KEY_Y), input:getKey(KEY_B)
    local yOn, bOn, yT, bT = kY:get_On(), kB:get_On(), kY:get_OnTrigger(), kB:get_OnTrigger()

    -- The game only takes a fresh Y inside its window (from 54, usable 60-133), Rise also takes a held Y.
    if cfg.rage and short == "cStrongVerticalSlash" and spirit_charge_index then
        if yOn and not bOn and not st.rageHeld then
            local _, ly = motion_of(hunter)
            local f = ly and ly:call("get_Frame") or 0
            if ly and ly:call("get_MotionBankID") == 20 and f >= (cfg.rage_rise_timing and not partner.boosted() and RAGE.riseEntryFrame or 60) and f <= 133 then
                st.rageHeld = true
                logf("Y held at f%.0f of the Strong Charged Slash: starting the Rage charge", f)
                request_action(hunter, spirit_charge_index, "rage charge (Y held)")
            end
        end
    elseif st.rageHeld then
        st.rageHeld = nil
    end

    -- Rise: Y + B from frame 70 to 158 of 105 into link 394, played by WAYS[20][237].
    if cfg.surge and st.bankReady and carrier_index and short == "cStrongVerticalSlash" and not st.active and not st.starting
        and yOn and bOn and (yT or bT) then
        local _, ly = motion_of(hunter)
        local f = ly and ly:call("get_Frame") or 0
        local w = STAGE2.slash.cStrongVerticalSlash
        if f >= w.from and f <= w.to and request_action(hunter, carrier_index, "carrier (Y+B after the Strong Charged Slash)") then
            st.starting, st.startAt, st.startFrame, st.startId, st.variant = "R", st.now, 0, nil, nil
            logf("Y+B at f%.0f of the Strong Charged Slash -> Rising Slash II", f)
        end
    end

    -- Rise: B from frame 152 to 174 of 107 into link 393 (WAYS[20][216]). The game never sees this B.
    if cfg.surge and st.bankReady and carrier_index and short == "cStrongSideSlash" and not st.active and not st.starting and bOn then
        local _, ly = motion_of(hunter)
        local f = ly and ly:call("get_Frame") or 0
        kB:clear()
        local w = STAGE2.slash.cStrongSideSlash
        if bT and not yOn and ly and ly:call("get_MotionBankID") == 20 and ly:call("get_MotionID") == w.anim
            and f >= w.from and f <= w.to and request_action(hunter, carrier_index, "carrier (B after the Strong Wide Slash)") then
            st.starting, st.startAt, st.startFrame, st.startId, st.variant = "V", st.now, 0, nil, nil
            logf("B at f%.0f of the Strong Wide Slash -> Vortex Slash II", f)
        elseif bT then
            logf("B at f%.0f of the Strong Wide Slash, outside Rise's window", f)
        end
    end

    -- The wind-up is only carried on by the charge it led into. Kept longer, the next Rising Slash would start just before its hit.
    if st.offLast and short ~= "cParryCharge" and short ~= "cIdleToParryCharge" and st.now - st.offLast.at > 15 then st.offLast = nil end
    -- Strong Charge reached from a stage III move: show the Rise transition while the game's charge is already running
    if st.chargeLink then
        local c = st.chargeLink
        if short ~= (c.action or "cStrongCharge") then
            if c.started or st.now - c.at > 15 then st.chargeLink = nil end
        else
            local _, layer = motion_of(hunter)
            if layer then
                local bank, id, frame = layer:call("get_MotionBankID"), layer:call("get_MotionID"), layer:call("get_Frame")
                if not c.started then
                    -- 21:12 = the game's strong charge pose
                    c.started = true
                    c.native = (bank == 21) and id or (c.def or HANDOVER.charge.motion)
                    play(layer, c.id, c.from or 0, c.blend or 8, c.bank)
                    logf("charge transition %d playing over %d:%d", c.id, bank, id)
                elseif bank == (c.bank or BANK) and id == c.id then
                    c.frame = frame
                    if c.off and st.offLast then st.offLast.frame = frame end
                    if frame >= c.len - 2 then
                        play(layer, c.native or HANDOVER.charge.motion, 0, c.out or HANDOVER.charge.blend, 21)
                        st.chargeLink = nil
                        logf("charge transition done")
                    end
                elseif c.off and bank == 21 then
                    -- the game moved on to its next charge loop: keep the wind-up showing
                    c.native = id
                    play(layer, c.id, (c.frame or c.from) + 1, 0, c.bank)
                else
                    logf("charge transition ended early at %d:%d f%.0f", bank, id, frame)
                    st.chargeLink = nil
                end
            end
        end
    end

    if st.swapLock then return end   -- just swapped: watch_swap keeps Y and B until both are let go

    if cfg.surge and not st.bankReady then pcall(function()
        st.bankReady = ensure_bank(hunter:get_GameObject():call("getComponent(System.Type)", motion_t))
    end) end
    if not cfg.surge or not st.bankReady then
        -- no animations, no Surge: the buttons stay with the game
        st.drawOver, st.drawAt, st.drawTried = nil, nil, nil
        if st.active or st.starting then reset("moveset off") end
        return
    end

    -- Y+B was handed to the game (offset entry): leave the buttons alone until they are let go
    if st.pass and not st.starting then
        if yOn or bOn then
            st.pendAt = nil
            return
        end
        st.pass = false
    end

    -- Rise swings from the first frame of the draw, so its clip lies over the game's draw and carries on into the attack.
    if short == "cWpMoveOn" then
        -- only the moving draw is a draw attack, a standing Y (cWpOn) just draws the sword as in the unmodded game
        st.drawAt = st.drawAt or st.now
        local d = st.drawOver
        if (d or (yOn and st.now - st.drawAt <= 4)) and not st.active then
            local mm, ly = motion_of(hunter)
            if ly and ensure_bank(mm) then
                if not d then
                    lay_draw(ly)
                    logf("draw: Rise draw slash laid over %s (was %d:%d)", short, st.drawOver.bank, st.drawOver.id)
                elseif ly:call("get_MotionBankID") == BANK and ly:call("get_MotionID") == DRAW then
                    local f = ly:call("get_Frame")
                    -- below 60 fps a step is more than one animation frame
                    if f > d.frame and st.now > d.seen then d.rate = (f - d.frame) / (st.now - d.seen) end
                    d.frame, d.seen = f, st.now
                else
                    local f = d.frame + (st.now - d.seen) * (d.rate or 1)
                    play(ly, DRAW, f, 0)
                    logf("draw: game put its own animation back, Rise clip restored at f%.0f", f)
                end
            end
        end
    elseif st.drawOver and st.now - st.drawOver.seen > 6 then
        st.drawOver = nil
    end
    if short == "cWpMoveOn" then
        -- The Rise clip replaces the animation that asks for the attack, so the attack is started here, tap or hold.
        if (yOn or st.drawOver) and not st.drawTried and not st.starting and not st.active and carrier_index and st.now - st.drawAt >= 9 then
            st.drawTried = true
            st.starting, st.startAt, st.startFrame, st.variant, st.startId = "F", st.now, 0, "draw", nil
            logf("draw: starting the attack at draw frame %d (%s)", st.now - st.drawAt, yOn and "Y held" or "tap")
            if not request_action(hunter, carrier_index, "carrier (held draw)") then st.starting, st.variant = nil, nil end
        end
    else
        st.drawAt, st.drawTried = nil, nil
    end

    if OFFSET_SLASH[short] and not st.active and not st.starting then
        local taken = offset_to_rising(hunter, yOn and bOn, yT or bT)
        if taken then
            kY:clear()
            kB:clear()
            return
        end
    else
        st.risingAsked = nil
    end

    local owns = st.active or st.starting or NEUTRAL[short]
    if not owns then
        st.pendAt = nil
        return
    end

    -- A lone Y or B starts at once, a second button within CHORD frames swaps it for the Rising Slash before it shows.
    if st.upg then
        if st.now > st.upg.untilN then
            st.upg = nil
        elseif (st.upg.first == "F" and bOn) or (st.upg.first == "V" and yOn) then
            st.upgrade = st.upg.blend or 4
            st.upg, st.pendAt, st.want = nil, nil, nil
            yT, bT = false, false
        end
    end
    -- mid-combo a press waits CHORD frames so Y+B is not read as Y then B
    if yT or bT then
        if not st.pendAt then
            st.pendAt, st.pendY, st.pendB = st.now, false, false
            st.pressN = st.now
        end
    end
    if st.pendAt then
        st.pendY, st.pendB = st.pendY or yOn, st.pendB or bOn
        local fast = not st.active and not st.starting
        if (st.pendY and st.pendB) or st.now - st.pendAt >= CHORD or fast then
            st.want = (st.pendY and st.pendB) and "R" or (st.pendY and "F" or "V")
            if fast and st.want ~= "R" then st.upg = { untilN = st.pendAt + CHORD, first = st.want } end
            st.wantAt, st.pendAt = st.now, nil
        end
    end
    -- the game never sees Y/B while the script owns the combo
    kY:clear()
    kB:clear()

    if not st.active and not st.starting and not st.upgrade and not st.want and st.now % 30 ~= 0 then return end
    local m, layer = motion_of(hunter)
    if not layer then return end
    local bank, id, frame = layer:call("get_MotionBankID"), layer:call("get_MotionID"), layer:call("get_Frame")

    -- have the bank loaded before the first press
    if not st.active and st.now % 30 == 0 then pcall(ensure_bank, m) end
    if st.upgrade then
        local blend = st.upgrade
        st.upgrade = false
        if st.starting then
            st.starting = "R"
            logf("second button: start becomes Rising")
        elseif st.active and (st.cur == FIRST.F or st.cur == FIRST.V) and (frame < 10 or st.link and st.link.way) then
            st.link = nil
            if not way_in(layer, "R") then play(layer, FIRST.R, 0, st.fromBoost and BOOST_BLEND or blend) end
            st.cur = FIRST.R
            st.status = "playing " .. st.cur
            logf("second button: swapped to Rising at f%.0f", frame)
        end
        st.rHold = (st.pressN or st.now) + hold_steps()
    end
    if st.starting then
        if full == CARRIER then
            if not ensure_bank(m) then
                if st.now - st.startAt > 120 then
                    attachedTo = nil
                    reset("bank not found")
                end
                return
            end
            begin(layer, bank, id, frame)
        elseif NEUTRAL[short] and st.now - st.startAt >= 2 and st.askedAgain ~= st.startAt then
            st.askedAgain = st.startAt   -- the game changed its own step in the same frame and dropped the request
            request_action(hunter, carrier_index, "carrier (again)")
        elseif st.now - st.startAt > 20 then
            reset("carrier did not start, action " .. short)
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
            if not request_action(hunter, carrier_index, "carrier") then
                kB:set_On(true)
                kB:set_OnTrigger(true)
            end
        end
        return
    end

    -- As in the unmodded game, no second offset charge comes straight out of an offset move.
    if st.rHold and (not cfg.offset_hold or st.way) then st.rHold = nil end
    if st.rHold then
        if not (yOn and bOn) then
            st.rHold = nil
        elseif st.now >= st.rHold then
            st.rHold = nil
            local cid, cfr = layer:call("get_MotionID"), frame
            -- the blend the slash began with may still be running
            local cblend = cid == FIRST.R and math.max(0, (st.blend or 0) - frame) or 0
            local clen = OFFHOLD[cid] and OFFHOLD[cid] + 2
            if not clen then
                -- still in the link animation before the Rising Slash: wait for the slash itself
                st.rHold = st.now + 1
            elseif cfr > OFFHOLD[cid] then
                -- the sword is already on the ground: it stays a Surge Rising Slash
                clen = nil
            else
                logf("Y+B held: offset charge under %s f%.0f", tostring(st.cur), frame)
            end
            if not clen then
            elseif (request_action(hunter, parry_index, "offset charge") or request_action(hunter, parry_index2, "offset charge (from idle)")) then
                kY:set_On(yOn)
                kB:set_On(bOn)
                st.pass = true
                reset("handed over to offset charge")
                st.chargeLink = { id = cid, bank = BANK, len = clen, from = cfr, blend = cblend, out = HANDOVER.offset.blend,
                    action = "cParryCharge", def = HANDOVER.offset.motion, at = st.now, started = false, off = true }
                st.offLast = { id = cid, frame = cfr, at = st.now }
                return
            else
                -- the game did not take the charge, so the Surge Rising Slash goes on rather than stopping mid-swing
                logf("offset charge refused, Rising Slash goes on")
            end
        end
    end

    if full ~= CARRIER then
        MOVE_TURN.step(controller, hunter, nil)
        if st.now - (st.beganAt or -9) > 1 then
            -- pressed just as the move ended: it starts the next one
            local want = NEUTRAL[short] and st.wantAt == st.now and st.want or nil
            reset("left carrier for " .. short)
            st.want = want
        end
        return
    end
    if bank ~= BANK then reset(string.format("motion changed to %d:%d", bank, id)) return end
    -- How far the animation moves per game frame. The game moves a new one on before it is drawn, so joins without a blend start that much earlier.
    if id == st.seenId and frame > st.seenFrame then st.adv = math.min(frame - st.seenFrame, 3) end
    st.seenId, st.seenFrame = id, frame
    local adv = st.adv or 1
    MOVE_TURN.step(controller, hunter, id, frame)
    if st.link then
        if id ~= st.link.id then
            st.link = nil
        elseif frame >= st.link.len - 2 then
            local l = st.link
            st.link = nil
            if l.via then
                -- second link animation (Rise: 396 -> 381 from f47 -> Vortex Slash III)
                play(layer, l.via.id, l.via.from, 0)
                st.link = { id = l.via.id, len = l.via.len, next = l.next, enter = l.enter }
            else
                local past = frame - (l.len - 2)
                local at = l.way and l.enter + past or (l.seam and frame or l.enter - 1 + past) - adv
                enter_move(layer, l.next, math.max(0, at), l.out or 0)
                st.cur = l.next
                st.status = "playing " .. st.cur
            end
        end
        return
    end
    if id == RISE_OFFSET.id and landed_offset(hunter, frame) then reset("offset landed") return end
    local cont = CONT[st.cur]
    if cont and id == st.cur and frame >= cont.at then
        play(layer, cont.next, frame + 1.3 - adv, 0)
        st.cur = cont.next
        st.status = "playing " .. st.cur
    end
    local info = INFO[st.cur]
    if not info then return end
    -- which frame of which animation the current press was made on (hit stop freezes the frame, so it is recorded, not computed)
    if st.want and st.wantSeen ~= st.wantAt then st.wantSeen, st.wantFrame, st.wantMot = st.wantAt, frame, id end
    local fresh = st.want and st.now - st.wantAt <= BUFFER
    local win
    local rise = RISE[st.cur]
    if rise then
        -- Rise's rule: a press counts from `pre` frames before a window and fires on its first frame.
        fresh = false
        if st.want then
            local pf = (st.wantMot == id) and st.wantFrame or -1000
            for _, w in ipairs(rise) do
                local pre = type(w.pre) == "table" and w.pre[st.want] or w.pre
                if (not w.only or w.only == st.want) and frame >= w.from and (w.to == 0 or frame <= w.to) and pf >= w.from - pre then
                    win = w
                    fresh = true
                    break
                end
            end
        end
    end
    if not fresh then return end
    if win and win.again then
        local bl = type(win.blend) == "table" and win.blend[st.want] or win.blend
        logf("late restart %d f%.0f -%s-> %d (pressed f%.0f)", st.cur, frame, st.want, FIRST[st.want], st.wantFrame or -1)
        play(layer, FIRST[st.want], 0, bl)
        take_move(FIRST[st.want])
        return
    end
    if info.s < 3 then
        if frame >= info.cancel then
            local move, enter, link, link_len, via = table.unpack((win and win.next and win.next[st.want]) or NEXT[st.cur][st.want])
            local wb = win and (type(win.blend) == "table" and win.blend[st.want] or win.blend) or 10
            -- the draw slash leaves the right hand ~34 cm off where the links expect it (a snap in Rise): blend longer
            local blend = (st.cur == DRAW) and 14 or wb
            if link then
                play(layer, link, 0, blend)
                st.link = { id = link, len = link_len, next = move, enter = enter, via = via }
            else
                enter_move(layer, move, enter, blend)
            end
            logf("chain %d f%.0f -%s-> %d%s", st.cur, frame, st.want, move, link and (" via " .. link) or "")
            take_move(move)
        end
    elseif win and win.charge then
        -- Y after a stage III move: Strong Charge (hold Y to charge), as in Rise. From there it is the normal Wilds chain.
        do
            -- As in Rise the charge counts from the Y press, with the Rise transition played over it.
            logf("strong charge from %d f%.0f via %d", st.cur, frame, info.clink[1])
            st.want = nil
            local cl = info.clink
            if request_action(hunter, charge_index, "strong charge") then
                kY:set_On(yOn)
                reset("handed over to strong charge")
                st.chargeLink = { id = cl[1], len = cl[2], at = st.now, started = false, blend = win.blend }
                st.riseCharge = { kind = "cStrongCharge", at = st.now }
            end
        end
    elseif frame >= info.restart then
        logf("restart %d f%.0f -%s-> %d", st.cur, frame, st.want, FIRST[st.want])
        play(layer, FIRST[st.want], 0, 8)
        take_move(FIRST[st.want])
    end
end

-- Late in the standing draw the sword is already in front, so the draw slash would jump there. The normal first slash fits.
local DRAW_DONE = 28
local function draw_is_done(hunter)
    local _, layer = motion_of(hunter)
    return layer ~= nil and layer:call("get_Frame") >= DRAW_DONE
end
-- The game's own first charge, Wide Slash and Rising Slash requests become Surge moves, also out of a dodge.
local hookErr, skipRet, skipFail, skipRetFail = false, false, false, false
local function on_request(args)
    local skip = false
    if st.own or partner.asking() or not cfg.enabled or partner.busy() then return end
    local ok, err = pcall(function()
        local h = sdk.to_managed_object(args[2])
        if not h or not h:get_IsMaster() or h:get_WeaponType() ~= 0 then return end
        if sdk.to_int64(args[3]) ~= LAYER_BASE or (sdk.to_int64(args[5]) & 0xff) ~= 0 then return end
        local id = args[4]
        if sdk.get_native_field(id, action_id_t, "_Category") ~= 2 then return end
        local idx = sdk.get_native_field(id, action_id_t, "_Index")
        -- In Rise only a dodge follows the Rage Slash, so the game's follow-ups and the Surge openers are dropped.
        if cfg.rage and rg.phase and (st.lastName == "cSpiritVerticalSlash" or st.lastName == "cSpiritVerticalSlash2")
            and (REDIRECT[idx] or idx == carrier_index or idx == up_index or idx == parry_index or idx == parry_index2) then
            skip, skipFail = true, true
            return
        end
        -- Rise has no Y + B follow-up from the Strong Charged Slash but Rising Slash II (frames 70 to 158, asked for in the step).
        if cfg.surge and st.bankReady and st.lastName == "cStrongVerticalSlash" and not st.starting and (idx == up_index or idx == parry_index or idx == parry_index2) then
            skip, skipFail = true, true
            return
        end
        if cfg.rage and cfg.rage_rise_timing and not partner.boosted() and idx == spirit_charge_index and st.scsFrame and st.scsFrame < RAGE.riseEntryFrame then
            -- Rise: the Rage charge cannot start before frame 71 of the Strong Charged Slash
            skip, skipFail = true, true
            return
        end
        -- Test option, also in the Wilds moveset, where the same request starts the game's own True Charge.
        if cfg.rage_shortcut and REDIRECT[idx] == "F" and not st.active and not st.starting and spirit_charge_index and NEUTRAL[st.lastName or ""] then
            if request_action(h, spirit_charge_index, "rage charge (test shortcut)") then
                skip = true
                return
            end
        end
        if cfg.surge and st.bankReady and not cfg.offset_hold and (idx == parry_index or idx == parry_index2) then
            -- The animations still carry the game's offset charge window, so a held Y+B would pull the combo into it.
            if idx == parry_index2 and not st.active and not st.starting and carrier_index and request_action(h, carrier_index, "carrier (Y+B from neutral)") then
                st.starting, st.startAt, st.startFrame, st.startId, st.variant = "R", st.now, 0, nil, nil
                logf("game asked for the offset charge from neutral -> Surge R")
                skip = true
                return
            end
            skip, skipFail = true, true
            return
        end
        if st.active or not cfg.surge or not st.bankReady or not carrier_index then return end
        local t = REDIRECT[idx]
        if not t then return end
        local fromBoost = partner.open()
        local chord = fromBoost and t ~= "R" and st.chordAt and os.clock() - st.chordAt < CHORD_MEMORY
        if chord then t = "R" end
        -- Y or B of that Y+B, remembered by the game
        if OFFSET_SLASH[st.lastName or ""] and (st.risingAsked or st.starting == "R" or st.chargeLink) then
            skip, skipFail = true, true
            return
        end
        if st.starting and st.now - st.startAt < 3 then return end
        if idx ~= carrier_index then
            -- editing the id in place is ignored by the game: ask for the carrier ourselves and drop the game's request
            if not request_action(h, carrier_index, "carrier (redirect)") then return end
            skip = true
        end
        st.starting, st.startAt, st.startFrame, st.startId = t, st.now, (idx == up_index) and 8 or 0, nil
        -- only once the move really starts: a dropped request must leave the Y+B note and the hold alone
        if chord then
            st.chordAt = nil
            st.rHold = st.now + hold_steps()
        end
        if idx == up_index and st.offLast and (st.lastName == "cParryCharge" or st.lastName == "cIdleToParryCharge") then
            -- Y+B let go too early asks for a plain Rising Slash, which carries on from where the wind-up stopped.
            st.startId, st.startFrame = st.offLast.id, st.offLast.frame
            st.chargeLink = nil
        end
        st.offLast = nil
        local from = st.lastName or ""
        if (OFFSET_SLASH[from] or fromBoost) and t ~= "R" then st.upg = { untilN = st.now + CHORD, first = t, blend = OFFSET_START_BLEND } end
        st.variant = (t == "F" and from:match("^cWp.*On$")) and "draw" or ((t == "F" and from:match("^cDodge")) and "dodge" or nil)
        if st.variant == "draw" and from == "cWpOn" and draw_is_done(h) then st.variant = nil end
        if t == "R" and from == "cParryCharge" then st.variant = "offset" end
        logf("game request %d -> Surge %s (from %s%s)", idx, t, from, st.variant and (", " .. st.variant .. " version") or "")
    end)
    if not ok and not hookErr then
        hookErr = true
        logf("ERROR request hook: %s", tostring(err))
    end
    if skip then
        skipRet, skipRetFail, skipFail = true, skipFail, false
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end
do
    local ht = sdk.find_type_definition("app.HunterCharacter")
    for _, sig in ipairs(REQUESTS) do
        local mth = ht and ht:get_method(sig)
        if mth then
            sdk.hook(mth, on_request, function(r)
                if skipRet then
                    skipRet = false
                    return sdk.to_ptr(skipRetFail and 0 or 1)
                end
                return r
            end)
        else
            logf("hook target missing: %s", sig)
        end
    end
end

-- Runs in the frame the game switches animation, so its own animation never shows for a frame.
-- Ours resumes at the frame it had just before the switch, less the step the layer already took this frame.
local function rage_hook_frame()
    local l = rg.phase and rg.layer
    rg.hookFrame = l and l:call("get_MotionBankID") == BANK and l:call("get_MotionID") == rg.id and l:call("get_Frame") - st.unit or nil
end
pcall(function()
    local m = sdk.find_type_definition("app.Wp00Action.cChargeAttackBase"):get_method("doEnter")
    if m then sdk.hook(m, function(args) rg.enterThis = args[2]; rage_hook_frame() end, function(r)
        local this = rg.enterThis
        rg.enterThis = nil
        if this and rg.phase and cfg.rage and rg.hunter then pcall(function()
            local a = sdk.to_managed_object(this)
            local n = a:get_type_definition():get_full_name():match("%.(c%w+)$")
            if n ~= "cSpiritVerticalSlash" and n ~= "cSpiritVerticalSlash2" then return end
            local ch = a:call("get_Chara")
            if not ch or ch:get_address() ~= rg.hunter:get_address() then return end
            rage_step(rg.controller, rg.hunter, n, nil, true)
        end) end
        return r
    end) end
    local j = sdk.find_type_definition("app.Wp00Action.cChargeBase"):get_method("checkSetJustMotion")
    if j then sdk.hook(j, function(args) rg.justThis = args[2]; rage_hook_frame() end, function(r)
        local this = rg.justThis
        rg.justThis = nil
        if this and (rg.phase == "entry" or rg.phase == "loop") and cfg.rage and rg.hunter then pcall(function()
            local ch = sdk.to_managed_object(this):call("get_Chara")   -- other hunters charge too
            if ch and ch:get_address() == rg.hunter:get_address() then rage_step(rg.controller, rg.hunter, "cSpiritCharge", nil, true) end
        end) end
        return r
    end) end
end)

-- Runs in the frame the action begins, so the game's Wide Slash or draw pose never shows.
pcall(function()
    local td = sdk.find_type_definition(CARRIER)
    local m = td and td:get_method("doEnter")
    if not m then
        logf("draw: no doEnter on the carrier action (one-frame pop not covered)")
        return
    end
    -- Other players' hunters run the same action online: their start must not clear the own hunter's state.
    local function own_action(this)
        local ch = sdk.to_managed_object(this):call("get_Chara")
        return ch and ch:get_address() == st.hunterObj:get_address()
    end
    sdk.hook(m, function(args)
        st.enterThis = args[2]
        if not st.hunterObj or not own_action(args[2]) then return end
        st.fromBoost, st.way = nil, nil
        -- read before the action begins: afterwards the game's own animation has replaced the Boost one
        if st.starting then pcall(function()
            local _, l0 = motion_of(st.hunterObj)
            local bank0 = l0:call("get_MotionBankID")
            st.way = WAYS[bank0] and WAYS[bank0][l0:call("get_MotionID")]
            local s = not st.way and bank0 == 20 and STAGE2.carried(l0)
            if s and s.button == st.starting then
                st.way, st.rHold = WAYS[20][s.anim], nil
                logf("stage II %s after a walk-out of %d", s.button, s.anim)
            end
            st.fromBoost = bank0 == BOOST_BANK or bank0 == BRACER_BANK
                or bank0 == 20 and GAME_SLASH[l0:call("get_MotionID")] and l0:call("get_Frame") > 10
                or st.boostAt ~= nil and os.clock() - st.boostAt < BOOST_FADE
        end) end
    end, function(r)
        local this = st.enterThis
        st.enterThis = nil
        local d = st.drawOver
        if this and st.starting and not partner.busy() and st.hunterObj then pcall(function()
            local a = sdk.to_managed_object(this)
            if a:get_type_definition():get_full_name() ~= CARRIER then return end
            local ch = a:call("get_Chara")
            if not ch or ch:get_address() ~= st.hunterObj:get_address() then return end
            local mm, ly = motion_of(st.hunterObj)
            if not ly then return end
            if d and st.starting == "F" and st.variant == "draw" then
                -- the game moves the clip on before it is drawn, so any later start skips part of the sword's turn
                play(ly, DRAW, d.frame + (st.now - d.seen - 1) * (d.rate or 1), 0)
                d.sameFrame = true
            elseif ensure_bank(mm) then
                st.beganAt = st.now
                begin(ly, ly:call("get_MotionBankID"), ly:call("get_MotionID"), ly:call("get_Frame"))
            end
        end) end
        return r
    end)
end)

-- Draw attack, first frame: the Rise clip goes on in the same frame the game starts its draw, so the game's draw never shows.
pcall(function()
    local td = sdk.find_type_definition("app.Wp00Action.cWpMoveOn")
    local m = td and td:get_method("doEnter")
    if not m then
        logf("draw: no doEnter on the moving draw (the game's draw shows for one frame)")
        return
    end
    sdk.hook(m, function(args) st.drawThis = args[2] end, function(r)
        local this = st.drawThis
        st.drawThis = nil
        if this and cfg.enabled and cfg.surge and not partner.busy() and not partner.open()
            and not st.active and not st.starting and not st.swapLock and st.hunterObj then
            local ok, err = pcall(function()
                local a = sdk.to_managed_object(this)
                if a:get_type_definition():get_full_name() ~= "app.Wp00Action.cWpMoveOn" then return end
                local ch = a:call("get_Chara")
                if not ch or ch:get_address() ~= st.hunterObj:get_address() then return end
                if not st.controllerObj:get_MergedVirtualInput():getKey(KEY_Y):get_On() then return end
                local mm, ly = motion_of(st.hunterObj)
                if not ly or not ensure_bank(mm) then return end
                logf("draw: Rise draw slash from its first frame (over %d:%d)", ly:call("get_MotionBankID"), ly:call("get_MotionID"))
                lay_draw(ly)
            end)
            if not ok then logf("ERROR draw start: %s", tostring(err)) end
        end
        return r
    end)
end)

-- In seconds so the swap is equally easy at every frame rate. Drawing and sheathing count as sheathed.
local SWAP_TIME = 0.12
local SWAP_FROM = { cWpOn = true, cWpMoveOn = true, cWpOff = true, cWpMoveOff = true }
local function watch_swap(controller, hunter)
    local input = controller:get_MergedVirtualInput()
    local kY, kB = input:getKey(KEY_Y), input:getKey(KEY_B)
    local yOn, bOn = kY:get_On(), kB:get_On()
    if st.swapLock then
        -- after a swap Y and B count again once both are let go
        if yOn or bOn then
            kY:clear()
            kB:clear()
            input:getKey(KEY_DRAW):clear()
        else
            st.swapLock = false
        end
        st.yWas, st.bWas, st.swapFirst = yOn, bOn, nil
        return
    end
    local yNew, bNew = yOn and not st.yWas, bOn and not st.bWas
    st.yWas, st.bWas = yOn, bOn
    if not (yNew or bNew) or not cfg.enabled or not cfg.swap_combo or not lt_held() or hunter:get_WeaponType() ~= 0 then return end
    if not st.swapFirst or os.clock() - st.swapFirst > SWAP_TIME then
        local action = hunter:get_BaseActionController():get_CurrentAction()
        local name = action and action:get_type_definition():get_full_name():match("%.(c%w+)$")
        -- Sheathed only: with the sword out LT is Focus Mode, and Y + B there is a Rising Slash.
        st.swapFirst, st.swapIn = (not hunter:get_IsWeaponOn() or SWAP_FROM[name or ""]) and os.clock() or nil, name
        -- the first of the two buttons: the other one has SWAP_TIME to follow
        if not (yNew and bNew) then return end
    end
    if not (yOn and bOn) then return end
    if st.swapFirst then
        -- sheathed, Y also draws the sword
        kY:clear()
        kB:clear()
        input:getKey(KEY_DRAW):clear()
        st.swapFirst = nil
        swap_moveset()
    else
        logf("LT + Y + B without a swap, during %s", tostring(st.swapIn))
    end
end

-- Rage boost and Rise's half damage taken (_DamageReduceRate) go onto the shared attack value and back after.
do
    local changed, broken = {}
    -- the value goes back once the damage is worked out in evHit_Damage, or at the next hit if that call never came
    local function restore(kind)
        local c = changed[kind]
        if c then
            c.atk:set_field("_Attack", c.value)
            changed[kind] = nil
        end
    end
    local function scale(kind, args, rate)
        restore(kind)
        if broken then return end
        local ok, err = pcall(function()
            if not sdk.to_managed_object(args[2]):get_IsMaster() then return end
            local atk = sdk.to_managed_object(args[3]):get_field("<AttackData>k__BackingField")
            changed[kind] = { atk = atk, value = atk:get_field("_Attack") }
            atk:set_field("_Attack", changed[kind].value * rate)
        end)
        -- one error is enough to know the hit layout is not what is expected, and a log line per hit would cost each hit
        if not ok then
            logf("ERROR rage hit, Rage boost and damage cut off: %s", tostring(err))
            changed[kind] = nil
            broken = true
        end
    end
    local character = sdk.find_type_definition("app.HunterCharacter")
    local attack, attackDone = character:get_method("evHit_AttackPreProcess"), character:get_method("evHit_AttackPostProcess")
    local damage, damageDone = character:get_method("evHit_DamagePreProcess"), character:get_method("evHit_Damage")
    -- a game update that renames these must only cost the Rage boost and damage cut, not the whole script
    if not (attack and attackDone and damage and damageDone) then
        logf("ERROR rage hit methods not found, Rage boost and damage cut off")
    else
        -- the monster works out the damage between the hunter's attack pre and post process
        sdk.hook(attack, function(args)
            if rg.boost and rg.phase == "slash" then scale("attack", args, rg.boost) end
        end)
        sdk.hook(attackDone, function() restore("attack") end)
        sdk.hook(damage, function(args)
            if rg.phase == "entry" or rg.phase == "loop" then
                rg.hitAt = st.now
                scale("damage", args, 1 - RAGE.boost.cut)
            end
        end)
        sdk.hook(damageDone, nil, function(r)
            restore("damage")
            return r
        end)
    end
end

-- Rise's hit values on the game's own hit sets, swapped per hit as in ascendance_dividing_slash.lua (hits.swap).
do
    local HIT = {
        -- The released game's value of each donor set. Rise values are x1.25, scaled by the file's own value.
        game = { [4] = 42, [5] = 38, [22] = 91, [23] = 112, [24] = 164, [25] = 209, [26] = 100, [27] = 134, [28] = 199, [29] = 267 },
        -- bank clip -> donor set, Rise motion value, element rate, part break, wound rate, stun (Rise sets 76 to 87)
        clip = {
            [213] = { 4, 58, 1.3 }, [326] = { 4, 58, 1.3 }, [216] = { 4, 95, 1.4 }, [217] = { 4, 121, 1.8 },
            [214] = { 4, 34, 1.6 }, [252] = { 4, 66, 2.0 }, [218] = { 4, 24, 1.4, nil, nil, 25 },
            [248] = { 4, 61, 3.0 }, [303] = { 4, 61, 3.0 }, [313] = { 4, 61, 3.0 }, [219] = { 4, 66, 3.0 },
            [215] = { 5, 42, 1.3, 1.5, 1.2 }, [220] = { 5, 78, 1.3, 1.6, 1.35 }, [221] = { 5, 141, 1.5, 2.0, 1.5 },
        },
        -- Rage Slash (clip 329): one hit per charge level, Rise sets 39 to 42, on either of the game's two hits of that level
        rage = { clip = 329, first = 22, levels = 4, mv = { 118, 118, 138, 179 }, element = { 1.0, 1.5, 2.0, 3.0 } },
        copies = {}, slot = 0, broken = false,
    }
    function HIT.values(id, set)
        local c = HIT.clip[id]
        if c then return c[1] == set and c or nil end
        local r = HIT.rage
        local level = id == r.clip and HIT.game[set] and set >= r.first and (set - r.first) % r.levels + 1
        return level and { set, r.mv[level], r.element[level], 1.0 } or nil
    end
    -- the bank clip on the own hunter's body when the hit is a Surge or Rage one
    function HIT.clip_of(hunter)
        if not hunter:get_IsMaster() or hunter:get_WeaponType() ~= 0 then return nil end
        local _, layer = motion_of(hunter)
        return layer and layer:call("get_MotionBankID") == BANK and layer:call("get_MotionID") or nil
    end
    -- after the game has made the hit's attack data: swap in a copy with Rise's values
    function HIT.swap(hit, id)
        local attack = hit:get_field("<AttackData>k__BackingField")
        local source = attack and attack:call("get_UserData()")
        local v = source and HIT.values(id, source:call("get_RequestSetIndex()"))
        if not v then return end
        local file = source:get_field("_Attack")
        local copy = attack:call("MemberwiseClone()"):add_ref()
        local rise = math.floor(math.floor(v[2] * 1.25 + 0.5) * file / HIT.game[v[1]] + 0.5)
        copy:set_field("_Attack", attack:get_field("_Attack") * rise / file)
        copy:set_field("_StatusAttrRate", v[3])
        if v[4] then copy:set_field("_PartsBreakRate", v[4]) end
        if v[5] then copy:set_field("_TearScarCreateRate", v[5]) end
        if v[6] then copy:set_field("_StunDamage", v[6]) end
        hit:set_field("<AttackData>k__BackingField", copy)
        HIT.slot = HIT.slot % 64 + 1
        HIT.copies[HIT.slot] = copy
    end
    local make = sdk.find_type_definition("app.HunterCharacter"):get_method("makeActualAttackParam(app.HitInfo, System.Boolean)")
    if not make then
        logf("ERROR makeActualAttackParam not found, Surge hits keep the game's values")
    else
        sdk.hook(make, function(args)
            local storage = thread.get_hook_storage()
            storage.surge_hit = nil
            if HIT.broken then return end
            local ok, err = pcall(function()
                local id = HIT.clip_of(sdk.to_managed_object(args[2]))
                if id then storage.surge_hit = { hit = sdk.to_managed_object(args[3]), id = id } end
            end)
            if not ok then HIT.broken = true logf("ERROR Surge hit values off: %s", tostring(err)) end
        end, function(r)
            local storage = thread.get_hook_storage()
            local c = storage and storage.surge_hit
            if not c then return r end
            storage.surge_hit = nil
            local ok, err = pcall(HIT.swap, c.hit, c.id)
            if not ok then HIT.broken = true logf("ERROR Surge hit values off: %s", tostring(err)) end
            return r
        end)
    end
end

local merging
sdk.hook(INPUT, function(args)
    merging = sdk.to_managed_object(args[2])
end, function(retval)
    local controller = merging
    merging = nil
    ascendance.watch()
    -- tells Great Sword Boost that Y, B and Y + B belong to the Surge slashes
    GS_SURGE_MOVES = cfg.enabled and cfg.surge and st.bankReady or false
    -- tells Great Sword Boost that the charge after a Strong Charged Slash is animated here
    GS_SURGE_RAGE = cfg.enabled and cfg.rage
    local hunter
    local ok, err = pcall(function()
        local h = controller and controller:get_Character()
        if not h or not h:get_IsMaster() or not h:get_IsUserControl() then return end
        hunter = h
        watch_swap(controller, h)
    end)
    if GS_BRACER_STEP then GS_BRACER_STEP() end   -- Great Sword Boost reads the buttons before this one hides them
    if ok and hunter then ok, err = pcall(step, controller, hunter) end
    if not ok and tostring(err) ~= st.lastErr then
        st.lastErr = tostring(err)
        logf("ERROR %s", st.lastErr)
        -- all of the combo's state, or a half-cleared link or hold would act on the next press
        reset("error")
    end
    if #logLines > 0 and st.idle and os.clock() - logSaved > 3 then save_log() end
    return retval
end)

-- Online, receiving side: plays the clip another copy of this mod named, on that player's hunter. Never touches the own hunter.
do
    -- seconds: for the game to start the action, and for the animations to load the first time
    local ACTION_WAIT, BANK_WAIT = 0.5, 5.0
    local CHARGE_LINK = {}
    for _, info in pairs(INFO) do
        if info.clink then CHARGE_LINK[info.clink[1]] = true end
    end
    local others = {}   -- by address of the hunter

    local function runs_action(other)
        local id = other.hunter:call("get_BaseActionController"):call("get_CurrentActionID")
        return sdk.get_native_field(id, action_id_t, "_Category") == other.category and sdk.get_native_field(id, action_id_t, "_Index") == other.index
    end
    -- clips that hand over to one of the game's own charge animations: frame, motion in bank 21, blend (as on the own hunter)
    local function lead_of(other)
        if CHARGE_LINK[other.clip] then return LEN[other.clip] - 2, HANDOVER.charge.motion, HANDOVER.charge.blend end
        if OFFHOLD[other.clip] and (other.index == parry_index or other.index == parry_index2) then
            return OFFHOLD[other.clip], HANDOVER.offset.motion, HANDOVER.offset.blend
        end
    end
    local function step_other(address, other)
        local waited = os.clock() - other.since
        if not runs_action(other) then
            if other.started or waited > ACTION_WAIT then others[address] = nil end
            return
        end
        local motion, layer = motion_of(other.hunter)
        if not layer or other.hunter:call("get_WeaponType") ~= 0 then
            others[address] = nil
            return
        end
        if not ensure_bank(motion, other) then
            if waited > BANK_WAIT then
                others[address] = nil
                logf("online: animations did not load for another hunter")
            end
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
            if at and frame >= at then
                change(layer, id, 0, blend, 21)
                others[address] = nil
            end
        elseif other.frame >= LEN[other.clip] - 2 then
            others[address] = nil
        else
            -- One game frame is st.unit animation frames at any frame rate.
            other.frame = other.frame + st.unit
            change(layer, other.clip, other.frame, 0)
        end
    end
    -- before the skeletons move, so the game's own animation never shows
    re.on_pre_application_entry("UpdateMotion", function()
        for address, other in pairs(others) do
            local ok, err = pcall(step_other, address, other)
            if not ok then
                others[address] = nil
                logf("ERROR online, clip %d dropped: %s", other.clip, tostring(err))
            end
        end
    end)

    local function receive(network, packet, value)
        local clip, frame, blend = online.unpack(value)
        local hunter = cfg.enabled and LEN[clip] and network:call("get_Character")
        if not hunter then return end
        others[hunter:get_address()] = { hunter = hunter:add_ref(), clip = clip, frame = frame, blend = blend, since = os.clock(),
            category = packet:get_field("ActionCategory"), index = packet:get_field("ActionIndex") }
        logf("online: clip %d from frame %d on another hunter", clip, frame)
    end
    local t = sdk.find_type_definition("app.cReplicaHunterNetwork")
    local m = t and t:get_method("receivePacket_ActionInternalSync")
    if m then sdk.hook(m, function(args)
        local ours = false
        local ok, err = pcall(function()
            local packet = sdk.to_managed_object(args[3])
            local value = packet:get_field("MarkedValue") & 0xFFFFFFFF
            ours = online.is_ours(value)
            if ours then
                receive(sdk.to_managed_object(args[2]), packet, value)
            elseif online.is_boost(value) then
                -- the other mod animates that hunter, and two clips would fight every frame
                local hunter = sdk.to_managed_object(args[2]):call("get_Character")
                if hunter then others[hunter:get_address()] = nil end
            end
        end)
        if not ok then logf("ERROR online, message not read: %s", tostring(err)) end
        if ours then return sdk.PreHookResult.SKIP_ORIGINAL end   -- the number means nothing to the game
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
        if changed then
            list[key] = v
            apply_scroll()
            save()
        end
    end
    box("Enabled", cfg, "enabled")
    if st.lastErr ~= "" then imgui.text("Last error: " .. st.lastErr) end
    imgui.text("Active moveset: " .. (cfg.enabled and cfg.scroll == 1 and "Rise" or "Wilds (unchanged game)"))
    box("LT + Y + B (sword sheathed) swaps between the Rise and the Wilds moveset", cfg, "swap_combo")
    box("Surge Slash Combo", cfg.scrolls[1], "surge")
    box("Rage Slash", cfg.scrolls[1], "rage")
    box("Hold Y + B on a Rising Slash for the Wilds offset charge", cfg, "offset_hold")
    box("Rage Slash charge starts later, as in Rise", cfg, "rage_rise_timing")
    if imgui.tree_node("Testing") then
        if imgui.button("Swap moveset now") then swap_moveset() end
        box("Online: show my moves to players who also have this mod", cfg, "online")
        if online.err then imgui.text("   stopped after an error: " .. online.err) end
        box("Y from standing or walking starts the Rage Slash charge (the True Charge in the Wilds moveset)", cfg, "rage_shortcut")
        box("Write a log file (for reporting problems)", cfg, "log")
        imgui.text("Status: " .. st.status)
        imgui.tree_pop()
    end
    imgui.tree_pop()
end)
