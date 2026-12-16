--[[
* MeebUI: which target pick is up, for the target bar's mode frames (bar.lua MODE_FRAME, off by default:
* /meebui modeframes). meeb Commands' Switch Target row arms it (M.arm); while the game's arrow from that pick is up,
* M.active() is true and the sub-target panel takes the Switch Target frame colour (dev 12-16: meeb's own sub-target
* panel, told apart per mode by colour, not a separate panel). Read only: the game's arrow, keys and packet switch.
*
* Sources:
*   arrow ......... Ashita v4 ITarget (plugins/sdk/Ashita.h): GetIsSubTargetActive. Ashita addons/libs/ffxi/
*                   targets.lua get_st / get_t: while sub-targeting, slot 0 is the arrow's pick, slot 1 the held target.
*   enemies ....... the arrow cycles enemies only in this mode (dev 12-16).
* Untested in game.
--]]

local settings = require('settings');

local M = {};

local cfg = nil;
local armed_at, opened = nil, false;
local ARM_WAIT = 1.5;     -- seconds the game's arrow may take to open after the row is picked

local function arrow_up()
    local ok, a = pcall(function () return AshitaCore:GetMemoryManager():GetTarget():GetIsSubTargetActive(); end);
    return ok and a ~= 0;
end

-- meeb Commands' Switch Target row was picked
function M.arm() armed_at, opened = os.clock(), false; end

-- each frame (meebui.lua d3d_present): opened, closed, or never opened
function M.update()
    if (armed_at == nil) then return; end
    if (arrow_up()) then opened = true; return; end
    if (opened) then armed_at = nil; return; end                         -- the arrow closed: done
    if (os.clock() - armed_at > ARM_WAIT) then                           -- it never opened
        if (cfg ~= nil and cfg.mode_frames == true) then
            print('meeb Switch Target: the game\'s target arrow did not open; use the game\'s menu and tell the dev.');
        end
        armed_at = nil;
    end
end

-- the arrow up now is the Switch Target pick
function M.active() return armed_at ~= nil and opened and arrow_up(); end

function M.set_cfg(t) cfg = t; end

function M.command()
    if (cfg == nil) then return nil; end
    cfg.mode_frames = (cfg.mode_frames ~= true);
    pcall(settings.save, 'bar');
    return ('Target bar mode frames %s.'):format(cfg.mode_frames and 'on' or 'off');
end

return M;
