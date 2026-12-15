--[[
* Undo / redo for the settings window: each settings.save of a tracked file ('bar', 'ring', 'aaev', 'minimap') that
* changed something is one step (the last 30). Undo puts the file's table back as it was before that step, in place
* (modules keep their reference), runs the file's adopt function (meebui.lua) and saves it.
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
local saved_at = nil;           -- os.time() of the last save of any settings file this session (header's "Saved")

-- a settings file was written (here, or the hotbars' own file)
function U.mark() saved_at = os.time(); end
-- seconds since the last save, nil when nothing was saved this session
function U.saved_ago() return saved_at and (os.time() - saved_at); end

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

-- meebui.lua: get = alias -> function returning its live table, on = alias -> adopt function
function U.init(get, on)
    live, adopt = get, on;
    settings.save = function (alias, ...)
        saved_at = os.time();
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

-- What the next undo (which = 'undo') or redo would change, for the button's hover: "panel alpha 0.4 -> 0.55",
-- up to 3 settings (top-level keys, '_' read as spaces), then how many more. nil when there is nothing.
local function show(v)
    if (type(v) == 'boolean') then return v and 'on' or 'off'; end
    if (type(v) == 'number') then
        if (v == math.floor(v)) then return tostring(v); end
        return (('%.2f'):format(v):gsub('0+$', ''));
    end
    if (v == nil) then return 'unset'; end
    return tostring(v);
end
local said = setmetatable({}, { __mode = 'k' }); -- step -> { undo text, redo text } (worked out once)
function U.describe(which)
    local list = (which == 'redo') and redo or undo;
    local s = list[#list];
    if (s == nil) then return nil; end
    local c = said[s];
    if (c == nil) then c = {}; said[s] = c; end
    if (c[which] ~= nil) then return c[which], #list; end
    local from, to = s[2], s[3];
    local keys, seen = {}, {};
    for _, t in ipairs({ from, to }) do
        for k in pairs(t) do
            if (not seen[k] and not same(from[k], to[k])) then seen[k] = true; keys[#keys + 1] = k; end
        end
    end
    table.sort(keys, function (x, y) return tostring(x) < tostring(y); end);
    local lines = {};
    for i = 1, math.min(3, #keys) do
        local k = keys[i];
        local name = (tostring(k):gsub('_', ' '));
        local a, b = from[k], to[k];
        if (type(a) == 'table' or type(b) == 'table') then
            lines[#lines + 1] = name .. ' (a list)';
        else
            if (which == 'undo') then a, b = b, a; end -- undo goes from the after value back to the before
            lines[#lines + 1] = ('%s: %s -> %s'):format(name, show(a), show(b));
        end
    end
    if (#keys > 3) then lines[#lines + 1] = ('and %d more'):format(#keys - 3); end
    if (#lines == 0) then lines[1] = 'a change'; end
    c[which] = table.concat(lines, '\n');
    return c[which], #list;
end

U.copy = copy; -- (deep copy keeping metatables: gui.lua's resets use it too)
return U;
