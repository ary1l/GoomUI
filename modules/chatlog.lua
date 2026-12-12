--[[
* goomui chat log: SimpleLog (Battlemod by Byrth, ported to Ashita by Spike2D, MIT: modules/chatlog/LICENSE), sped up,
* inside goomui. Off until turned on (Settings > Chat log); /slog (/simplelog) opens its own settings window.
*
*   files ........ modules/chatlog/ (SimpleLog's lib/, configuration / filters / colors defaults), loaded on first use
*   globals ...... SimpleLog's code runs in its own environment table (E, falling back to _G): its many globals
*                  (gStatus, gProfileFilter, get_spell ...) stay out of _G
*   settings ..... config/addons/goomui/<Name>_<id>/chatlog/ (goomui's Copy settings carries them); the first time,
*                  the character's old config/addons/simplelog/<Name>_<id>/ files are copied in
*   events ....... registered on start, unregistered on stop; each call guarded (an error is printed once, the
*                  rest of goomui goes on)
*
* Not done here (SimpleLog does it on Ashita 4.3+): addon_feature.use_packet_chunks, as it would change how goomui's
* own packet events arrive.
]]--

require('common');
local chat = require('chat');

local M = { };
local GOOM = addon.name;
local DIR = ('%s\\modules\\chatlog\\'):fmt(addon.path);
local E = nil;      -- SimpleLog's environment, made on first start
local on = false;
local warned = { };

local function make_env()
    local env = { };
    for k, v in pairs(_G) do rawset(env, k, v); end   -- builtins at hand (no metatable hop); later ones via __index
    setmetatable(env, { __index = _G });
    env.addon = { name = 'simplelog', author = 'Created by Byrth, Ported by Spiken', version = '0.1.3',
        desc = 'Combat log Parser', link = 'https://github.com/Spike2D/SimpleLog', path = addon.path,
        instance = addon.instance };
    env.SL_DIR = DIR;
    env.SL_FOLDER = function (name, id)
        return ('%sconfig\\addons\\%s\\%s_%u\\chatlog\\'):fmt(AshitaCore:GetInstallPath(), GOOM, name, id);
    end
    local loaded = { };
    -- SimpleLog's own files (lib\..., configuration) from modules/chatlog, in this environment; anything else as usual
    env.require = function (name)
        local r = loaded[name];
        if (r ~= nil) then return r; end
        local path = DIR .. name .. '.lua';
        if (not ashita.fs.exists(path)) then return require(name); end
        local fn, err = loadfile(path);
        if (fn == nil) then error(err, 2); end
        setfenv(fn, env);
        r = fn();
        if (r == nil) then r = true; end
        loaded[name] = r;
        return r;
    end
    return env;
end

-- SimpleLog's simplelog.lua, minus its event registrations (start / stop below)
local function boot(env)
    local req = env.require;
    req('lib\\constants');
    env.chat = require('chat');
    env.UTF8toSJIS = req('lib\\shift_jis');
    env.res_actmsg = req('lib\\res\\action_messages');
    -- the 1.4 MB grammar table loads on first use (non-simplify item messages)
    env.res_igramm = setmetatable({ }, { __index = function (t, k)
        local data = req('lib\\res\\items_grammar');
        setmetatable(t, { __index = data });
        return data[k];
    end });
    env.res_skills = req('lib\\res\\skills');
    env.gDefaultSettings = req('configuration');
    env.gStatus = req('lib\\profilehandler');
    env.gFuncs = req('lib\\functions');
    env.gFileTools = req('lib\\filetools');
    env.gCommandHandlers = req('lib\\commandhandlers');
    env.gTextHandlers = req('lib\\texthandlers');
    env.gPacketHandlers = req('lib\\packethandlers');
    env.gActionHandlers = req('lib\\actionhandlers');
    env.gConfig = req('lib\\ui');
    env.gProfileSettings = nil;
    env.gProfileFilter = nil;
    env.gProfileColor = nil;
end

local function guarded(name, fn)
    return function (e)
        local ok, err = pcall(fn, e);
        if (not ok and not warned[name]) then
            warned[name] = true;
            print(chat.header(GOOM):append(chat.error(('Chat log (%s): %s'):fmt(name, tostring(err)))));
        end
    end
end

local EVENTS = {
    { 'text_in', 'goomui_chatlog_text', function (e) E.gTextHandlers.HandleIncomingText(e); end },
    { 'packet_in', 'goomui_chatlog_pin', function (e) E.gPacketHandlers.HandleIncomingPacket(e); end },
    { 'packet_out', 'goomui_chatlog_pout', function (e) E.gPacketHandlers.HandleOutgoingPacket(e); end },
    { 'command', 'goomui_chatlog_cmd', function (e) E.gCommandHandlers.HandleCommand(e); end },
    { 'd3d_present', 'goomui_chatlog_ui', function ()
        E.gConfig.render_config(E.gConfig.state.toggle_menu);
        E.gConfig.toggle_menu(0);
    end },
};

function M.start()
    if (on) then return true; end
    if (E == nil) then
        local env = make_env();
        local ok, err = pcall(boot, env);
        if (not ok) then
            print(chat.header(GOOM):append(chat.error('Chat log did not load: ' .. tostring(err))));
            return false;
        end
        E = env;
    end
    for _, ev in ipairs(EVENTS) do ashita.events.register(ev[1], ev[2], guarded(ev[1], ev[3])); end
    on = true;
    guarded('load', function () E.gStatus.Init(); end)();   -- (goomui is loaded already: its 'load' has passed)
    return true;
end

function M.stop()
    if (not on) then return; end
    for _, ev in ipairs(EVENTS) do ashita.events.unregister(ev[1], ev[2]); end
    on = false;
end

function M.running() return on; end

-- after goomui's Copy settings put new files in this character's chatlog folder
function M.reload()
    if (on and E ~= nil) then guarded('reload', function () E.gStatus.AutoLoadProfile(); end)(); end
end

-- SimpleLog's own settings window (/slog)
function M.open_window()
    if (on and E ~= nil) then AshitaCore:GetChatManager():QueueCommand(-1, '/slog'); end
end

return M;
