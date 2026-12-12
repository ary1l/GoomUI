local settings = require('settings');

local rm = AshitaCore:GetResourceManager();
local H = nil;   -- hotbar.lua's internals (init)

-- Import Thorny's tHotBar / tCrossBar bindings. Their bindings.lua: config/addons/<addon>/<Name>_<id>/bindings/
-- globals.lua (all jobs) and <JOB>.lua = { Default = {...} (the job), Palettes = { { Name, Bindings } } }, written as
-- 'return T{ ... }'. A binding is keyed by its hotkey ('1', '^1' ...: goomui's key syntax) or, tCrossBar,
-- '<combo>:<button>' (bindinggui.lua: LT RT LTRT RTLT LT2 RT2 = goomui's crossbar rows; buttons 1-8 = Macro1-8 =
-- goomui's columns). Fields: ActionType (Ability / Weaponskill / Item: Id; Spell / Trust: Id = the spell's Index;
-- Command), Macro lines, Label, Image ('ITEM:<id>', 'STATUS:<id>' or a path in the icon pack).
local TB_KIND = { Ability = 'ja', Weaponskill = 'ws', Spell = 'ma', Trust = 'ma', Item = 'item', Command = 'cmd' };
local TC_ROW = { LT = 1, RT = 2, LTRT = 3, RTLT = 4, LT2 = 5, RT2 = 6 };

local function tb_read(path)
    if (not ashita.fs.exists(path)) then return nil; end
    local fn = loadfile(path);
    if (fn == nil) then return nil; end
    setfenv(fn, { T = function (t) return t; end });
    local ok, t = pcall(fn);
    return (ok and type(t) == 'table') and t or nil;
end

-- tHotBar's own picture for an action (bindinggui.lua): dropped, so goomui picks its own
local function tb_default_icon(e, img)
    if (e.kind == 'ja') then return img == ('abilities/%d.png'):fmt(e.id - 0x200) or img == 'abilities/1hr.png'; end
    if (e.kind == 'ma') then return img == ('spells/%d.png'):fmt(e.id); end
    if (e.kind == 'ws') then return img == ('weaponskills/%d.png'):fmt(e.id); end
    if (e.kind == 'item') then return img == ('ITEM:%d'):fmt(e.id); end
    return img == 'misc/command.png';
end

local function tb_entry(v)
    local kind = (type(v) == 'table') and TB_KIND[v.ActionType] or nil;
    if (kind == nil) then return nil; end
    local e = { kind = kind, lines = {} };
    for _, l in ipairs(type(v.Macro) == 'table' and v.Macro or {}) do
        if (type(l) == 'string' and l:match('%S')) then e.lines[#e.lines + 1] = l; end
    end
    if (#e.lines == 0) then return nil; end
    if (kind ~= 'cmd') then
        local id, res = tonumber(v.Id), nil;
        if (id ~= nil) then
            if (kind == 'ma') then res = rm:GetSpellById(id);
            elseif (kind == 'item') then res = rm:GetItemById(id);
            else res = rm:GetAbilityById(id); end
        end
        local nm = res and res.Name and res.Name[1];
        if (nm == nil or nm == '') then e.kind = 'cmd'; else e.id, e.name = id, nm; end
    end
    local label = (type(v.Label) == 'string' and v.Label ~= '') and v.Label or nil;
    if (e.kind == 'cmd') then e.name = label or e.lines[1]; end
    if (label ~= nil and label ~= e.name) then e.label = label; end
    local img = (type(v.Image) == 'string') and v.Image or '';
    if (img ~= '' and not img:match('^STATUS:') and not tb_default_icon(e, img)) then
        local item = img:match('^ITEM:(%d+)$');
        e.icon = item and ('item:' .. item) or img;
    end
    return e;
end

-- which: 'thotbar' | 'tcrossbar'. Their slots replace goomui's in the same place (one undo step).
local function import_thorny(which)
    local S = H.store();
    local cross = (which == 'tcrossbar');
    local addon_name = cross and 'tCrossBar' or 'tHotBar';
    local src = settings.settings_path():match('([^\\]+)\\$');
    if (src == nil or not src:match('^%a+_%d+$')) then return 'Log in first.'; end
    local dir = ('%sconfig\\addons\\%s\\%s\\bindings\\'):fmt(AshitaCore:GetInstallPath(), addon_name, src);
    local where = {};
    for _, b in ipairs(S.bars) do
        if (cross and b.cross and where.cross == nil) then where.cross = b; end
        if (not cross and not b.cross) then
            for n = 1, b.rows * b.cols do
                local k = H.slot_key(b, n):lower();
                if (k ~= '' and where[k] == nil) then where[k] = { b, n }; end
            end
        end
    end
    if (cross and where.cross == nil) then return 'Add a crossbar first (Bars: Add crossbar).'; end
    local function spot(key)
        if (type(key) ~= 'string') then return nil; end
        if (cross) then
            local c, btn = key:match('^(%w+):(%d+)$');
            local row, col = TC_ROW[c or ''], tonumber(btn);
            if (row == nil or col == nil or col < 1 or col > 8) then return nil; end
            return where.cross, (row - 1) * 8 + col;
        end
        local w = where[key:lower()];
        if (w == nil) then return nil; end
        return w[1], w[2];
    end
    local set, miss, files = 0, 0, {};
    local function put(slots_of, binds)
        if (type(binds) ~= 'table') then return; end
        for key, v in pairs(binds) do
            local b, n = spot(key);
            local e = (b ~= nil) and tb_entry(v) or nil;
            if (e ~= nil) then
                for _, slots in ipairs(slots_of(b)) do slots[tostring(n)] = H.deep_copy(e); end
                set = set + 1;
            else miss = miss + 1; end
        end
    end
    local g = tb_read(dir .. 'globals.lua');
    if (g ~= nil) then files[#files + 1] = 'all jobs'; put(function (b) return { H.all_store(b).slots }; end, g); end
    for j = 1, 22 do
        local ab = H.abbr(j);
        local t = ab and tb_read(dir .. ab .. '.lua') or nil;
        if (t ~= nil) then
            files[#files + 1] = ab;
            -- tHotBar keeps one layout a main job: it goes to that job and to each of its main/sub layouts made
            -- so far (Layouts per subjob: those are shown, not the main job's)
            local ctxs = { ab };
            for k in pairs(S.binds) do
                if (type(k) == 'string' and k:sub(1, #ab + 1) == ab .. '/') then ctxs[#ctxs + 1] = k; end
            end
            put(function (b)
                local out = {};
                for _, c in ipairs(ctxs) do out[#out + 1] = H.job_store(b, c).slots; end
                return out;
            end, t.Default);
            for _, p in ipairs(type(t.Palettes) == 'table' and t.Palettes or {}) do
                local pname = (type(p) == 'table' and type(p.Name) == 'string' and p.Name ~= '') and p.Name or 'Base';
                put(function (b)
                    local out = {};
                    for _, c in ipairs(ctxs) do
                        local js, found = H.job_store(b, c), nil;
                        for _, q in ipairs(js.pals) do if (q.name:lower() == pname:lower()) then found = q; break; end end
                        if (found == nil) then
                            found = { name = pname, slots = {} };
                            js.pals[#js.pals + 1] = found;
                        end
                        out[#out + 1] = found.slots;
                    end
                    return out;
                end, p.Bindings);
            end
        end
    end
    if (#files == 0) then return ('No %s bindings for %s (looked in config/addons/%s/%s/bindings).'):fmt(addon_name, src, addon_name, src); end
    if (set > 0) then H.save(); end
    return ('%s: %d slot(s) imported (%s)%s.%s'):fmt(addon_name, set, table.concat(files, ', '),
        (miss > 0) and (', %d left out (no goomui slot on that key)'):fmt(miss) or '',
        (set > 0) and ' /goomui hb undo puts back what they replaced.' or '');
end

return { init = function (h) H = h; return import_thorny; end };
