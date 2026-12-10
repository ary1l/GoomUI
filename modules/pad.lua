--[[
* goomui: controller input for the crossbar. Reads Ashita's xinput_button / dinput_button events (e.button, e.state,
* e.blocked: AshitaXI/example example.lua), turns them into named buttons and the six trigger combos, and blocks
* only what the crossbar uses (the game keeps everything else).
*
* Sources (tCrossBar, Thorny, MIT):
*   button ids, dpad POV angles, trigger offsets (16 with ashita.interface_version, else 32) .. resources/controllers/*.lua
*   combos 1-6, double tap / priority, tap timer 0.4 s, palette L2+L1 / R2+R1, blocking rules .. controller.lua
*   inventory passthrough (triggers go to the game in 'menu    inventor' / 'menu    bank    ') .. controller.lua
--]]

local ui = require('modules/ui');

local P = {};

-- Combo sets: 1 L2, 2 R2, 3 L2 then R2, 4 R2 then L2 (priority), 5 L2 double tap, 6 R2 double tap.
P.SET_NAMES = { 'L2', 'R2', 'L2 > R2', 'R2 > L2', 'L2 x2', 'R2 x2' };

------------------------------------------------------------
-- DEVICES: button id -> name. Macro order: dpad up, right, down, left, then face top, right, bottom, left.
------------------------------------------------------------
local POV = { [0] = 'Up', [4500] = 'UpRight', [9000] = 'Right', [13500] = 'DownRight', [18000] = 'Down',
    [22500] = 'DownLeft', [27000] = 'Left', [31500] = 'UpLeft' };

local toff = (ashita.interface_version ~= nil) and 16 or 32;

local DEVICES = {
    xbox = {
        name = 'Xbox (XInput)', x = true,
        buttons = { [0] = 'Dpad_Up', [1] = 'Dpad_Down', [2] = 'Dpad_Left', [3] = 'Dpad_Right', [4] = 'Menu', [5] = 'View',
            [6] = 'L3', [7] = 'R3', [8] = 'L1', [9] = 'R1', [12] = 'A', [13] = 'B', [14] = 'X', [15] = 'Y' },
        triggers = { [toff] = 'L2', [toff + 1] = 'R2' },
        macros = { 'Dpad_Up', 'Dpad_Right', 'Dpad_Down', 'Dpad_Left', 'Y', 'B', 'A', 'X' },
        face = { 'Y', 'B', 'A', 'X' }, cl = 'L2', cr = 'R2', pp = 'L1', pn = 'R1',
    },
    dualsense = {
        name = 'DualSense / DirectInput', d = true, pov = 32,
        buttons = { [48] = 'Square', [49] = 'Cross', [50] = 'Circle', [51] = 'Triangle', [52] = 'L1', [53] = 'R1',
            [56] = 'Create', [57] = 'Options', [58] = 'L3', [59] = 'R3', [60] = 'Playstation', [61] = 'Touchpad', [62] = 'Microphone' },
        -- L2 / R2: pressed bit (54 / 55) or any analog intensity (12 / 16)
        dtrig = { [54] = 'L2', [55] = 'R2' }, atrig = { [12] = 'L2', [16] = 'R2' },
        macros = { 'Dpad_Up', 'Dpad_Right', 'Dpad_Down', 'Dpad_Left', 'Triangle', 'Circle', 'Cross', 'Square' },
        face = { 'Tri', 'Cir', 'Crs', 'Sq' }, cl = 'L2', cr = 'R2', pp = 'L1', pn = 'R1',
    },
    switchpro = {
        name = 'Switch Pro', d = true, pov = 32,
        buttons = { [48] = 'B', [49] = 'A', [50] = 'Y', [51] = 'X', [52] = 'L', [53] = 'R', [54] = 'ZL', [55] = 'ZR',
            [56] = 'Minus', [57] = 'Plus', [58] = 'LStick_Button', [59] = 'RStick_Button', [60] = 'Home', [61] = 'Capture' },
        macros = { 'Dpad_Up', 'Dpad_Right', 'Dpad_Down', 'Dpad_Left', 'X', 'A', 'B', 'Y' },
        face = { 'X', 'A', 'B', 'Y' }, cl = 'ZL', cr = 'ZR', pp = 'L', pn = 'R',
    },
    stadia = {
        name = 'Stadia', d = true, pov = 32,
        buttons = { [48] = 'A', [49] = 'B', [50] = 'X', [51] = 'Y', [52] = 'L1', [53] = 'R1', [54] = 'L3', [55] = 'R3',
            [56] = 'Options', [57] = 'Menu', [58] = 'Stadia', [59] = 'R2', [60] = 'L2', [61] = 'Assistant', [62] = 'Capture' },
        macros = { 'Dpad_Up', 'Dpad_Right', 'Dpad_Down', 'Dpad_Left', 'Y', 'B', 'A', 'X' },
        face = { 'Y', 'B', 'A', 'X' }, cl = 'L2', cr = 'R2', pp = 'L1', pn = 'R1',
    },
};
P.DEVICES = DEVICES;
P.ORDER = { 'xbox', 'dualsense', 'switchpro', 'stadia' };

------------------------------------------------------------
-- STATE
------------------------------------------------------------
local cfg = nil;          -- { device, dbl_tap, priority, tap, inv_pass } from the crossbar's settings
local on_macro = nil;     -- fn(set, i)
local on_pal = nil;       -- fn(dir)   -1 prev, 1 next
local held = {};          -- name -> { down, blocking }
local dpad = 'Idle';
local trig = { L2 = { a = 0, p = false }, R2 = { a = 0, p = false } };   -- dualsense: analog + pressed bit
local C = { mode = 0, left = false, right = false, ltap = 0, rtap = 0 };
local pressed_at = {};    -- i -> os.clock() of the last macro press (for the slot flash)

function P.mode() return C.mode; end
function P.device() return DEVICES[cfg and cfg.device or 'xbox'] or DEVICES.xbox; end

local INV = { ['menu    inventor'] = true, ['menu    bank    '] = true };

-- one button changed; true = the game must not see it
local function trigger(name, down)
    local dev = P.device();
    if (cfg.inv_pass ~= false and (name == dev.cl or name == dev.cr) and INV[ui.menu()]) then return false; end
    local now = os.clock();
    if (name == dev.cl) then
        if (down) then
            if (not C.right) then
                C.mode = (cfg.dbl_tap and now < C.ltap) and 5 or 1;
            else
                C.mode = cfg.priority and 4 or 3;
            end
            C.left, C.ltap = true, now + (cfg.tap or 0.4);
        else
            C.mode = C.right and 2 or 0;
            C.left = false;
        end
        return true;
    elseif (name == dev.cr) then
        if (down) then
            if (not C.left) then
                C.mode = (cfg.dbl_tap and now < C.rtap) and 6 or 2;
            else
                C.mode = 3;
            end
            C.right, C.rtap = true, now + (cfg.tap or 0.4);
        else
            C.mode = C.left and 1 or 0;
            C.right = false;
        end
        return true;
    end
    if (name == dev.pp or name == dev.pn) then
        if (down and on_pal ~= nil) then
            if (name == dev.pp and C.mode == 1) then on_pal(-1); end
            if (name == dev.pn and C.mode == 2) then on_pal(1); end
        end
        if (C.mode ~= 0) then return true; end
    end
    if (C.mode ~= 0 and down) then
        for i, m in ipairs(dev.macros) do
            if (m == name) then
                if (on_macro ~= nil) then on_macro(C.mode, i); end
                return true;
            end
        end
    end
    return false;
end

-- press / release with tCrossBar's rule: a release is blocked when its press was
local function button(name, down)
    local h = held[name];
    if (h == nil) then h = { down = false, blocking = false }; held[name] = h; end
    if (not down) then
        if (h.down) then
            trigger(name, false);
            local b = h.blocking;
            h.down, h.blocking = false, false;
            return b;
        end
        return false;
    end
    if (not h.down) then
        h.down = true;
        h.blocking = trigger(name, true) == true;
    end
    return h.blocking;
end

local function pov(v)
    local s = POV[v] or 'Idle';
    if (s == dpad) then return held['Dpad_' .. s] ~= nil and held['Dpad_' .. s].blocking or false; end
    local b = false;
    if (dpad ~= 'Idle') then b = button('Dpad_' .. dpad, false); end
    if (s ~= 'Idle') then b = button('Dpad_' .. s, true); end
    dpad = s;
    return b;
end

local function handle(e, xin)
    if (cfg == nil or not cfg.on) then return; end
    local dev = P.device();
    if ((xin and not dev.x) or (not xin and not dev.d)) then return; end
    local id, st = e.button, e.state;
    local b = false;
    if (dev.x) then
        local n = dev.buttons[id];
        if (n ~= nil) then b = button(n, st == 1);
        elseif (dev.triggers[id] ~= nil) then b = button(dev.triggers[id], st > 0); end
    else
        if (id == dev.pov) then b = pov(st);
        elseif (dev.dtrig ~= nil and dev.dtrig[id] ~= nil) then
            local t = trig[dev.dtrig[id]];
            t.p = (st == 128);
            b = button(dev.dtrig[id], t.p or t.a > 0);
        elseif (dev.atrig ~= nil and dev.atrig[id] ~= nil) then
            local t = trig[dev.atrig[id]];
            t.a = st or 0;
            b = button(dev.atrig[id], t.p or t.a > 0);
        elseif (dev.buttons[id] ~= nil) then
            b = button(dev.buttons[id], st == 128);
        end
    end
    if (b) then e.blocked = true; end
end

-- cfg: the crossbar bar's table (read live); macro(set, i), pal(dir)
function P.set(c, macro, pal)
    cfg, on_macro, on_pal = c, macro, pal;
    if (c == nil) then C.mode, C.left, C.right = 0, false, false; held = {}; dpad = 'Idle'; end
end

ashita.events.register('xinput_button', 'goomui_pad_x', function (e) handle(e, true); end);
ashita.events.register('dinput_button', 'goomui_pad_d', function (e) handle(e, false); end);

return P;
