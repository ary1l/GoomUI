--[[
* MeebUI - meeb's own target pick for enemy-only actions from meeb Commands / meeb Magic list.
* Why: no sub-target tag keeps the game's arrow on monsters. <stnpc> and <st> both let it reach the Home Point,
* NPCs and party members (dev 12-17 on 0.99.9.1476: "(Barbed Crescent) Home Point #1", "(Delta Thrust) Muunch").
* The game's own menu passes the spell's targets to its arrow, which an addon can't do, so meeb picks instead:
*   first pick: the held target if it's a monster, else the nearest one; the game's target moves to it
*               (Ashita sdk ITarget::SetTarget(index, force)), and the target bar names the action
*   Tab / Shift+Tab (meeb Commands; the game's Switch Target keys): the next / previous monster, in the order taken
*   when the pick opened (nearest first); Enter (or the same row again): sent with <t>; Escape, another action or 20 s:
*   dropped. A click pick (Magic list) still drops when the menu closes.
* From meeb Commands the game's menu is closed as the pick opens, as the game closes its own when its arrow comes up
* (dev 12-17 on 1493: "arrow doesnt move camera": the hidden game menu still had focus and took the arrows). It is
* closed with Escape set in the keyboard state the game reads (key_state data_raw, as modules/menukeys.lua clears
* keys there), one press a frame apart until no menu has focus; then Tab, Enter and Escape are taken here, through
* their release, and the arrows and numpad stay the game's (camera, moving).
* Monster: entity SpawnFlags 0x10, HP above 0, drawn (render flags 0x200, not 0x4000; as modules/minimap.lua), within
* 30 yalms (GetDistance is squared). Enemy-only: Targets has 0x20 Enemy and none of 0x01-0x10 (Ashita TargetFlags).
]]--

local M = {};
local bit = require('bit');
local mm = AshitaCore:GetMemoryManager();
local armed = nil;   -- { kind, name, cmd, idx, t, keys, order, shut }
local U = require('modules/ui');

function M.enemy_only(res)
    local t = res and res.Targets or 0;
    return bit.band(t, 0x20) ~= 0 and bit.band(t, 0x1F) == 0;
end

local function bar() local ok, b = pcall(require, 'modules/bar'); return (ok and type(b) == 'table') and b or nil; end
local function bar_note()
    local b = bar();
    -- with how to move on (dev 12-17: the arrows were never found): arrows in meeb Commands, a click elsewhere
    local nm = armed and (armed.name .. (armed.keys and '' or ', click again: cast')) or nil;   -- (dev 12-17: "remove the tab")
    if (b ~= nil and b.set_pick_name ~= nil) then pcall(b.set_pick_name, nm); end
end

local function mobs()
    local ent = mm:GetEntity();
    local out = {};
    for i = 1, 0x3FF do
        local sf = ent:GetSpawnFlags(i) or 0;
        if (bit.band(sf, 0x10) ~= 0 and (ent:GetHPPercent(i) or 0) > 0) then
            local rf = ent:GetRenderFlags0(i) or 0;
            local d = ent:GetDistance(i) or 9999;
            if (bit.band(rf, 0x200) ~= 0 and bit.band(rf, 0x4000) == 0 and d <= 900) then
                out[#out + 1] = { i = i, d = d };
            end
        end
    end
    table.sort(out, function (a, b) return a.d < b.d; end);
    return out;
end

local function aim(idx)
    armed.idx = idx;
    pcall(function () mm:GetTarget():SetTarget(idx, false); end);
end

function M.cancel()
    if (armed == nil) then return; end
    armed = nil;
    bar_note();
end

function M.armed() return armed; end

-- true: armed or sent (the caller sends nothing). false: no monster in range (said in chat).
function M.try(kind, cmd, name, on_send, keys)   -- keys: the caller steps with arrows (meeb Commands)
    if (armed ~= nil and armed.kind == kind and armed.name == name) then return M.fire(); end
    local list = mobs();
    if (#list == 0) then
        M.cancel();
        print(('meeb Commands: no monster in range for %s.'):format(name));
        return true;
    end
    local held = 0;
    pcall(function () held = mm:GetTarget():GetTargetIndex(0) or 0; end);
    local pick = list[1].i;
    for _, m in ipairs(list) do if (m.i == held) then pick = held; end end
    local order = {};
    for n, m in ipairs(list) do order[n] = m.i; end
    armed = { kind = kind, name = name, cmd = cmd, t = os.clock(), on_send = on_send, keys = keys, order = order, shut = keys and 8 or 0 };
    aim(pick);
    bar_note();
    return true;
end

-- d = 1 next (farther), -1 previous
function M.step(d)
    if (armed == nil) then return; end
    local list = mobs();
    if (#list == 0) then return; end
    -- a steady order (dev 12-17: "more difficult than it should have been to move the cursor to another mob"): the
    -- nearest-first order taken when the pick opened, not sorted again each step (moving monsters swapped places in
    -- it, so a step could land back on the same two). Gone ones drop out, new ones join at the end, nearest first.
    local live = {};
    for _, m in ipairs(list) do live[m.i] = true; end
    local order, seen = {}, {};
    for _, i in ipairs(armed.order or {}) do
        if (live[i]) then order[#order + 1] = i; seen[i] = true; end
    end
    for _, m in ipairs(list) do if (not seen[m.i]) then order[#order + 1] = m.i; end end
    armed.order = order;
    local at = 0;
    for n, i in ipairs(order) do if (i == armed.idx) then at = n; end end
    if (at == 0) then at = (d > 0) and 0 or 1; end
    at = ((at - 1 + d) % #order) + 1;
    armed.t = os.clock();
    aim(order[at]);
end

function M.fire()
    local a = armed;
    if (a == nil) then return false; end
    M.cancel();
    if (a.on_send ~= nil) then pcall(a.on_send); end
    AshitaCore:GetChatManager():QueueCommand(-1, ('%s "%s" <t>'):format(a.cmd, a.name));
    return true;
end

function M.tick()
    if (armed ~= nil and os.clock() - armed.t >= 20) then M.cancel(); end
end

-- No game menu has focus (meeb Commands' pick, once the game's menu is shut).
local function no_menu()
    local ok, n = pcall(U.menu);
    return ok and (n == nil or n == '' or n == 'menu    inline  ');
end

local ffi = require('ffi');
local owned = {};   -- DIK code -> true: kept from the game until let go
local esc = 0;      -- frames: >0 Escape is pressed in the state array this frame
ashita.events.register('key_state', 'goomui_mobpick_state', function (e)
    if (e.data_raw == nil) then return; end
    local k = ffi.cast('uint8_t*', e.data_raw);
    for code in pairs(owned) do
        if (k[code] == 0) then owned[code] = nil; else k[code] = 0; end
    end
    local a = armed;
    if (a == nil or not a.keys) then esc = 0; return; end
    if (a.shut > 0 and not no_menu()) then
        -- one Escape press every other frame (down, then up), so each counts as a press
        if (esc == 0) then k[0x01] = 0x80; esc = 1; a.shut = a.shut - 1; else esc = 0; end
        return;
    end
    a.shut = 0;
    for _, code in ipairs({ 0x0F, 0x1C, 0x9C, 0x01 }) do
        if (k[code] ~= 0) then k[code] = 0; owned[code] = true; end
    end
end);

local shift = false;
ashita.events.register('key_data', 'goomui_mobpick_keys', require('modules/report').wrap('Monster pick keys', function (e)
    if (e.key == 0x2A or e.key == 0x36) then shift = e.down == true; return; end
    if (e.key ~= 0x0F and e.key ~= 0x1C and e.key ~= 0x9C and e.key ~= 0x01) then return; end
    if (not e.down) then if (owned[e.key]) then e.blocked = true; end return; end
    local a = armed;
    if (a == nil or not a.keys or a.shut > 0 or not no_menu()) then return; end   -- (with a menu up, meeb Commands has them)
    owned[e.key] = true; e.blocked = true;
    if (e.key == 0x0F) then M.step(shift and -1 or 1);
    elseif (e.key == 0x01) then M.cancel();
    else M.fire(); end
end));

return M;
