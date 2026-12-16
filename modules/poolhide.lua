--[[
* MeebUI: hide the game's own treasure pool window while MeebUI's shows (alpha builds only, off by default,
* /meebui poolhide).
*
* Sources:
*   window id ..... 'loot    ' (Treasure Pool), from the client's own menu table as XIUI+ lists it (Team-XIUI/XIUIplus,
*                   GPL-3.0: src/shared/native_menu_windows.hpp; 'lnowin  ' results and 'lootope ' lot/pass actions
*                   are left alone). Not read in game yet: /meebui cmd probe with the pool open shows the id.
*   hiding ........ modules/ui.lua game_windows_vis (the +0x69 / +0x6A bytes, as meeb Commands). Unknown whether the
*                   game honours them for this window (its main menu doesn't); if it still shows, say so.
*   Network box ... also here (dev 12-16: "look into removing/restyling that network indicator"), its own switch
*                   (net_hide_native, /meebui nethide): the top-right box (arrows, %, S send / R receive per bg-wiki
*                   Draft:Network). Id 'netstat ' is in the stock ROM/119/51.DAT menu list and in XIUI+'s HUD list
*                   (modules/menulift.lua SKIP); 'netbar  ' and 'netmeter' sit beside it in 51.DAT and are hidden too in
*                   case the box is one of them (unverified which). Restyling waits on finding where its numbers live.
* Untested in game.
--]]

require('common');
local settings = require('settings');
local U = require('modules/ui');

local M = {};
local WANT = { ['loot    '] = true };
local cfg = nil;
local hid = false;
local last = 0;
local NET = { ['netstat '] = true, ['netbar  '] = true, ['netmeter'] = true };
local nhid, nlast = false, 0;

local function net()
    if (cfg.net_hide_native ~= true) then
        if (nhid) then pcall(U.game_windows_vis, NET, 1); nhid = false; end
        return;
    end
    local ok, n = pcall(U.game_windows_vis, NET, 0);
    if (ok and n > 0) then nhid = true; end
end

function M.render()
    if (cfg == nil) then return; end
    if (os.clock() - nlast >= 0.1) then nlast = os.clock(); net(); end
    if (cfg.pool_hide_native ~= true or cfg.show_pool == false) then   -- MeebUI's pool off: the game's shows
        if (hid) then pcall(U.game_windows_vis, WANT, 1); hid = false; end
        return;
    end
    local now = os.clock();
    if (now - last < 0.1) then return; end
    last = now;
    local ok, n = pcall(U.game_windows_vis, WANT, 0);
    if (ok and n > 0) then hid = true; end
end

function M.restore()
    if (hid) then pcall(U.game_windows_vis, WANT, 1); hid = false; end
    if (nhid) then pcall(U.game_windows_vis, NET, 1); nhid = false; end
end
function M.set_cfg(t) cfg = t; end

function M.command()
    if (cfg == nil) then return nil; end
    cfg.pool_hide_native = (cfg.pool_hide_native ~= true);
    if (not cfg.pool_hide_native) then M.restore(); end
    pcall(settings.save, 'bar');
    return 'Game\'s treasure pool window ' .. (cfg.pool_hide_native and 'hidden while MeebUI\'s shows.' or 'shown again.');
end

function M.net_command()
    if (cfg == nil) then return nil; end
    cfg.net_hide_native = (cfg.net_hide_native ~= true);
    if (not cfg.net_hide_native and nhid) then pcall(U.game_windows_vis, NET, 1); nhid = false; end
    pcall(settings.save, 'bar');
    return 'Game\'s Network box ' .. (cfg.net_hide_native and 'hidden.' or 'shown again.');
end

return M;
