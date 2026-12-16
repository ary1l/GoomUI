--[[
* MeebUI: meeb Status, a read-only page of your character (/meebui status). Its own window, opened and closed by
* command. With 'meeb Status' on (Game UI page, stat_replace), it also takes the place of the game's own status page
* while the game's Status menu is open: the page ('persona ', Character Status) is hidden and this is drawn where it
* was; the menu's list ('statcom ', Status Menu) stays (meeb main menu draws it). Ids: Team-XIUI/XIUIplus
* src/shared/native_menu_windows.hpp. Hidden with the visibility bytes, with a solid patch under it as meeb
* equipment (the game kept drawing parts of its equipment window). Escape closes it with the game's menu.
* Nothing is sent.
*
* Sources:
*   values ........ Ashita v4 IPlayer (plugins/sdk/Ashita.h): GetHPMax, GetMPMax, Get(Main|Sub)Job(Level),
*                   GetJobMasterLevel, GetItemLevel, GetExpCurrent / GetExpNeeded, GetLimitPoints, GetMeritPoints /
*                   GetMeritPointsMax, GetJobPoints / GetJobPointsSpent / GetCapacityPoints (by job), GetStat /
*                   GetStatModifier, GetAttack, GetDefense, GetResist, GetNation, GetRank, GetJobLevel.
*   orders ........ stats STR DEX VIT AGI INT MND CHR, resists Fire Ice Wind Earth Lightning Water Light Dark, nation
*                   0 San d'Oria / 1 Bastok / 2 Windurst: atom0s XiPackets world/server/0x0061.
*   names ......... IResourceManager:GetString('jobs.names_abbr', id), as modules/jobchange.lua.
*   Status pages .. Job Levels 'joblevel', Master Levels 'masterle', Combat Skills 'btlskill', Magic Skills 'mgcskill',
*                   Craft Skills 'trdskill' (GetCraftSkill: GetSkill, GetRank, IsCapped; ranks LandSandBoat craft_rank)
*                   (the dev's probe 12-15; right of the character page). Shown here as a panel right of meeb Status,
*                   the game's page hidden. Values: IPlayer GetJobLevel / GetJobMasterLevel / GetJobMasterFlags (bit =
*                   job id: atom0s XiPackets world/server/0x001B job_mastery_flags) / GetCombatSkill(id):GetSkill(),
*                   IsCapped() (skill ids: Ashita sdk ffxi/player.h combatskills_t). Skills at 0 are left out, as the
*                   game's pages do (dev's screenshots 12-15).
--]]

require('common');
local imgui = require('imgui');
local bit   = require('bit');
local settings = require('settings');
local theme = require('modules/theme');
local ML    = require('modules/menulook');   -- the meeb menus' shared look: panel opacity, title, row icons
local snap  = require('modules/snap');
local U     = require('modules/ui');

local M = { open = false };

local STATS = { 'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR' };
local NATION = { [0] = 'San d\'Oria', [1] = 'Bastok', [2] = 'Windurst' };
-- the nation's colour on its rank (dev 12-15: red San d'Oria, blue Bastok, green Windurst)
local NATION_COL = { [0] = { 0.95, 0.40, 0.40, 1 }, [1] = { 0.45, 0.65, 1, 1 }, [2] = { 0.45, 0.85, 0.45, 1 } };
local GOLD = { 0.85, 0.75, 0.45, 1 };

local cfg = nil;
local moved = false;
local P_OPEN = { true };

local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground,
    ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoSavedSettings);
