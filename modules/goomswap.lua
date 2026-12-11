--[[
* goomui: a character's GoomSwap modes, when GoomSwap runs there. Nothing here is needed: without GoomSwap (no file,
* or a stale one) read() returns nil and goomui works as it does alone.
*
* GoomSwap's HUD file, config/addons/luashitacast/goomswap/hud/<Name>.txt (older GoomSwap: luashitacast/hud/) (gchud.lua write_state), is rewritten by every box
* running it when a mode changes and at least every 3 s. Tab-separated: name, job, toggles, cycles, os.time() stamp;
* 'Key=value' pairs, comma-separated; a value starting with '~' is still at its load default. Older than 15 s
* (GoomSwap's own STALE) counts as gone.
--]]

local M = {};

local STALE = 15;
local cache = {}; -- name -> { at = next read (os.clock), v = last result or false }

local function pairs_of(s, val, dflt)
    for k, v in s:gmatch('([^,=]+)=([^,]*)') do
        local d = (v:sub(1, 1) == '~');
        val[k], dflt[k] = d and v:sub(2) or v, d;
    end
end

-- { tog = { key -> value }, togd = { key -> at load default }, cyc = ..., cycd = ... } or nil.
-- Read from disk at most once a second per name.
function M.read(name)
    if (name == nil or name == '') then return nil; end
    local now = os.clock();
    local c = cache[name];
    if (c ~= nil and now < c.at) then return c.v or nil; end
    c = c or {};
    cache[name] = c;
    c.at, c.v = now + 1, false;
    local lac = AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\';
    local f = io.open(('%sgoomswap\\hud\\%s.txt'):format(lac, name), 'r') or io.open(('%shud\\%s.txt'):format(lac, name), 'r');
    if (f == nil) then return nil; end
    local line = f:read('*l') or '';
    f:close();
    local who, _, tog, cyc, stamp = line:match('^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t(%d+)');
    if (who == nil or who:lower() ~= name:lower() or os.time() - tonumber(stamp) > STALE) then return nil; end
    local v = { tog = {}, togd = {}, cyc = {}, cycd = {} };
    pairs_of(tog, v.tog, v.togd);
    pairs_of(cyc, v.cyc, v.cycd);
    c.v = v;
    return v;
end

return M;
