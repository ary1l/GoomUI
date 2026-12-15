--[[
* MeebUI: runs a data file (hotbar.lua, an import, an index.lua) as Lua text only, in an empty sandbox.
* LuaJIT's loadstring / loadfile also take compiled bytecode, which can reach past setfenv: a file with byte 27
* (bytecode's first byte, never in these text files) is turned down before it is loaded.
--]]

local M = {};

-- The chunk for text, its environment set to env ({} when nil); nil and why when it is not plain Lua text.
function M.string(text, name, env)
    if (type(text) ~= 'string') then return nil, 'no text'; end
    if (text:find('\27', 1, true) ~= nil) then return nil, 'not a text file'; end
    local fn, err = loadstring(text, name);
    if (fn == nil) then return nil, err; end
    setfenv(fn, env or {});
    return fn;
end

-- The same for the file at path.
function M.file(path, env)
    local f = io.open(path, 'rb');
    if (f == nil) then return nil, 'no file'; end
    local text = f:read('*a');
    f:close();
    return M.string(text, '@' .. path, env);
end

return M;
