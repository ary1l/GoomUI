--[[
* MeebUI - content timer (Odyssey, Delve, Domain Invasion, Skirmish ...): the game's own time-left count, which shows
* with its command menu; the meeb Commands menu hides that window, so it shows the count in its title line instead.
*
* Source: server packet 0x0075 (atom0s XiPackets world/server/0x0075: Mode +0x04, Timestamp +0x08 = seconds since
* the Vana'diel epoch 1009810800, Duration +0x0C, DurationWarn +0x10, Flags +0x24, bit 0x01 = the timer fields are
* used; Mode 0 clears). Windower's packets fields.lua 0x075 names its bars "Bar 1 for mask/izzat": Odyssey sends it.
* Time left = 1009810800 + Timestamp + Duration - os.time() (the PC's clock: off by however far it is from the server's).
* Missed if MeebUI loads after the packet came (zone or reload inside the content): no count until the next one.
]]--

local M = {};
local EPOCH = 1009810800;
local t_end, t_warn = nil, 60;

local function u32(s, off) local a, b, c, d = s:byte(off + 1, off + 4); return a + b * 256 + c * 65536 + d * 16777216; end

function M.packet_in(e)
    if (e.id == 0x00A) then t_end = nil; return; end           -- zoning: the content's next 0x0075 sets it again
    if (e.id ~= 0x075) then return; end
    local d = e.data;
    if (#d < 0x25) then return; end
    local mode, flags = u32(d, 0x04), d:byte(0x24 + 1);
    if (mode == 0) then t_end = nil; return; end
    if (bit.band(flags, 0x01) == 0) then return; end            -- bars only (Izzat): the timer stands as it was
    local ts, dur, warn = u32(d, 0x08), u32(d, 0x0C), u32(d, 0x10);
    if (dur == 0) then t_end = nil; return; end
    t_end, t_warn = EPOCH + ts + dur, (warn > 0) and warn or 60;
end

-- seconds left (0 at the end) and whether it is in the game's warning time; nil when no content timer runs
function M.left()
    if (t_end == nil) then return nil; end
    local s = t_end - os.time();
    if (s < -5) then t_end = nil; return nil; end
    s = math.max(0, s);
    return s, s <= t_warn;
end

function M.text()
    local s, warn = M.left();
    if (s == nil) then return nil; end
    local h, m, x = math.floor(s / 3600), math.floor(s / 60) % 60, s % 60;
    return (h > 0) and ('%d:%02d:%02d'):format(h, m, x) or ('%d:%02d'):format(m, x), warn;
end

return M;
