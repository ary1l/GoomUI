--[[
* MeebUI: Odyssey's Sheol A / B / C floors on meebMinimap: sheolhelper's floor pictures (Marian Arlt, BSD 3-Clause:
* assets/sheol/NOTICES.txt) in zones 298 / 279 (Walk of Echoes [P1] / [P2]), where the client has no map.
*
* assets/sheol/index.lua (scripts/build_sheol_maps.py) places each picture on the zone: the floor it draws was matched
* with the walkable floor of the zone's collision mesh (the mesh LandSandBoat loads; both zones' meshes are the same
* file), each picture with the one floor it fits (overlap 0.72-0.97; the next best floor 0.77 at most). The 17 floors
* lie 92 yalms apart or more: a picture shows while you stand in its floor's area, the drawn map elsewhere.
--]]

local textload = require('modules/textload');

local M = {};

local ZONES = { [298] = true, [279] = true }; -- Walk of Echoes [P1], [P2] (modules/sheol.lua)
local floors = nil; -- index rows; nil: not read yet, false: none
local recs = {};    -- zone -> row -> map record (meebMinimap compares records by identity)

local function dir() return string.format('%s\\assets\\sheol\\', addon.path); end

local function load()
    floors = false;
    local f = textload.file(dir() .. 'index.lua'); -- data only (a table of floors)
    if (f == nil) then return; end
    local ok, t = pcall(f);
    if (ok and type(t) == 'table') then floors = t; end
end

function M.has(zone) return ZONES[zone] == true; end

-- The map record for the picture of the floor at (x, y) (Ashita X / Y) in zone, or nil.
function M.find(zone, x, y)
    if (not ZONES[zone]) then return nil; end
    if (floors == nil) then load(); end
    if (not floors) then return nil; end
    for i, f in ipairs(floors) do
        if (x >= f[2] and x <= f[3] and y >= f[4] and y <= f[5]) then
            local z = recs[zone];
            if (z == nil) then z = {}; recs[zone] = z; end
            local r = z[i];
            if (r == nil) then
                r = { zone = zone, floor = -1, number = 0, flags = 0, resource = 0, scale = f[6], ox = f[7], oy = f[8],
                      pic = dir() .. f[1] .. '.jpg', key = 'sheol:' .. f[1], sheol = f[1], fit = f[9] };
                z[i] = r;
            end
            return r;
        end
    end
    return nil;
end

-- /meebui map reload: the index read again.
function M.reset() floors, recs = nil, {}; end

return M;
