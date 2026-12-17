--[[
* MeebUI - self-only actions picked from meeb Commands / meeb Magic list wait for a second Enter (or click), as the
* game's own menu does (aryl 12-17: Enter picks the spell, the arrow shows on you, Enter again casts). The game skips
* its arrow for a self-only action sent with a <st..> tag (aryl in game 12-17: <stpt> cast at once), so meeb keeps the
* pick itself: first use arms it, the same action again sends it with <me>; any other key, another action, the menu
* closing or 20 s drops it.
* Target bar: modules/bar.lua set_self_pick shows you as the pick with the armed action's name, target held or not
* (dev 12-17: the earlier set_st_pending way needed the game's leftover sub-target flags and stopped after a few casts).
* Self only: spell / ability Targets flags == 0x01 (Ashita sdk ffxi/enums.h TargetFlags Self).
]]--

local M = {};
local mm = AshitaCore:GetMemoryManager();
local armed = nil;   -- { kind, name, id, t }

local function bar() local ok, b = pcall(require, 'modules/bar'); return (ok and type(b) == 'table') and b or nil; end

function M.self_only(res)
    local t = res and res.Targets or 0;
    return bit.band(t, 0x01) ~= 0 and bit.band(t, 0xFE) == 0;
end

local function bar_note()
    local b = bar();
    if (b == nil or b.set_self_pick == nil) then return; end
    pcall(b.set_self_pick, armed and armed.name or nil);   -- the bar shows you as the pick, with the action's name
end

function M.cancel()
    if (armed == nil) then return; end
    armed = nil;
    bar_note();
end

-- true: send it now. false: armed (first pick), wait for the same action again.
function M.try(kind, res, name)
    if (armed ~= nil and armed.kind == kind and armed.name == name and os.clock() - armed.t < 20) then
        M.cancel();
        return true;
    end
    armed = { kind = kind, name = name, id = (kind == 'ma') and res.Index or res.Id, t = os.clock() };
    bar_note();
    return false;
end

function M.armed() return armed; end

-- every frame (modules/cmdmenu.lua render): keeps the bar's name up, drops a stale pick
function M.tick()
    if (armed == nil) then return; end
    if (os.clock() - armed.t >= 20) then M.cancel(); return; end
end

return M;
