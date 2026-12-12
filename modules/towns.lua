--[[
* Towns: is the player in one (GEO rings and AAEV can hide there).
* Zones: LandSandBoat data/zones/*/zone.yaml 'type: [city]' (ids from its sql/zone_settings.sql), checked 2026-12,
* less Sealion's Den (a battlefield), Outer Ra'Kaznar [U3] (Sortie) and zone 0.
]]--

local T = {};

local TOWN = {};
for _, id in ipairs({ 26, 48, 50, 53, 70, 71, 80, 87, 94, 199, 214, 219, 230, 231, 232, 233, 234, 235, 236, 237, 238,
    239, 240, 241, 242, 243, 244, 245, 246, 247, 248, 249, 250, 251, 252, 256, 257, 280, 284, 285 }) do TOWN[id] = true; end

local at, town = -1, false;
-- true in a town (the zone read once a second: GetParty makes a little garbage per call)
function T.now()
    local t = os.clock();
    if (t - at >= 1) then
        at = t;
        local party = AshitaCore:GetMemoryManager():GetParty();
        town = (party ~= nil) and (TOWN[party:GetMemberZone(0)] == true) or false;
    end
    return town;
end

return T;
