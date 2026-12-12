--[[
* goomui: the game's own chat colours, read from the client (FFXiMain.dll), so the battle log's colour page can show
* each colour as it really is. Same tables and patterns as XIUI+ (src/shared/native_chat_palette.cpp):
*   colours: { index u32, colour u32 } pairs (the first of an index counts), then 0-16 from a fixed table;
*   modes:   { mode u16, colour u8, category u8 }: a chat mode's colour (what 0x1F n shows).
* Colour n as the battle log writes it (modules/chatlog.lua colour_text): 1-255 = 0x1F n (mode n's colour),
* 256-508 = 0x1E (n - 254). Nothing is drawn when a pattern isn't found or a read fails: rgb() gives nil.
]]--

local M = { };

local SIG = {
    modes  = { 'A1????????33C96685C07418668B542404663BC27411668B048D????????416685C075ED33C0C3', 1 },
    colors = { 'A0????????33C984C0741A0FBF54240425FF0000003BC274128A04CD????????4184C075EBB880808080C3', 1 },
    fixed  = { '0FBF4424049933C22BC283F8117D088B0485????????C389442404E9????????', 18 },
};

local tab = nil;         -- { [n] = { r, g, b } } in the battle log's numbering; false: could not be read
local read_at = -1e9;    -- (read again every 10 s: the game's Font Colors can change)

-- the table a pattern points at, when the pattern is found once and the table is inside FFXiMain.dll
local function table_at(s, base, size)
    local hit = ashita.memory.find('FFXiMain.dll', 0, s[1], s[2], 0) or 0;
    if (hit == 0 or (ashita.memory.find('FFXiMain.dll', 0, s[1], s[2], 1) or 0) ~= 0) then return nil; end
    local a = ashita.memory.read_uint32(hit) or 0;
    if (a < base or a + 4 > base + size) then return nil; end
    return a;
end

-- the client's 0x00RRGGBB at half brightness (0x80 = full) to 0-255, as XIUI+'s ChatColor
local function to_rgb(v)
    local r, g, b = bit.band(bit.rshift(v, 16), 255), bit.band(bit.rshift(v, 8), 255), bit.band(v, 255);
    local peak = math.max(128, r, g, b);
    return { math.floor(r * 255 / peak), math.floor(g * 255 / peak), math.floor(b * 255 / peak) };
end

local function read()
    local base = ashita.memory.get_base('FFXiMain.dll') or 0;
    local size = ashita.memory.get_size('FFXiMain.dll') or 0;
    if (base == 0 or size == 0) then return false; end
    local tm, tc, tf = table_at(SIG.modes, base, size), table_at(SIG.colors, base, size), table_at(SIG.fixed, base, size);
    if (tm == nil or tc == nil) then return false; end
    local inside = function (a, n) return a >= base and a + n <= base + size; end
    local col = { };   -- 0x1E index -> native colour
    for i = 0, 255 do
        local a = tc + i * 8;
        if (not inside(a, 8)) then break; end
        local idx = ashita.memory.read_uint32(a) or 0;
        if (idx == 0) then break; end
        if (idx < 512 and col[idx] == nil) then col[idx] = ashita.memory.read_uint32(a + 4) or 0; end
    end
    local mode = { };  -- chat mode -> native colour (from the table above, before the fixed 0-16)
    for i = 0, 255 do
        local a = tm + i * 4;
        if (not inside(a, 4)) then break; end
        local m = ashita.memory.read_uint16(a) or 0;
        if (m == 0) then break; end
        local c = col[ashita.memory.read_uint8(a + 2) or 0];
        if (m < 256 and mode[m] == nil and c ~= nil and c ~= 0) then mode[m] = c; end
    end
    if (mode[1] == nil) then return false; end
    if (tf ~= nil) then
        for i = 0, 16 do
            local a = tf + i * 4;
            if (inside(a, 4)) then
                local v = ashita.memory.read_uint32(a) or 0;
                if (v ~= 0) then col[i] = v; end
            end
        end
    end
    local out = { };
    for n = 1, 255 do out[n] = to_rgb(mode[n] or 0xFFFFFF); end
    for n = 256, 508 do
        local i = n - 254;
        if (i == 4) then i = 3; end
        if (col[i] ~= nil and col[i] ~= 0) then out[n] = to_rgb(col[i]); end
    end
    return out;
end

-- { r, g, b } (0-255) of battle log colour n as the game shows it, or nil (0, unknown, or the client not read)
function M.rgb(n)
    local now = os.clock();
    if (now - read_at > 10) then
        read_at = now;
        local ok, t = pcall(read);
        tab = ok and t or false;
    end
    if (not tab or n == nil or n <= 0) then return nil; end
    return tab[n];
end

-- whether the game's colours could be read (else the page shows names only)
function M.ok() M.rgb(1); return tab ~= false and tab ~= nil; end

return M;
