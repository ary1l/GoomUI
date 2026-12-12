--[[
* goomui ZoneLines: loads SQLCommit's ZoneLines addon (MIT, github.com/SQLCommit/zonelines) with goomui and opens its
* window from Settings > ZoneLines. The addon is not copied in: it keeps its own files, window (/zl) and settings, and
* its own build of gdifonts. Off until turned on (key zonelines_on in bar.lua); turning it off unloads the addon.
]]--

require('common');
local imgui = require('imgui');
local settings = require('settings');
local W     = require('modules/widgets');

local Z = { };
local bar_cfg = nil;
local asked = false;          -- loaded once per session when on (not again if you unload it yourself)
local seen, seen_at = false, -10;

local function cmd(c) AshitaCore:GetChatManager():QueueCommand(-1, c); end
local function installed()
    return ashita.fs.exists(('%saddons\\zonelines\\zonelines.lua'):fmt(AshitaCore:GetInstallPath()));
end
-- the addon is loaded (checked once a second)
function Z.loaded()
    local now = os.clock();
    if (now - seen_at >= 1) then
        seen_at = now;
        local ok, r = pcall(function () return AddonManager:IsLoaded('zonelines'); end);
        seen = ok and r == true;
    end
    return seen;
end

function Z.set_bar(b)
    bar_cfg = b;
    if (asked or b == nil or not b.zonelines_on) then return; end
    asked = true;
    seen_at = -10;
    if (installed() and not Z.loaded()) then cmd('/addon load zonelines'); end
end

function Z.page()
    W.section('ZoneLines', 'Zone exits, portals, ship times and more drawn in the world and on /map (SQLCommit\'s '
        .. 'ZoneLines addon). Its options are in its own window.');
    if (not installed()) then
        imgui.TextColored(W.accent(), 'ZoneLines is not installed: addons\\zonelines\\zonelines.lua was not found.');
        return;
    end
    local v = { bar_cfg ~= nil and bar_cfg.zonelines_on == true };
    if (imgui.Checkbox('Load ZoneLines with goomui##zl_on', v) and bar_cfg ~= nil) then
        bar_cfg.zonelines_on = v[1];
        settings.save('bar');
        seen_at = -10;
        if (v[1] and not Z.loaded()) then cmd('/addon load zonelines');
        elseif (not v[1] and Z.loaded()) then cmd('/addon unload zonelines'); end
    end
    W.hover('This character. Ticking loads it now and each time goomui loads; unticking unloads it. Remove '
        .. 'zonelines from your startup script if it is there.');
    imgui.SameLine();
    imgui.TextDisabled(Z.loaded() and 'Loaded' or 'Not loaded');
    if (Z.loaded()) then
        if (imgui.Button('Open its settings##zl_open')) then cmd('/zl'); end
        W.hover('ZoneLines\' own window (/zl): markers, effects, signs, ship times and the /map overlay.');
    end
end

return Z;