local PANEL_BG = theme.u32(14, 12, 6, 200);
local COVER    = theme.u32(14, 12, 6, 250);
local SWANT = { ['statcom '] = true, ['statcom2'] = true };   -- the game's Status menu (its list; 'statcom2' in the dev's probe 12-15)
local PWANT = { ['persona '] = true };   -- its character status page
-- the small Master Level / Exemplar Points box the game shows at the top left with the Status list ('level', the dev's
-- probe 12-15; seen drawing beside meeb Status 12-16): hidden with persona
local PEEK = { ['level   '] = true };
-- Status list pages not drawn meeb yet (the dev's probes 12-15): while one is open, meeb Status stands aside and the
-- game's page shows, so the two don't draw over each other. Merit Points, Trust Ascension (Alter Ego Points), Unity.
local OTHER = { ['meritcat'] = true, ['meritinf'] = true, ['bluehelp'] = true, ['fe_main '] = true, ['fp_cat  '] = true,
    ['fp_info '] = true, ['ut_menu '] = true, ['quest00 '] = true };
local OTHER_MEEB = { };   -- lists meeb draws itself and hides the game's (mainwin SOLO); Trust Ascension off 12-16
local oout = {};
local sout, pout = {}, {};
-- the Status menu's pages (window id -> title); each one's skills as { id, name }
local PAGES = { joblevel = 'Job Levels', masterle = 'Master Levels', btlskill = 'Combat Skills', mgcskill = 'Magic Skills',
    trdskill = 'Craft Skills', ['profile '] = 'Profile' };   -- Profile: the dev's probe 12-16 (130,48-382,226)
-- crafts: GetCraftSkill index 0 = Fishing (Ashita sdk ffxi/player.h craftskills_t order; sruon/captain fishmon uses 0),
-- ranks 0-15 (LandSandBoat scripts/enum/craft_rank.lua)
local CRAFTS = { 'Fishing', 'Woodworking', 'Smithing', 'Goldsmithing', 'Clothcraft', 'Leathercraft', 'Bonecraft',
    'Alchemy', 'Cooking', 'Synergy' };
local RANKS = { [0] = 'Amateur', 'Recruit', 'Initiate', 'Novice', 'Apprentice', 'Journeyman', 'Craftsman', 'Artisan',
    'Adept', 'Veteran', 'Expert', 'Authority', 'Luminary', 'Master', 'Grandmaster', 'Legend' };
local PAGEW = {};
for k in pairs(PAGES) do PAGEW[k] = true; end
local page_out, page_hidden = {}, false;
local COMBAT = { { 1, 'Hand-to-Hand' }, { 2, 'Dagger' }, { 3, 'Sword' }, { 4, 'Great Sword' }, { 5, 'Axe' },
    { 6, 'Great Axe' }, { 7, 'Scythe' }, { 8, 'Polearm' }, { 9, 'Katana' }, { 10, 'Great Katana' }, { 11, 'Club' },
    { 12, 'Staff' }, { 22, 'Automaton Melee' }, { 23, 'Automaton Ranged' }, { 24, 'Automaton Magic' },
    { 25, 'Archery' }, { 26, 'Marksmanship' }, { 27, 'Throwing' }, { 28, 'Guarding' }, { 29, 'Evasion' },
    { 30, 'Shield' }, { 31, 'Parrying' } };
local MAGIC = { { 32, 'Divine' }, { 33, 'Healing' }, { 34, 'Enhancing' }, { 35, 'Enfeebling' }, { 36, 'Elemental' },
    { 37, 'Dark' }, { 38, 'Summoning' }, { 39, 'Ninjutsu' }, { 40, 'Singing' }, { 41, 'String' }, { 42, 'Wind' },
    { 43, 'Blue Magic' }, { 44, 'Geomancy' }, { 45, 'Handbell' } };
local BLUE = { 0.55, 0.75, 1, 1 };
local hidden = false;
local mastery = nil;   -- mastery rank from 0x001B (M.packet_in)
local mon = nil;       -- Monstrosity { rank, prestige } from 0x0063 type 3 (M.packet_in)
-- Profile values (dev's screenshot 12-16 of the game's page: Nation, Race, Home Point, Rank + Rank Points, Mastery
-- Rank, Mentor, Monstrosity Gladiator Rank, Prestige):
--   IPlayer GetNation / GetRank / GetRankPoints / GetHomepoint (zone id; 0x0061 BindZoneNo), Ashita sdk Ashita.h
--   race: IEntity GetRace; ids LandSandBoat scripts/enum/race.lua (1 Hume M .. 8 Galka)
--   Monstrosity: atom0s XiPackets world/server/0x0063 type 0x03, data at +0x08: flags u32 +0x04 (rank = (flags >> 2)
--   & 3: Gla, CG, HCG as listed there), prestige u32 +0x0C (& 0xFFFF). Shown once the server sends it (login, zone).
--   Rank points: the raw value; how full the game's bar is per rank is not checked, so no bar.
--   Mentor flag colour: left out (0x001B mastery_rank above 10 picks the flag; not checked which colour is which).
local RACES = { 'Hume (M)', 'Hume (F)', 'Elvaan (M)', 'Elvaan (F)', 'Tarutaru (M)', 'Tarutaru (F)', 'Mithra', 'Galka' };
local MON_RANK = { [0] = 'Gladiator', 'Champion Gladiator', 'High Champion Gladiator' };
local V1, V2 = { 0, 0 }, { 0, 0 };

local mm = AshitaCore:GetMemoryManager();
local rm = AshitaCore:GetResourceManager();

local function abbr(id) return rm:GetString('jobs.names_abbr', id) or ('#' .. tostring(id)); end

local function call(o, f, ...)
    local ok, v = pcall(o[f], o, ...);
    return ok and v or nil;
end

local GREEN, RED = { 0.45, 0.85, 0.45, 1 }, { 0.95, 0.45, 0.4, 1 };
local function body(pl)
    local party = mm:GetParty();
    local name = party and party:GetMemberName(0) or '';
    local mj, sj = call(pl, 'GetMainJob') or 0, call(pl, 'GetSubJob') or 0;
    local ml, sl = call(pl, 'GetMainJobLevel') or 0, call(pl, 'GetSubJobLevel') or 0;
    imgui.TextColored(GOLD, name);
    local title = U.title_name(pl);
    if (title ~= nil) then imgui.SameLine(); imgui.TextDisabled(title); end
    local rows = {};
    rows[#rows + 1] = { 'Job', ('%s%d'):format(abbr(mj), ml) .. ((sj ~= 0) and ('/%s%d'):format(abbr(sj), sl) or '') };
    local master = call(pl, 'GetJobMasterLevel', mj) or 0;
    if (master > 0) then rows[#rows + 1] = { 'Master level', master }; end
    -- 0x0061 ilvl: the client adds 99 when it is 1 or more (atom0s XiPackets); seen 12-16: 20 here, ILv 119 in game
    local il = call(pl, 'GetItemLevel') or 0;
    if (il > 0) then rows[#rows + 1] = { 'Item level', il + 99 }; end
    rows[#rows + 1] = { 'HP', call(pl, 'GetHPMax') or 0 };
    rows[#rows + 1] = { 'MP', call(pl, 'GetMPMax') or 0 };
    if (ml < 99 or call(pl, 'GetIsLimitModeEnabled') ~= true) then
        rows[#rows + 1] = { 'EXP', ('%d / %d'):format(call(pl, 'GetExpCurrent') or 0, call(pl, 'GetExpNeeded') or 0) };
    end
    if (ml >= 75) then
        rows[#rows + 1] = { 'Merits', ('%d / %d'):format(call(pl, 'GetMeritPoints') or 0, call(pl, 'GetMeritPointsMax') or 0) };
        rows[#rows + 1] = { 'Limit points', call(pl, 'GetLimitPoints') or 0 };
    end
    -- the lesser rows (dev 12-16: a lot in a small space): on hover of Character's '(more)'
    local more = {};
    if (ml >= 99) then
        rows[#rows + 1] = { 'Job points', call(pl, 'GetJobPoints', mj) or 0 };
        more[#more + 1] = ('Job points spent  %d'):format(call(pl, 'GetJobPointsSpent', mj) or 0);
        more[#more + 1] = ('Capacity points  %d'):format(call(pl, 'GetCapacityPoints', mj) or 0);
    end
    local nat = call(pl, 'GetNation');
    imgui.TextColored({ 0.55, 0.75, 1, 1 }, 'Character');
    imgui.SameLine();
    imgui.TextColored(NATION_COL[nat] or { 0.8, 0.8, 0.8, 1 }, ('Rank %d'):format(call(pl, 'GetRank') or 0));
    if (imgui.IsItemHovered()) then imgui.SetTooltip(NATION[nat] or 'Nation not known'); end
    imgui.SameLine();
    imgui.TextColored({ 0.55, 0.75, 1, 1 }, 'Mastery');
    imgui.SameLine();
    imgui.Text(mastery and tostring(mastery) or '?');
    if (imgui.IsItemHovered()) then imgui.SetTooltip(mastery and 'Mastery rank (Status > Profile)'
        or 'Mastery rank: shows after your next zone or job change'); end
    if (#more > 0) then
        imgui.SameLine();
        imgui.TextDisabled('(more)');
        if (imgui.IsItemHovered()) then imgui.SetTooltip(table.concat(more, '\n')); end
    end
    U.stat_grid('##mst_core', nil, rows, 2, imgui.CalcTextSize('Master level'));
    -- base, then the bonus from gear and buffs in green (red when lowered), as the game's page
    rows = {};
    for i, s in ipairs(STATS) do
        local b, m = call(pl, 'GetStat', i - 1) or 0, call(pl, 'GetStatModifier', i - 1) or 0;
        rows[#rows + 1] = { s, b, nil, (m ~= 0) and ((m > 0 and '+' or '') .. m) or nil, (m < 0) and RED or GREEN };
    end
    rows[#rows + 1] = { 'Attack', call(pl, 'GetAttack') or 0 };
    rows[#rows + 1] = { 'Defense', call(pl, 'GetDefense') or 0 };
    U.stat_grid('##mst_attr', 'Attributes', rows, 3, imgui.CalcTextSize('Master level') * 0.5);
    -- (resistances: on meeb Equipment, not here, dev 12-15)
end

local function skill_rows(pl, list)
    local rows = {};
    for _, k in ipairs(list) do
        local ok, v, cap = pcall(function ()
            local sk = pl:GetCombatSkill(k[1]);
            return sk:GetSkill(), sk:IsCapped();
        end);
        if (ok and v ~= nil and v > 0) then rows[#rows + 1] = { k[2], v, cap and GOLD or nil }; end
    end
    return rows;
end

local function profile_body(pl)
    local nat = call(pl, 'GetNation');
    local rows = {};
    rows[#rows + 1] = { 'Nation', NATION[nat] or '?', NATION_COL[nat] };
    local party = mm:GetParty();
    local ti = party and call(party, 'GetMemberTargetIndex', 0) or nil;
    local race = (ti ~= nil) and call(mm:GetEntity(), 'GetRace', ti) or nil;
    rows[#rows + 1] = { 'Race', RACES[race] or '?' };
    local hp = call(pl, 'GetHomepoint');
    rows[#rows + 1] = { 'Home point', (hp ~= nil and hp ~= 0) and (rm:GetString('zones.names', hp) or ('Zone ' .. hp)) or '?' };
    rows[#rows + 1] = { 'Rank', call(pl, 'GetRank') or 0, NATION_COL[nat] };
    rows[#rows + 1] = { 'Rank points', call(pl, 'GetRankPoints') or 0 };
    rows[#rows + 1] = { 'Mastery rank', mastery or '?' };
    U.stat_grid('##mst_profile', nil, rows, 1, imgui.CalcTextSize('Gladiator rank'));
    rows = {
        { 'Gladiator rank', mon and (MON_RANK[mon[1]] or '?') or '?' },
        { 'Prestige', mon and mon[2] or '?' },
    };
    U.stat_grid('##mst_mons', 'Monstrosity', rows, 1, imgui.CalcTextSize('Gladiator rank'));
    if (mastery == nil or mon == nil) then imgui.TextDisabled('? shows after your next zone.'); end
end

local function page_body(pl, id)
    local mj, sj = call(pl, 'GetMainJob') or 0, call(pl, 'GetSubJob') or 0;
    local rows = {};
    if (id == 'profile ') then profile_body(pl); return;
    elseif (id == 'joblevel' or id == 'masterle') then
        local flags = call(pl, 'GetJobMasterFlags') or 0;
        for j = 1, 22 do
            local name = rm:GetString('jobs.names', j) or abbr(j);
            local c = (j == mj) and GOLD or ((j == sj) and BLUE or nil);
            if (id == 'joblevel') then
                rows[#rows + 1] = { name, call(pl, 'GetJobLevel', j) or 0, c };
            elseif (bit.band(flags, bit.lshift(1, j)) ~= 0) then
                rows[#rows + 1] = { name, call(pl, 'GetJobMasterLevel', j) or 0, c };
            end
        end
        if (#rows == 0) then imgui.TextDisabled('No job mastered yet.'); return; end
    elseif (id == 'trdskill') then   -- one column: craft, rank, (skill); capped in gold
        local fs = imgui.GetFontSize();
        local x0 = imgui.GetCursorPosX();
        for i, name in ipairs(CRAFTS) do
            local ok, v, rk, cap = pcall(function ()
                local c = pl:GetCraftSkill(i - 1);
                return c:GetSkill(), c:GetRank(), c:IsCapped();
            end);
            if (ok and v ~= nil) then
                local c = cap and GOLD or { 1, 1, 1, 1 };
                imgui.SetCursorPosX(x0);
                imgui.TextColored(c, name);
                imgui.SameLine(x0 + fs * 7);
                imgui.TextColored(c, RANKS[rk] or ('rank ' .. tostring(rk)));
                local t = ('(%d)'):format(v);
                imgui.SameLine(x0 + fs * 13.5 - imgui.CalcTextSize(t));
                imgui.TextColored(c, t);
            end
        end
        return;
    else
        rows = skill_rows(pl, (id == 'btlskill') and COMBAT or MAGIC);
        if (#rows == 0) then imgui.TextDisabled('None yet.'); return; end
        imgui.TextDisabled('Gold: capped for your level.');
    end
    U.stat_grid('##mst_page_' .. id, nil, rows, 2);
end

-- The open Status page (id), right of meeb Status (sx, sy: its top right)
local function draw_page(id, sx, sy)
    imgui.SetNextWindowPos({ sx + theme.px(6), sy }, ImGuiCond_Always);
    local fp = theme.font_push((tonumber(cfg.stat_fs) or 100) / 100);
    if (imgui.Begin('##meebui_stat_page', P_OPEN, FLAGS)) then
        local wx, wy = imgui.GetWindowPos();
        local ww, wh = imgui.GetWindowSize();
        theme.plate(imgui.GetWindowDrawList(), wx, wy, wx + ww, wy + wh, ML.bg(), 'cmd');
        ML.title(PAGES[id]);
        local pl = mm:GetPlayer();
        if (pl ~= nil) then page_body(pl, id); end
    end
    imgui.End();
    theme.font_pop(fp);
end

local function draw(native)
    local d = imgui.GetIO().DisplaySize;
    -- a solid patch over the game's page, under every ImGui window; only while meeb Status sits there: once moved the
    -- patch was a black box left behind (dev 12-16), and the visibility bytes hide the page on their own
    if (native and cfg.stat_x == nil) then
        V1[1], V1[2] = math.floor(pout[2] * d.x), math.floor(pout[3] * d.y);
        V2[1], V2[2] = math.ceil(pout[4] * d.x), math.ceil(pout[5] * d.y);
        theme.DL.AddRectFilled(imgui.GetBackgroundDrawList(), V1, V2, COVER, theme.px(4));
    end
    local ex, ey = tonumber(cfg.stat_x), tonumber(cfg.stat_y);
    if (ex == nil or ey == nil) then
        if (native) then ex, ey = math.floor(pout[2] * d.x), math.floor(pout[3] * d.y);
        else ex, ey = math.floor(d.x * 0.30), math.floor(d.y * 0.20); end
    end
    imgui.SetNextWindowPos({ ex, ey }, ImGuiCond_Always);
    snap.raise('stat');
    snap.pre('stat', true);
    local fp = theme.font_push((tonumber(cfg.stat_fs) or 100) / 100);
    if (imgui.Begin('##meebui_stat', P_OPEN, FLAGS)) then
        snap.post('stat', snap.all);
        snap.grab('stat');
        local wx, wy = imgui.GetWindowPos();
        if (snap.dragging('stat')) then
            if (wx ~= cfg.stat_x or wy ~= cfg.stat_y) then cfg.stat_x, cfg.stat_y, moved = wx, wy, true; end
        elseif (moved) then
            moved = false;
            pcall(settings.save, 'bar');
        end
        local ww, wh = imgui.GetWindowSize();
        theme.plate(imgui.GetWindowDrawList(), wx, wy, wx + ww, wy + wh, ML.bg(), 'cmd');   -- meeb Commands' look
        ML.title('Status');
        local pl = mm:GetPlayer();
        if (pl == nil) then imgui.TextDisabled('Not loaded yet.'); else body(pl); end
        if (not native and imgui.SmallButton('Close##gstat_close')) then M.open = false; end
        M.rect = { wx, wy, wx + ww, wy + wh };
    end
    imgui.End();
    theme.font_pop(fp);
end

function M.render()
    if (cfg == nil) then return; end
    local native = false;
    if (cfg.stat_replace == true) then
        local okS, nS = pcall(U.game_windows, SWANT, sout, false, true);   -- true: still open while hidden
        local okP, nP = pcall(U.game_windows, PWANT, pout, false, true);
        native = okS and okP and nS > 0 and nP > 0;
        if (native) then
            local okO, nO = pcall(U.game_windows, OTHER, oout, false, false);   -- false: only while shown
            if (okO and nO > 0) then native = false; end
            -- meeb's own lists for these hide the game's (modules/mainwin.lua SOLO): open counts there
            local okM, nM = pcall(U.game_windows, OTHER_MEEB, oout, false, true);
            if (okM and nM > 0) then native = false; end
        end
    end
    if (native) then pcall(U.game_windows_vis, PWANT, 0); pcall(U.game_windows_vis, PEEK, 0); hidden = true;
    elseif (hidden) then pcall(U.game_windows_vis, PWANT, 1); pcall(U.game_windows_vis, PEEK, 1); hidden = false; end
    if (native or M.open) then draw(native); end
    -- a page picked from the Status list: hidden, drawn right of meeb Status
    local np = 0;
    if (native) then
        local okp, n = pcall(U.game_windows, PAGEW, page_out, false, true);
        np = okp and n or 0;
    end
    if (np > 0) then
        pcall(U.game_windows_vis, PAGEW, 0); page_hidden = true;
        local d = imgui.GetIO().DisplaySize;
        V1[1], V1[2] = math.floor(page_out[2] * d.x), math.floor(page_out[3] * d.y);   -- a patch over the game's page
        V2[1], V2[2] = math.ceil(page_out[4] * d.x), math.ceil(page_out[5] * d.y);
        if (cfg.stat_x == nil) then theme.DL.AddRectFilled(imgui.GetBackgroundDrawList(), V1, V2, COVER, theme.px(4)); end
        if (M.rect ~= nil) then draw_page(page_out[1], M.rect[3], M.rect[2]); end
    elseif (page_hidden) then
        pcall(U.game_windows_vis, PAGEW, 1); page_hidden = false;
    end
end

-- Unload or switched off: the game's page shows again.
function M.restore()
    if (hidden) then pcall(U.game_windows_vis, PWANT, 1); pcall(U.game_windows_vis, PEEK, 1); hidden = false; end
    if (page_hidden) then pcall(U.game_windows_vis, PAGEW, 1); page_hidden = false; end
end

function M.set_cfg(t) cfg = t; end

-- Mastery rank: 0x001B mastery_rank (u8 at 0x66; 0-10, more than 10 also carries the mentor flag, so % 10;
-- atom0s XiPackets world/server/0x001B). No Ashita getter, so it shows once the server sends 0x001B (login, zone,
-- job change).
function M.packet_in(e)
    if (e.id == 0x063) then
        local d = e.data;
        if (d ~= nil and #d >= 0x18 and (d:byte(5) + d:byte(6) * 256) == 0x03) then
            local fl = d:byte(0x0C + 1);
            local pr = d:byte(0x14 + 1) + d:byte(0x14 + 2) * 256;
            mon = { bit.band(bit.rshift(fl, 2), 3), pr };
        end
        return;
    end
    if (e.id ~= 0x01B) then return; end
    local b = e.data and e.data:byte(0x66 + 1);
    if (b ~= nil) then
        if (b > 10) then b = ((b - 1) % 10) + 1; end
        mastery = b;
    end
end

function M.command(arg)
    if (cfg == nil) then return nil; end
    if (arg == 'reset') then
        cfg.stat_x, cfg.stat_y = nil, nil;
        pcall(snap.detach, 'stat');
        pcall(settings.save, 'bar');
        return 'meeb Status: back to its first place.';
    end
    M.open = not M.open;
    return nil;
end

return M;
