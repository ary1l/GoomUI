--[[
* Undo / redo for the settings window: each settings.save of a tracked file ('bar', 'ring', 'aaev', 'minimap') that
* changed something is one step (the last 30). Undo puts the file's table back as it was before that step, in place
* (modules keep their reference), runs the file's adopt function (goomui.lua) and saves it.
* A file loaded again (character switch, reload, copy from another character): its steps are dropped.
]]--

local settings = require('settings');

local U = {};
local MAX = 30;

local live, adopt = {}, {};     -- alias -> function returning the live table; alias -> adopt(table)
local shadow = {};              -- alias -> copy of the table as last saved
local undo, redo = {}, {};      -- { alias, before, after }
local applying = false;
local save = settings.save;

local function copy(v)
    if (type(v) ~= 'table') then return v; end
    local t = {};
    for k, x in pairs(v) do t[k] = copy(x); end
    return setmetatable(t, getmetatable(v));
end

local function same(a, b)
    if (type(a) ~= 'table' or type(b) ~= 'table') then return a == b; end
    for k, v in pairs(a) do if (not same(v, b[k])) then return false; end end
    for k in pairs(b) do if (a[k] == nil) then return false; end end
    return true;
end

-- drop this alias's steps (its table was loaded again)
local function drop(alias)
    for _, list in ipairs({ undo, redo }) do
        for i = #list, 1, -1 do if (list[i][1] == alias) then table.remove(list, i); end end
    end
end

local function record(alias)
    local t = live[alias] and live[alias]();
    if (t == nil) then return; end
    local now = copy(t);
    if (shadow[alias] ~= nil and not same(now, shadow[alias])) then
        undo[#undo + 1] = { alias, shadow[alias], now };
        if (#undo > MAX) then table.remove(undo, 1); end
        redo = {};
    end
    shadow[alias] = now;
end

-- goomui.lua: get = alias -> function returning its live table, on = alias -> adopt function
function U.init(get, on)
    live, adopt = get, on;
    settings.save = function (alias, ...)
        if (not applying and alias ~= nil and live[alias] ~= nil) then
            local ok = save(alias, ...);
            record(alias);
            return ok;
        end
        return save(alias, ...);
    end
end

-- a tracked table was (re)loaded: its saved state is the base, its old steps go
function U.base(alias, t)
    if (applying) then return; end
    drop(alias);
    shadow[alias] = copy(t);
end

local function apply(alias, state)
    local t = live[alias] and live[alias]();
    if (t == nil) then return; end
    for k in pairs(t) do t[k] = nil; end
    for k, v in pairs(state) do t[k] = copy(v); end
    applying = true;
    pcall(adopt[alias], t);
    pcall(save, alias);
    applying = false;
    shadow[alias] = copy(t);
end

function U.can_undo() return #undo > 0; end
function U.can_redo() return #redo > 0; end

function U.undo()
    local s = table.remove(undo);
    if (s == nil) then return; end
    apply(s[1], s[2]);
    redo[#redo + 1] = s;
end

function U.redo()
    local s = table.remove(redo);
    if (s == nil) then return; end
    apply(s[1], s[3]);
    undo[#undo + 1] = s;
end

U.copy = copy; -- (deep copy keeping metatables: gui.lua's resets use it too)
return U;
