--[[
* goomui: hotbars. Any number of named bars, any rows x columns, horizontal or vertical. Each bar keeps named
* palettes per main job plus an all-jobs layer under them (a slot empty in the palette shows the all-jobs one).
* Ashita key binds per slot; icons from config/addons/goomui/icons (tHotBar-style pack) or the item's own picture;
* recast drain, cost, key, press flash; greyed (never crossed out) while not usable. Any action can be bound,
* known or not: the game decides when it is sent (Imperator without the sword on).
*
* Sources:
*   Keyboard Bind / Unbind, 4.3 signature, silent binds ...... tHotBar ashitashim.lua, display.lua (Thorny, MIT)
*   macro lines, /wait, <wait n>, <st> waits .................. tHotBar macro.lua (Thorny, MIT)
*   id ranges: WS 1-0x1FF, JA 0x200-0x600, spells 1-0x400 ...... tHotBar bindinggui.lua
*   default target: <t> when Targets & 0xFC, else <me> ......... tHotBar bindinggui.lua
*   icon names: abilities/<Id - 0x200>.png (1hr.png for recast timer 0 / 254), spells/<Index>.png,
*   weaponskills/<Id>.png ...................................... tHotBar bindinggui.lua + the user's pack wsmap.lua
*   default keys 1-0, ^, !, +, @ rows ......................... tHotBar layouts/10x5.lua
*   known: IPlayer:HasSpell(index) / HasAbility(id) ........... tHotBar state/player.lua
*   item picture from the item resource Bitmap ............... modules/mobdebuff.lua, tHotBar texturecache.lua
*   skillchain hints: target = <t> (or the <st> pick), not players / trusts' targets, as tHotBar weaponskill.lua;
*   resonance and chains: modules/mobmarks.lua + modules/scdata.lua (tHotBar state/skillchain.lua, MIT)
*   crossbar: 6 trigger combos x 8 (dpad + face), element order and diamond layout .. tCrossBar controller.lua,
*   layouts/classic.lua (Thorny, MIT); input in modules/pad.lua
--]]

require('common');
local d3d8     = require('d3d8');
local ffi      = require('ffi');
local bit      = require('bit');
local imgui    = require('imgui');
local settings = require('settings');
local theme    = require('modules/theme');
local W        = require('modules/widgets');
local mobmarks = require('modules/mobmarks');   -- skillchain resonance per mob (hints on weapon skills)
local pad      = require('modules/pad');        -- controller input (crossbar)

local M = {};

local mm = AshitaCore:GetMemoryManager();
local rm = AshitaCore:GetResourceManager();

local bar = nil;   -- modules/bar.lua (recast helpers), set by goomui.lua

------------------------------------------------------------
-- STORE: config/addons/goomui/<Name>_<id>/hotbar.lua, written here (the settings lib merges defaults back in,
-- so a deleted bar or slot would come back).
------------------------------------------------------------
local PREFIX = { '', '^', '!', '+', '@' };                  -- default key rows (tHotBar 10x5)
local COLKEY = { '1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=' };

local function new_bar(id, name, rows, cols, keyrows)
    return { id = id, name = name, on = true, rows = rows, cols = cols, vertical = false,
        x = 500, y = 500 + 60 * (id - 1), size = 48, gap = 4, scale = 1.0, keyrows = keyrows, keys = {} };
end

-- Crossbar: rows 6 (the trigger combos) x cols 8 (dpad up, right, down, left, face top, right, bottom, left).
local function new_cross(id)
    return { id = id, name = 'Crossbar', on = true, cross = true, rows = 6, cols = 8, x = 600, y = 700, size = 48, gap = 4, scale = 1.0,
        device = 'xbox', dbl_tap = true, priority = true, tap = 0.4, inv_pass = true, idle = 'show', keys = {} };
end

local function defaults()
    return {
        locked = true, show_keys = true, show_cost = true, show_recast = true, show_empty = false, sc_hints = true,
        labels = 'goomui',  -- goomui: icon art + goomui text label; pack: the icon's own label strip
        next_id = 2,
        bars = { new_bar(1, 'Main', 4, 10, true) },
        binds = {},          -- binds[JOB][bar id] = { pal = n, pals = { { name, slots = { ['n'] = binding } } } }
    };                       -- binds.ALL[bar id] = { slots = {...} }
end

local S = defaults();
local loaded_path = nil;

local function file_path() return settings.settings_path() .. 'hotbar.lua'; end

local function ser(v, ind, out)
    local t = type(v);
    if (t == 'table') then
        out[#out + 1] = '{\n';
        local keys = {};
        for k in pairs(v) do keys[#keys + 1] = k; end
        table.sort(keys, function (a, b)
            local ta, tb = type(a), type(b);
            if (ta ~= tb) then return ta < tb; end
            return a < b;
        end);
        for _, k in ipairs(keys) do
            out[#out + 1] = ind .. '    ';
            out[#out + 1] = (type(k) == 'number') and ('[' .. k .. '] = ') or ('[' .. string.format('%q', k) .. '] = ');
            ser(v[k], ind .. '    ', out);
            out[#out + 1] = ',\n';
        end
        out[#out + 1] = ind .. '}';
    elseif (t == 'string') then
        out[#out + 1] = string.format('%q', v);
    elseif (t == 'number' or t == 'boolean') then
        out[#out + 1] = tostring(v);
    else
        out[#out + 1] = 'nil';
    end
end

local function save()
    local out = { '-- goomui hotbars (written by goomui; edit in game: /goomui > Hotbars)\nreturn ' };
    ser(S, '', out);
    out[#out + 1] = ';\n';
    local f = io.open(file_path(), 'w');
    if (f == nil) then return; end
    f:write(table.concat(out));
    f:close();
end

local function load_file()
    local p = file_path();
    loaded_path = p;
    local fn = loadfile(p);
    local t = nil;
    if (fn ~= nil) then
        setfenv(fn, {});
        local ok, r = pcall(fn);
        if (ok and type(r) == 'table') then t = r; end
    end
    local d = defaults();
    if (t == nil) then S = d; return; end
    for k, v in pairs(d) do if (t[k] == nil) then t[k] = v; end end
    if (type(t.bars) ~= 'table') then t.bars = d.bars; end
    if (type(t.binds) ~= 'table') then t.binds = {}; end
    S = t;
end

------------------------------------------------------------
-- KEY BINDS (Ashita keyboard binds, silent; each runs /goomui hb <bar id> <slot>)
------------------------------------------------------------
local MODS = { ['!'] = 'alt', ['^'] = 'ctrl', ['@'] = 'win', ['#'] = 'apps', ['+'] = 'shift' };
local bound = {};   -- key string -> true

local function parse_key(key)
    local m, w = {}, key;
    while (#w > 1 and MODS[w:sub(1, 1)] ~= nil) do
        m[MODS[w:sub(1, 1)]] = true;
        w = w:sub(2);
    end
    return w, m;
end

local function kb_call(on, key, cmd)
    local kb = AshitaCore:GetInputManager():GetKeyboard();
    local w, m = parse_key(key);
    local dik = kb:S2D(w);
    if (dik == nil or dik == 0) then return false; end
    local a, ap, c, s, wn = m.alt == true, m.apps == true, m.ctrl == true, m.shift == true, m.win == true;
    if ((ashita.interface_version or 0) < 4.3) then
        if (on) then kb:Bind(dik, true, a, ap, c, s, wn, cmd); else kb:Unbind(dik, true, a, ap, c, s, wn); end
    else
        if (on) then kb:Bind(dik, true, a, ap, c, s, wn, true, false, cmd); else kb:Unbind(dik, true, a, ap, c, s, wn, true, false); end
    end
    return true;
end

-- Slot n's key: its own (keys['n'], '' = none), else the bar's default rows when keyrows is on.
local function slot_key(b, n)
    if (b.cross) then return ''; end
    local k = b.keys and b.keys[tostring(n)];
    if (k ~= nil) then return k; end
    if (not b.keyrows) then return ''; end
    local r, c = math.floor((n - 1) / b.cols) + 1, (n - 1) % b.cols + 1;
    if (PREFIX[r] == nil or COLKEY[c] == nil) then return ''; end
    return PREFIX[r] .. COLKEY[c];
end
M.slot_key = slot_key;

local function unbind_all()
    local kb = AshitaCore:GetInputManager():GetKeyboard();
    local silent = kb:GetSilentBinds();
    kb:SetSilentBinds(true);
    for k in pairs(bound) do pcall(kb_call, false, k); end
    kb:SetSilentBinds(silent);
    bound = {};
end

local function rebind()
    unbind_all();
    local kb = AshitaCore:GetInputManager():GetKeyboard();
    local silent = kb:GetSilentBinds();
    kb:SetSilentBinds(true);
    for _, b in ipairs(S.bars) do
        if (b.on) then
            for n = 1, b.rows * b.cols do
                local k = slot_key(b, n);
                if (k ~= '' and not bound[k]) then
                    local ok, r = pcall(kb_call, true, k, ('/goomui hb %d %d'):fmt(b.id, n));
                    if (ok and r) then bound[k] = true; end
                end
            end
        end
    end
    kb:SetSilentBinds(silent);
end

------------------------------------------------------------
-- BINDINGS: palette (job) over all-jobs
------------------------------------------------------------
local function job_abbr()
    local pl = mm:GetPlayer();
    local j = pl and pl:GetMainJob() or 0;
    if (j == nil or j == 0) then return 'NONE'; end
    return rm:GetString('jobs.names_abbr', j) or ('JOB' .. j);
end

local function job_store(b, job)
    job = job or job_abbr();
    S.binds[job] = S.binds[job] or {};
    local id = tostring(b.id);
    local js = S.binds[job][id];
    if (js == nil) then
        js = { pal = 1, pals = { { name = 'Base', slots = {} } } };
        S.binds[job][id] = js;
    end
    if (type(js.pals) ~= 'table' or #js.pals == 0) then js.pals = { { name = 'Base', slots = {} } }; end
    if (js.pal == nil or js.pals[js.pal] == nil) then js.pal = 1; end
    return js;
end
M.job_store = job_store;

local function all_store(b)
    S.binds.ALL = S.binds.ALL or {};
    local id = tostring(b.id);
    S.binds.ALL[id] = S.binds.ALL[id] or { slots = {} };
    return S.binds.ALL[id];
end

-- binding, and 'pal' / 'all' for where it came from
local function slot_binding(b, n)
    local key = tostring(n);
    local js = job_store(b);
    local p = js.pals[js.pal];
    local v = p and p.slots[key];
    if (v ~= nil) then return v, 'pal'; end
    v = all_store(b).slots[key];
    if (v ~= nil) then return v, 'all'; end
    return nil, nil;
end

------------------------------------------------------------
-- ICONS: textures cached by key (false = none)
------------------------------------------------------------
local tex = {};

local function icon_dir()
    return ('%sconfig\\addons\\goomui\\icons\\'):fmt(AshitaCore:GetInstallPath());
end

local function tex_from_file(rel)
    local e = tex[rel];
    if (e ~= nil) then return e or nil; end
    tex[rel] = false;
    local dev = d3d8.get_device();
    local path = icon_dir() .. rel:gsub('/', '\\');
    if (dev == nil or not ashita.fs.exists(path)) then return nil; end
    local tp = ffi.new('IDirect3DTexture8*[1]');
    if (ffi.C.D3DXCreateTextureFromFileA(dev, path, tp) ~= ffi.C.S_OK) then return nil; end
    local t = d3d8.gc_safe_release(ffi.cast('IDirect3DTexture8*', tp[0]));
    -- the label strip: 96 px pack icons have it from row 67 (spells, abilities) / 71 (weapon skills, inside their
    -- border), measured over every icon of the pack; 64 px icons have none (art = whole picture)
    local ok, desc = pcall(function () local r, d = t:GetLevelDesc(0); return (r == 0) and d or nil; end);
    local w = (ok and desc ~= nil) and desc.Width or 0;
    local art = 1;
    if (w == 96) then art = (rel:sub(1, 13) == 'weaponskills/') and (71 / 96) or (67 / 96); end
    e = { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)), pack = art < 1, art = art };
    tex[rel] = e;
    return e;
end

local function tex_item(id)
    local key = 'item:' .. id;
    local e = tex[key];
    if (e ~= nil) then return e or nil; end
    tex[key] = false;
    local dev = d3d8.get_device();
    local res = rm:GetItemById(id);
    if (dev == nil or res == nil or res.Bitmap == nil or (res.ImageSize or 0) <= 0) then return nil; end
    local tp = ffi.new('IDirect3DTexture8*[1]');
    if (ffi.C.D3DXCreateTextureFromFileInMemoryEx(dev, res.Bitmap, res.ImageSize, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0,
        ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0xFF000000, nil, nil, tp) ~= ffi.C.S_OK) then
        return nil;
    end
    local t = d3d8.gc_safe_release(ffi.cast('IDirect3DTexture8*', tp[0]));
    e = { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)), pack = false };
    tex[key] = e;
    return e;
end

------------------------------------------------------------
-- ACTION INFO (per binding table, rebuilt when it changes)
------------------------------------------------------------
local info = setmetatable({}, { __mode = 'k' });

local function res_of(bd)
    if (bd.kind == 'ma') then return rm:GetSpellById(bd.id or 0); end
    if (bd.kind == 'ja' or bd.kind == 'ws') then return rm:GetAbilityById(bd.id or 0); end
    if (bd.kind == 'item') then return rm:GetItemById(bd.id or 0); end
    return nil;
end

local function icon_of(bd, res)
    if (bd.icon ~= nil and bd.icon ~= '') then
        local id = bd.icon:match('^item:(%d+)$');
        if (id ~= nil) then return tex_item(tonumber(id)); end
        return tex_from_file(bd.icon);
    end
    if (res == nil) then return tex_from_file('misc/command.png'); end
    if (bd.kind == 'ma') then return tex_from_file(('spells/%d.png'):fmt(res.Index)); end
    if (bd.kind == 'ws') then return tex_from_file(('weaponskills/%d.png'):fmt(res.Id)); end
    if (bd.kind == 'ja') then
        if (res.RecastTimerId == 0 or res.RecastTimerId == 254) then return tex_from_file('abilities/1hr.png'); end
        return tex_from_file(('abilities/%d.png'):fmt(res.Id - 0x200));
    end
    if (bd.kind == 'item') then return tex_item(res.Id); end
    return nil;
end

local function get_info(bd)
    local i = info[bd];
    if (i ~= nil) then return i; end
    local res = res_of(bd);
    i = { res = res, icon = icon_of(bd, res) or false,
        label = (bd.label ~= nil and bd.label ~= '') and bd.label or (bd.name or '?'),
        t = 0, usable = true, rem = 0, full = 0, cost = '', cost_ok = true, ready = false };
    info[bd] = i;
    return i;
end

local function item_count(id)
    local inv = mm:GetInventory();
    if (inv == nil) then return 0; end
    local n = 0;
    for _, c in ipairs({ 0, 3, 8, 10, 11, 12, 13, 14, 15, 16 }) do  -- inventory, temporary, wardrobes
        local max = inv:GetContainerCountMax(c) or 0;
        for s = 1, max do
            local it = inv:GetContainerItem(c, s);
            if (it ~= nil and it.Id == id) then n = n + (it.Count or 0); end
        end
    end
    return n;
end

-- Usable now / recast / cost, every 0.2 s per binding.
local function refresh(bd, i, now)
    if (now - i.t < ((bd.kind == 'item') and 1.0 or 0.2)) then return; end
    i.t = now;
    local pl, pt = mm:GetPlayer(), mm:GetParty();
    local res = i.res;
    i.rem, i.full, i.cost, i.cost_ok, i.ready = 0, 0, '', true, false;
    if (bd.kind == 'ma' and res ~= nil) then
        local known = pl ~= nil and pl:HasSpell(res.Index);
        local mp = pt and pt:GetMemberMP(0) or 0;
        local cost = res.ManaCost or 0;
        i.cost = (cost > 0) and tostring(cost) or '';
        i.cost_ok = mp >= cost;
        if (bar ~= nil) then i.rem, i.full = bar.spell_recast(res); end
        i.usable = known and i.cost_ok;
    elseif (bd.kind == 'ja' and res ~= nil) then
        i.usable = pl ~= nil and pl:HasAbility(res.Id);
        if (bar ~= nil) then i.rem, i.full = bar.ability_recast(res); end
    elseif (bd.kind == 'ws' and res ~= nil) then
        local tp = pt and pt:GetMemberTP(0) or 0;
        local known = pl ~= nil and pl:HasAbility(res.Id);
        local was = i.ready_known;
        i.ready = known and tp >= 1000;
        i.ready_known = i.ready;
        if (i.ready and was == false) then i.ready_at = now; end   -- crossed 1000: one soft flash
        i.tp3k = known and tp >= 3000;
        i.usable = known;
        i.ws = true;
    elseif (bd.kind == 'item' and res ~= nil) then
        local n = item_count(res.Id);
        i.cost = tostring(n);
        i.cost_ok = n > 0;
        i.usable = n > 0;
    else
        i.usable = true;
    end
end

------------------------------------------------------------
-- MACROS (tHotBar macro.lua: lines in order, /wait n and trailing <wait n>, wait out an <st> pick)
------------------------------------------------------------
local ST = { ['<st>'] = 799, ['<stpc>'] = 525, ['<stnpc>'] = 18 };  -- GetSubTargetFlags while picking

local function run_lines(lines)
    for idx, line in ipairs(lines) do
        local cmd, wait = nil, nil;
        if (line:sub(1, 6) == '/wait ') then
            wait = tonumber(line:sub(7));
        else
            cmd = line;
            local a = line:find(' <wait %d*%.?%d+>$');
            if (a ~= nil) then
                wait = tonumber(line:match(' <wait (%d*%.?%d+)>$'));
                cmd = line:sub(1, a - 1);
            end
        end
        if (cmd ~= nil and cmd ~= '') then
            AshitaCore:GetChatManager():QueueCommand(-1, cmd);
            if (idx < #lines) then
                for tag, flags in pairs(ST) do
                    if (cmd:find(tag, 1, true)) then
                        local tg = mm:GetTarget();
                        local t_end = os.clock() + 3;
                        while (tg:GetSubTargetFlags() ~= flags and os.clock() < t_end) do coroutine.sleepf(1); end
                        while (tg:GetSubTargetFlags() == flags) do coroutine.sleepf(1); end
                        coroutine.sleepf(1);
                    end
                end
            end
        end
        if (idx < #lines and wait ~= nil) then
            if (wait < 0.1) then coroutine.sleepf(1); else coroutine.sleep(wait); end
        end
    end
end

local flash = {};   -- 'bar:n' -> os.clock() of the last press

function M.activate(bar_id, n)
    for _, b in ipairs(S.bars) do
        if (b.id == bar_id and b.on) then
            local bd = slot_binding(b, n);
            flash[bar_id .. ':' .. n] = os.clock();
            if (bd ~= nil and type(bd.lines) == 'table' and #bd.lines > 0) then
                local lines = {};
                for _, l in ipairs(bd.lines) do lines[#lines + 1] = l; end
                ashita.tasks.once(function () run_lines(lines); end);
            end
            return;
        end
    end
end

------------------------------------------------------------
-- DRAW
------------------------------------------------------------
local V1, V2, UV0, UV1 = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 1, 1 };
local VS = { 0, 0 };
local p_open = { true };

local C = {
    slot   = theme.u32(14, 16, 20, 170),
    empty  = theme.u32(255, 255, 255, 18),
    dim    = theme.u32(8, 10, 12, 150),
    band   = theme.u32(8, 10, 12, 200),
    drain  = theme.u32(0, 0, 0, 150),
    txt    = theme.u32(235, 238, 242),
    key    = theme.u32(200, 205, 215),
    mp     = theme.u32(110, 180, 255),
    bad    = theme.u32(255, 110, 100),
    recast = theme.u32(255, 240, 200),
    wslow  = theme.u32(8, 10, 12, 60),
    drop   = theme.u32(120, 220, 210),
};

local function rect(dl, x1, y1, x2, y2, col, r)
    V1[1], V1[2], V2[1], V2[2] = x1, y1, x2, y2;
    if (r) then dl:AddRectFilled(V1, V2, col, r); else dl:AddRectFilled(V1, V2, col); end
end

local function fmt_t(s)
    if (s >= 60) then
        local m = math.floor(s / 60 + 0.5);
        return (m >= 60) and ('%dh'):fmt(math.floor(m / 60)) or ('%dm'):fmt(m);
    end
    return ('%d'):fmt(math.floor(s + 0.99));
end

local KEYSHOW = { ['^'] = 'C', ['!'] = 'A', ['+'] = 'S', ['@'] = 'W', ['#'] = 'M' };
local function key_label(k)
    if (k == '') then return ''; end
    local w, out = k, '';
    while (#w > 1 and KEYSHOW[w:sub(1, 1)] ~= nil) do out = out .. KEYSHOW[w:sub(1, 1)]; w = w:sub(2); end
    return out .. w:upper();
end

-- text cut to fit w px (cached per text, width and font size)
local fit_cache, fit_n = {}, 0;
local function fit(s, w)
    local key = s .. '\0' .. w .. '\0' .. imgui.GetFontSize();
    local r = fit_cache[key];
    if (r ~= nil) then return r; end
    r = '';
    if ((imgui.CalcTextSize(s) or 0) <= w) then r = s;
    else
        for n = #s - 1, 1, -1 do
            local t = s:sub(1, n);
            if ((imgui.CalcTextSize(t) or 0) <= w) then r = t; break; end
        end
    end
    fit_n = fit_n + 1;
    if (fit_n > 2000) then fit_cache, fit_n = {}, 0; end
    fit_cache[key] = r;
    return r;
end

local editing = false;   -- settings window open: empty slots shown, right-click edits
local ed = nil;          -- slot editor state

local function open_editor(b, n)
    local bd, where = slot_binding(b, n);
    ed = { bar = b, n = n, scope = (where == 'all') and 'all' or 'pal',
        kind = bd and bd.kind or 'ja', id = bd and bd.id or nil, name = bd and bd.name or '',
        lines = { bd and table.concat(bd.lines or {}, '\n') or '' }, label = { bd and bd.label or '' },
        icon = { bd and bd.icon or '' }, key = { slot_key(b, n) }, search = { '' }, mine = true, list = nil };
end

-- per frame: the target's server id (0: none / a player) and the best skillchain level any WS slot would make
local F = { sid = 0, best = 0 };

local SC_ABBR = { Liquefaction = 'LIQ', Induration = 'IND', Detonation = 'DET', Scission = 'SCI', Impaction = 'IMP',
    Reverberation = 'REV', Transfixion = 'TRA', Compression = 'COM', Fusion = 'FUS', Fragmentation = 'FRAG',
    Gravitation = 'GRAV', Distortion = 'DIST', Light = 'LIGHT', Darkness = 'DARK' };
local sc_col = {};
local function sc_colour(name)
    local c = sc_col[name];
    if (c == nil) then
        local el = mobmarks.ELEMENTS[name] and mobmarks.ELEMENTS[name][1] or 'Light';
        local rgb = theme.ELEMENT_RGB[el] or { 255, 255, 255 };
        c = theme.u32(rgb[1], rgb[2], rgb[3]);
        sc_col[name] = c;
    end
    return c;
end

local function frame_target()
    local tg = mm:GetTarget();
    if (tg == nil) then return 0; end
    local idx = tg:GetTargetIndex(tg:GetIsSubTargetActive());
    if (idx == nil or idx == 0 or (idx >= 0x400 and idx < 0x700)) then return 0; end
    local ent = mm:GetEntity();
    if (idx >= 0x700 and ent:GetTrustOwnerTargetIndex(idx) ~= 0) then return 0; end
    return ent:GetServerId(idx) or 0;
end

-- dashes marching round a rect (the ant trail)
local function ant_trail(dl, x1, y1, x2, y2, col, now)
    local w, h = x2 - x1, y2 - y1;
    local per = 2 * (w + h);
    local dash, gap = 6, 4;
    local off = (now * 24) % (dash + gap);
    local function pt(d)
        d = d % per;
        if (d < w) then return x1 + d, y1; end
        d = d - w;
        if (d < h) then return x2, y1 + d; end
        d = d - h;
        if (d < w) then return x2 - d, y2; end
        return x1, y2 - (d - w);
    end
    local d = off;
    while (d < per + off) do
        local a, e = d, math.min(d + dash, per + off);
        -- split at corners: short steps
        local s = a;
        while (s < e) do
            local t = math.min(e, s + 3);
            local ax, ay = pt(s);
            local bx, by = pt(t);
            V1[1], V1[2], V2[1], V2[2] = ax, ay, bx, by;
            dl:AddLine(V1, V2, col, 2);
            s = t;
        end
        d = d + dash + gap;
    end
end

local function draw_slot(dl, b, n, x, y, sz, now)
    local bd = slot_binding(b, n);
    local r = theme.panel_round and math.min(theme.panel_round, sz / 4) or 4;
    if (bd == nil) then
        if (S.show_empty or editing or not S.locked) then
            theme.plate(dl, x, y, x + sz, y + sz, C.slot, 'hotbar');
            rect(dl, x + 3, y + 3, x + sz - 3, y + sz - 3, C.empty, r);
        end
    else
        local i = get_info(bd);
        refresh(bd, i, now);
        theme.plate(dl, x, y, x + sz, y + sz, C.slot, 'hotbar');
        local ic = i.icon or nil;
        local tint = i.usable and 0xFFFFFFFF or 0xFF7A7A7A;
        local ws_low = i.ws and i.usable and not i.ready;      -- WS under 1000 TP: slightly dimmed
        if (ws_low) then tint = 0xFFB4B4B4; end
        local pad = 2;
        local inner = sz - pad * 2;
        local goom = (S.labels ~= 'pack');
        -- goomui labels: the pack's art (above its label strip, measured per icon size) at its own aspect, a text band under it
        local art_h = goom and math.floor(inner * ((ic ~= nil and ic.pack) and ic.art or 0.70) + 0.5) or inner;
        local band_h = goom and (inner - art_h) or 0;
        if (ic ~= nil) then
            if (ic.pack and goom) then
                UV1[1], UV1[2] = 1, ic.art;
                V1[1], V1[2], V2[1], V2[2] = x + pad, y + pad, x + sz - pad, y + pad + art_h;
                dl:AddImage(ic.ptr, V1, V2, UV0, UV1, tint);
                UV1[1], UV1[2] = 1, 1;
            elseif (goom) then
                -- a square picture (item): centred in the art area
                local ox = (inner - art_h) / 2;
                V1[1], V1[2], V2[1], V2[2] = x + pad + ox, y + pad, x + pad + ox + art_h, y + pad + art_h;
                dl:AddImage(ic.ptr, V1, V2, UV0, UV1, tint);
            else
                V1[1], V1[2], V2[1], V2[2] = x + pad, y + pad, x + sz - pad, y + sz - pad;
                dl:AddImage(ic.ptr, V1, V2, UV0, UV1, tint);
            end
        end
        if (not i.usable) then rect(dl, x + pad, y + pad, x + sz - pad, y + sz - pad, C.dim, r);
        elseif (ws_low) then rect(dl, x + pad, y + pad, x + sz - pad, y + sz - pad, C.wslow, r); end
        -- recast: a dark fill draining downward, time left in the middle
        if (S.show_recast and i.rem > 0) then
            local frac = (i.full > 0) and math.min(1, i.rem / i.full) or 1;
            rect(dl, x + pad, y + pad + (sz - pad * 2) * (1 - frac), x + sz - pad, y + sz - pad, C.drain);
            local s = fmt_t(i.rem);
            local tw = imgui.CalcTextSize(s) or 0;
            local ah = (ic ~= nil) and art_h or inner;
            theme.text_outlined(dl, x + (sz - tw) / 2, y + pad + (ah - imgui.GetFontSize()) / 2, C.recast, s);
        end
        -- label band (goomui text) or nothing (pack label / no icon: centered name)
        if (goom or ic == nil) then
            local s = fit(i.label, sz - 4);
            local tw = imgui.CalcTextSize(s) or 0;
            local fs = imgui.GetFontSize();
            if (ic ~= nil and band_h > 0) then
                rect(dl, x + pad, y + pad + art_h, x + sz - pad, y + sz - pad, C.band);
                theme.text_outlined(dl, x + (sz - tw) / 2, y + sz - pad - (band_h + fs) / 2, i.usable and C.txt or C.key, s);
            else
                theme.text_outlined(dl, x + (sz - tw) / 2, y + (sz - fs) / 2, i.usable and C.txt or C.key, s);
            end
        end
        if (S.show_cost and i.cost ~= '') then
            local tw = imgui.CalcTextSize(i.cost) or 0;
            local cy = (band_h > 0) and (y + pad + art_h - imgui.GetFontSize()) or (y + sz - imgui.GetFontSize() - 1);
            theme.text_outlined(dl, x + sz - tw - 3, cy, i.cost_ok and C.mp or C.bad, i.cost);
        end
        -- weapon skill: a soft flash when TP crosses 1000, a gold line on top at 3000
        if (i.ws) then
            if (i.ready_at ~= nil) then
                local a = 1 - (now - i.ready_at) / 0.5;
                if (a > 0) then rect(dl, x, y, x + sz, y + sz, theme.scale_alpha(0xFFFFFFFF, a * 0.35), r);
                else i.ready_at = nil; end
            end
            if (i.tp3k) then rect(dl, x + 3, y + 1, x + sz - 3, y + 3, theme.U.TP_MAX, 1); end
            -- skillchain hint: result chip (top right), window drain (bottom), ant trail on the best one
            local res = i.res;
            local scn, lv, wait, left = nil, nil, nil, nil;
            if (F.sid ~= 0 and res ~= nil and S.sc_hints ~= false) then scn, lv, wait, left = mobmarks.chain(F.sid, res.Id); end
            if (scn ~= nil) then
                local col = sc_colour(scn);
                local a = (wait > 0) and 0.45 or 1;
                local t = (SC_ABBR[scn] or scn) .. ((lv >= 4) and '+' or '');
                local tw, fs = imgui.CalcTextSize(t) or 0, imgui.GetFontSize();
                local cx2 = x + sz - 2;
                rect(dl, cx2 - tw - 6, y + 2, cx2, y + 2 + fs, theme.scale_alpha(col, a * 0.9), 3);
                V1[1], V1[2] = cx2 - tw - 3, y + 2;
                dl:AddText(V1, theme.scale_alpha(0xFF101010, a), t);
                local frac = (wait > 0) and 1 or math.min(1, left / 6.3);
                rect(dl, x + 2, y + sz - 4, x + 2 + (sz - 4) * frac, y + sz - 1, theme.scale_alpha(col, a));
                if (wait <= 0 and i.ready and lv >= F.best) then ant_trail(dl, x, y, x + sz, y + sz, col, now); end
            end
        end
    end
    if (S.show_keys) then
        local k = key_label(slot_key(b, n));
        if (k ~= '') then theme.text_outlined(dl, x + 3, y + 1, C.key, k); end
    end
    local ft = flash[b.id .. ':' .. n];
    if (ft ~= nil) then
        local a = 1 - (now - ft) / 0.25;
        if (a > 0) then rect(dl, x, y, x + sz, y + sz, theme.scale_alpha(0xFFFFFFFF, a * 0.45), r);
        else flash[b.id .. ':' .. n] = nil; end
    end
end

local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground,
    ImGuiWindowFlags_NoSavedSettings);
local WPAD = { 4, 4 };
local moved = {};

-- shift-drag state: drag = { b, n, bd, scope } while held; drop = slot under the mouse this frame
local drag, drop = nil, nil;

-- move drag's binding onto drop, in the same store it came from (palette or all-palettes);
-- whatever drop held in that store goes back to drag's slot
local function move_slot(d, t)
    local function store(b) if (d.scope == 'all') then return all_store(b).slots; end local js = job_store(b); return js.pals[js.pal].slots; end
    local from, to = store(d.b), store(t.b);
    local fk, tk = tostring(d.n), tostring(t.n);
    local mine, theirs = from[fk], to[tk];
    if (mine == nil) then return; end
    to[tk], from[fk] = mine, theirs;
    save();
end

local function slot_input(dl, b, n, x, y, sz)
    -- clicks: left fires / edits (settings open), right edits. Unlocked: none, so a drag anywhere moves the bar.
    if (S.locked) then
        imgui.SetCursorScreenPos({ x, y });
        VS[1], VS[2] = sz, sz;
        if (imgui.InvisibleButton(('##hbs%d_%d'):fmt(b.id, n), VS)) then
            if (drag ~= nil) then
                -- released on its own slot: a cancelled move, not a click
            elseif (editing) then open_editor(b, n); else M.activate(b.id, n); end
        end
        if (imgui.IsItemHovered() and imgui.IsMouseClicked(1)) then open_editor(b, n); end
        -- shift + drag a bound slot: move / swap it (any bar)
        if (drag == nil and imgui.IsItemActive() and imgui.GetIO().KeyShift and imgui.IsMouseDragging(0)) then
            local bd, scope = slot_binding(b, n);
            if (bd ~= nil) then drag = { b = b, n = n, bd = bd, scope = scope }; end
        end
    end
    if (drag ~= nil) then
        local mx, my = imgui.GetMousePos();
        if (mx >= x and mx < x + sz and my >= y and my < y + sz) then
            drop = { b = b, n = n };
            rect(dl, x + 1, y + 1, x + sz - 1, y + sz - 1, C.drop, 4);
        end
        if (drag.b == b and drag.n == n) then
            dl:AddRectFilled({ x, y }, { x + sz, y + sz }, 0x99000000, 4);
        end
    end
end

local draw_cross;

local function draw_bar(b, now)
    if (b.cross) then return draw_cross(b, now); end
    local sc = tonumber(b.scale) or 1.0;
    local sz, gap = theme.px((b.size or 48) * sc), theme.px((b.gap or 4) * sc);
    local nr, nc = b.rows, b.cols;
    if (b.vertical) then nr, nc = b.cols, b.rows; end
    local w, h = nc * sz + (nc - 1) * gap, nr * sz + (nr - 1) * gap;
    local flags = FLAGS;
    if (S.locked) then flags = bit.bor(flags, ImGuiWindowFlags_NoMove); end
    if (b.force or not moved[b.id]) then
        V1[1], V1[2] = b.x, b.y;
        imgui.SetNextWindowPos(V1, ImGuiCond_Always);
        b.force = nil;
    end
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, WPAD);
    p_open[1] = true;
    local fpush = false;
    if (imgui.Begin('##goomui_hb_' .. b.id, p_open, flags)) then
        fpush = theme.font_push(sc);
        local wx, wy = imgui.GetWindowPos();
        local dl = imgui.GetWindowDrawList();
        local x0, y0 = imgui.GetCursorScreenPos();
        VS[1], VS[2] = w, h;
        imgui.Dummy(VS);
        for n = 1, b.rows * b.cols do
            local r, c = math.floor((n - 1) / b.cols), (n - 1) % b.cols;
            if (b.vertical) then r, c = c, r; end
            local x, y = x0 + c * (sz + gap), y0 + r * (sz + gap);
            draw_slot(dl, b, n, x, y, sz, now);
            slot_input(dl, b, n, x, y, sz);
        end
        if (not S.locked) then
            -- moved by dragging the window: keep it, save on release
            local nx, ny = math.floor(wx + 0.5), math.floor(wy + 0.5);
            if (nx ~= b.x or ny ~= b.y) then b.x, b.y = nx, ny; moved[b.id] = 'drag'; end
            if (moved[b.id] == 'drag' and imgui.IsMouseReleased(0)) then moved[b.id] = true; save(); end
            theme.text_outlined(dl, wx + 2, wy - imgui.GetFontSize() - 2, C.key, b.name .. '  - drag');
        end
        if (not moved[b.id]) then moved[b.id] = true; end
    end
    theme.font_pop(fpush);
    imgui.End();
    imgui.PopStyleVar(1);
end

-- Crossbar: two halves (left L2 side, right R2 side), each a dpad diamond and a face diamond (tCrossBar classic).
-- Idle: L2 set left, R2 set right. A combo shows its set on its side (1, 3, 5 left; 2, 4, 6 right), the other dims.
local CROSS_SIDE = { 1, 2, 1, 2, 1, 2 };
local XY = {};   -- element i -> { col, row } in units of o: up (1,0), right (2,1), down (1,2), left (0,1)
XY[1], XY[2], XY[3], XY[4] = { 1, 0 }, { 2, 1 }, { 1, 2 }, { 0, 1 };

draw_cross = function (b, now)
    local mode = pad.mode();
    local idle = b.idle or 'show';
    if (mode == 0 and idle == 'hide' and S.locked and not editing) then return; end
    local sc = tonumber(b.scale) or 1.0;
    local sz, gap = theme.px((b.size or 48) * sc), theme.px((b.gap or 4) * sc);
    local o = math.floor(sz * 1.3 + gap + 0.5);         -- diamond centre -> element centre
    local cw = 2 * o + sz;                               -- one diamond
    local cgap = math.floor(sz * 0.5 + 0.5);             -- dpad diamond -> face diamond
    local hw = 2 * cw + cgap;                            -- one half
    local hgap = math.floor(sz * 0.9 + 0.5);             -- left half -> right half
    local fs = math.floor(imgui.GetFontSize() * sc + 0.5);   -- text is pushed to this size inside the window
    local top = fs + 4;
    local w, h = 2 * hw + hgap, top + cw;
    local flags = FLAGS;
    if (S.locked) then flags = bit.bor(flags, ImGuiWindowFlags_NoMove); end
    if (b.force or not moved[b.id]) then
        V1[1], V1[2] = b.x, b.y;
        imgui.SetNextWindowPos(V1, ImGuiCond_Always);
        b.force = nil;
    end
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, WPAD);
    p_open[1] = true;
    local fpush = false;
    if (imgui.Begin('##goomui_hb_' .. b.id, p_open, flags)) then
        fpush = theme.font_push(sc);
        local wx, wy = imgui.GetWindowPos();
        local dl = imgui.GetWindowDrawList();
        local x0, y0 = imgui.GetCursorScreenPos();
        VS[1], VS[2] = w, h;
        imgui.Dummy(VS);
        local sets = { 1, 2 };
        if (mode ~= 0) then sets[CROSS_SIDE[mode]] = mode; end
        local dev = pad.device();
        local js = job_store(b);
        for side = 1, 2 do
            local set = sets[side];
            local hx, hy = x0 + (side - 1) * (hw + hgap), y0 + top;
            local live = (mode == set) or (mode == 0 and idle ~= 'faint');
            -- set chip above the half: combo name (+ palette on the left one when there are several)
            local t = pad.SET_NAMES[set];
            if (side == 1 and #js.pals > 1) then t = t .. '  ' .. js.pals[js.pal].name; end
            local tw = imgui.CalcTextSize(t) or 0;
            local cx = hx + (hw - tw) / 2;
            if (mode == set) then rect(dl, cx - 5, y0, cx + tw + 5, y0 + fs + 2, theme.scale_alpha(C.drop, 0.85), 3); end
            if (mode == set) then V1[1], V1[2] = cx, y0 + 1; dl:AddText(V1, 0xFF101010, t);   -- dark on the chip, no outline
            else theme.text_outlined(dl, cx, y0 + 1, C.key, t); end
            for cl = 0, 1 do
                local dx = hx + cl * (cw + cgap);
                -- centre mark: a small plus for the dpad, four dots for the face buttons
                local mx, my, m = dx + o + sz / 2, hy + o + sz / 2, math.max(3, math.floor(sz * 0.14));
                if (cl == 0) then
                    rect(dl, mx - m * 2, my - 1, mx + m * 2, my + 1, C.empty);
                    rect(dl, mx - 1, my - m * 2, mx + 1, my + m * 2, C.empty);
                else
                    for k = 1, 4 do
                        local px, py = mx + (XY[k][1] - 1) * m * 2, my + (XY[k][2] - 1) * m * 2;
                        rect(dl, px - 2, py - 2, px + 2, py + 2, C.empty, 2);
                    end
                end
                for k = 1, 4 do
                    local i = cl * 4 + k;
                    local n = (set - 1) * 8 + i;
                    local x, y = dx + XY[k][1] * o, hy + XY[k][2] * o;
                    draw_slot(dl, b, n, x, y, sz, now);
                    if (S.show_keys and cl == 1) then theme.text_outlined(dl, x + 3, y + 1, C.key, dev.face[k]); end
                    if (not live) then rect(dl, x, y, x + sz, y + sz, C.dim, 4); end
                    slot_input(dl, b, n, x, y, sz);
                end
            end
        end
        if (not S.locked) then
            local nx, ny = math.floor(wx + 0.5), math.floor(wy + 0.5);
            if (nx ~= b.x or ny ~= b.y) then b.x, b.y = nx, ny; moved[b.id] = 'drag'; end
            if (moved[b.id] == 'drag' and imgui.IsMouseReleased(0)) then moved[b.id] = true; save(); end
            theme.text_outlined(dl, wx + 2, wy - fs - 2, C.key, b.name .. '  - drag');
        end
        if (not moved[b.id]) then moved[b.id] = true; end
    end
    theme.font_pop(fpush);
    imgui.End();
    imgui.PopStyleVar(1);
end

------------------------------------------------------------
-- SLOT EDITOR (right-click a slot, or click it while the settings window is open)
------------------------------------------------------------
local KINDS = { { 'ja', 'Ability' }, { 'ma', 'Spell' }, { 'ws', 'Weapon skill' }, { 'item', 'Item' }, { 'cmd', 'Command' } };
local TARGETS = { '<t>', '<st>', '<me>', '<stpc>', '<stnpc>', '<bt>', '<stal>' };
local CMD = { ja = '/ja', ma = '/ma', ws = '/ws', item = '/item' };
local lists = {};   -- kind -> sorted { name, id, res } of every action of that kind

local function build_list(kind)
    if (lists[kind] ~= nil) then return lists[kind]; end
    local out, seen = {}, {};
    local function add(res, id)
        local nm = res and res.Name and res.Name[1];
        if (nm ~= nil and nm ~= '' and nm ~= '.' and not seen[nm]) then
            seen[nm] = true;
            out[#out + 1] = { name = nm, id = id, res = res, low = nm:lower() };
        end
    end
    if (kind == 'ma') then
        for i = 1, 0x400 do add(rm:GetSpellById(i), i); end
    elseif (kind == 'ws') then
        for i = 1, 0x1FF do add(rm:GetAbilityById(i), i); end
    elseif (kind == 'ja') then
        for i = 0x200, 0x600 do add(rm:GetAbilityById(i), i); end
    elseif (kind == 'item') then
        -- carried items only (every item would be ~30k rows): inventory, temporary, wardrobes
        local inv = mm:GetInventory();
        for _, c in ipairs({ 0, 3, 8, 10, 11, 12, 13, 14, 15, 16 }) do
            for s = 1, (inv and inv:GetContainerCountMax(c) or 0) do
                local it = inv:GetContainerItem(c, s);
                if (it ~= nil and it.Id ~= 0 and it.Id ~= 65535) then add(rm:GetItemById(it.Id), it.Id); end
            end
        end
        lists[kind] = nil;   -- inventory changes: rebuilt each open
    end
    table.sort(out, function (a, b) return a.low < b.low; end);
    if (kind ~= 'item') then lists[kind] = out; end
    return out;
end

local function knows(kind, e)
    local pl = mm:GetPlayer();
    if (pl == nil) then return false; end
    if (kind == 'ma') then return pl:HasSpell(e.res.Index); end
    if (kind == 'ja' or kind == 'ws') then return pl:HasAbility(e.id); end
    return true;
end

local function default_lines(kind, e, target)
    if (kind == 'ws') then return ('/ws "%s" %s'):fmt(e.name, target); end
    return ('%s "%s" %s'):fmt(CMD[kind], e.name, target);
end

local function default_target(kind, e)
    if (kind == 'ws') then return '<t>'; end
    local t = e.res and e.res.Targets or 0;
    return (bit.band(t, 0xFC) ~= 0) and '<t>' or '<me>';
end

local function ed_save()
    local b = ed.bar;
    local lines = {};
    for l in (ed.lines[1] or ''):gmatch('[^\r\n]+') do lines[#lines + 1] = l; end
    local store = (ed.scope == 'all') and all_store(b).slots or job_store(b).pals[job_store(b).pal].slots;
    if (#lines == 0) then
        store[tostring(ed.n)] = nil;
    else
        store[tostring(ed.n)] = { kind = ed.kind, id = ed.id, name = ed.name, lines = lines,
            label = ed.label[1] ~= '' and ed.label[1] or nil, icon = ed.icon[1] ~= '' and ed.icon[1] or nil };
    end
    if (b.cross) then save(); return; end
    -- key: '' = none; the default (keyrows) is kept when unchanged
    local k = ed.key[1] or '';
    b.keys = b.keys or {};
    b.keys[tostring(ed.n)] = nil;                                       -- back to the default row key ...
    if (k ~= slot_key(b, ed.n)) then b.keys[tostring(ed.n)] = k; end    -- ... unless typed otherwise
    save();
    rebind();
end

local ED_FLAGS = bit.bor(ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings);

local function draw_editor()
    if (ed == nil) then return; end
    local nc, nv = W.style_push();
    imgui.SetNextWindowSize({ theme.px(460), theme.px(520) }, ImGuiCond_Appearing);
    local open = { true };
    local title = ('%s - slot %d'):fmt(ed.bar.name, ed.n);
    if (ed.bar.cross) then
        local set, i = math.floor((ed.n - 1) / 8) + 1, (ed.n - 1) % 8 + 1;
        local d = pad.device();
        title = ('%s - %s + %s'):fmt(ed.bar.name, pad.SET_NAMES[set] or '?', (i <= 4) and d.macros[i] or d.face[i - 4]);
    end
    if (imgui.Begin(title .. '###goomui_hb_edit', open, ED_FLAGS)) then
        local lw = imgui.CalcTextSize('Search') + imgui.GetFontSize() * 2;
        local pick = W.choice_row('Save to', { { 'pal', 'This palette (' .. job_abbr() .. ')' }, { 'all', 'All jobs' } },
            ed.scope, 'hbe_scope', lw);
        if (pick ~= nil) then ed.scope = pick; end
        pick = W.choice_row('Type', KINDS, ed.kind, 'hbe_kind', lw);
        if (pick ~= nil and pick ~= ed.kind) then ed.kind = pick; ed.list = nil; end

        if (ed.kind ~= 'cmd') then
            W.row_label('Search', lw);
            imgui.PushItemWidth(-imgui.GetFontSize() * 7);
            imgui.InputText('##hbe_search', ed.search, 64);
            imgui.PopItemWidth();
            imgui.SameLine();
            local m = { ed.mine };
            if (imgui.Checkbox('Known only##hbe_mine', m)) then ed.mine = m[1]; end
            W.tip('Off: every action of this type, known or not (Imperator without the sword on). '
                .. 'The game decides when it can be used.');
            local list = build_list(ed.kind);
            local q = (ed.search[1] or ''):lower();
            imgui.BeginChild('##hbe_list', { 0, theme.px(200) }, ((ashita.interface_version or 0) >= 4.3) and ImGuiChildFlags_Borders or true);
            local shown = 0;
            for _, e in ipairs(list) do
                if ((q == '' or e.low:find(q, 1, true)) and (not ed.mine or knows(ed.kind, e))) then
                    shown = shown + 1;
                    if (shown > 400) then imgui.TextDisabled('... type to narrow'); break; end
                    if (imgui.Selectable(e.name .. '##hbe_' .. e.id, ed.id == e.id)) then
                        ed.id, ed.name = e.id, e.name;
                        ed.lines[1] = default_lines(ed.kind, e, default_target(ed.kind, e));
                    end
                end
            end
            if (shown == 0) then imgui.TextDisabled(ed.mine and 'None known: untick Known only' or 'No match'); end
            imgui.EndChild();
            if (ed.id ~= nil) then
                imgui.TextDisabled('Target:');
                for _, t in ipairs(TARGETS) do
                    imgui.SameLine();
                    if (imgui.SmallButton(t .. '##hbe_t')) then
                        ed.lines[1] = (ed.lines[1] or ''):gsub('<[%w]+>%s*$', t, 1);
                    end
                end
            end
        else
            ed.id, ed.name = nil, (ed.label[1] ~= '' and ed.label[1]) or 'Command';
        end

        imgui.TextDisabled('Lines (one command each; /wait 2 or a trailing <wait 2> pauses)');
        imgui.InputTextMultiline('##hbe_lines', ed.lines, 4096, { -1, theme.px(80) });
        W.row_label('Label', lw);
        imgui.InputText('##hbe_label', ed.label, 32);
        W.tip('Empty: the action\'s name.');
        W.row_label('Icon', lw);
        imgui.InputText('##hbe_icon', ed.icon, 128);
        W.tip('Empty: from the action. Else a file under config/addons/goomui/icons (spells/1.png) or item:<id>.');
        if (not ed.bar.cross) then
            W.row_label('Key', lw);
            imgui.InputText('##hbe_key', ed.key, 16);
            W.tip('Ashita bind keys: 1, ^1 = Ctrl+1, !1 = Alt+1, +1 = Shift+1, @1 = Win+1. Empty: no key.');
        end

        imgui.Separator();
        if (imgui.Button('Save##hbe_save')) then ed_save(); ed = nil; end
        imgui.SameLine();
        if (imgui.Button('Clear slot##hbe_clear')) then ed.lines[1] = ''; ed_save(); ed = nil; end
        imgui.SameLine();
        if (imgui.Button('Cancel##hbe_cancel')) then ed = nil; end
    end
    imgui.End();
    W.style_pop(nc, nv);
    if (not open[1]) then ed = nil; end
end

------------------------------------------------------------
-- MODULE API
------------------------------------------------------------
function M.set_bar(b) bar = b; end

-- Character switch / load: this character's file, its keys.
function M.reload()
    load_file();
    info = setmetatable({}, { __mode = 'k' });
    for _, b in ipairs(S.bars) do b.force = true; end
    rebind();
end

function M.unload() unbind_all(); pad.set(nil); end

-- the controller drives the first crossbar that is on
local pad_bar = nil;
local function cross_macro(set, i) if (pad_bar ~= nil) then M.activate(pad_bar.id, (set - 1) * 8 + i); end end
local function cross_pal(dir)
    if (pad_bar == nil) then return; end
    local js = job_store(pad_bar);
    js.pal = (js.pal - 1 + dir) % #js.pals + 1;
    save();
end

function M.render(settings_open)
    editing = settings_open == true;
    local pl = mm:GetPlayer();
    if (pl == nil or pl:GetLoginStatus() ~= 2) then return; end
    if (loaded_path ~= file_path()) then M.reload(); end
    local now = os.clock();
    F.sid, F.best = (S.sc_hints ~= false) and frame_target() or 0, 0;
    if (F.sid ~= 0) then
        local pt = mm:GetParty();
        if ((pt and pt:GetMemberTP(0) or 0) >= 1000) then
            for _, b in ipairs(S.bars) do
                if (b.on) then
                    for n = 1, b.rows * b.cols do
                        local bd = slot_binding(b, n);
                        if (bd ~= nil and bd.kind == 'ws') then
                            local _, lv, wait = mobmarks.chain(F.sid, bd.id or 0);
                            if (lv ~= nil and wait <= 0 and lv > F.best) then F.best = lv; end
                        end
                    end
                end
            end
        end
    end
    local cb = nil;
    for _, b in ipairs(S.bars) do if (b.on and b.cross) then cb = b; break; end end
    if (cb ~= pad_bar) then pad_bar = cb; pad.set(cb, cross_macro, cross_pal); end
    drop = nil;
    for _, b in ipairs(S.bars) do
        if (b.on) then draw_bar(b, now); end
    end
    if (drag ~= nil) then
        if (not S.locked) then
            drag = nil;
        else
            local mx, my = imgui.GetMousePos();
            local fl = imgui.GetForegroundDrawList();
            local lb = drag.bd.label or drag.bd.name or '?';
            theme.text_outlined(fl, mx + 14, my + 4, C.drop, lb);
            if (imgui.IsMouseReleased(0)) then
                if (drop ~= nil and (drop.b ~= drag.b or drop.n ~= drag.n)) then move_slot(drag, drop); end
                drag = nil;
            end
        end
    end
    draw_editor();
end

-- /goomui hb <bar id> <slot> | /goomui hb pal <bar id|name> next|prev|<name>
function M.command(args)
    local a = args[3] and args[3]:lower() or nil;
    if (a == 'pal') then
        local who, what = args[4], args[5];
        for _, b in ipairs(S.bars) do
            if (tostring(b.id) == who or (who ~= nil and b.name:lower() == who:lower())) then
                local js = job_store(b);
                if (what == 'next') then js.pal = js.pal % #js.pals + 1;
                elseif (what == 'prev') then js.pal = (js.pal - 2) % #js.pals + 1;
                else
                    for i, p in ipairs(js.pals) do if (what ~= nil and p.name:lower() == what:lower()) then js.pal = i; end end
                end
                save();
                return ('%s: palette %s'):fmt(b.name, js.pals[js.pal].name);
            end
        end
        return 'hb pal <bar id or name> next | prev | <palette name>';
    end
    local id, n = tonumber(args[3]), tonumber(args[4]);
    if (id ~= nil and n ~= nil) then M.activate(id, n); return nil; end
    return 'hb <bar id> <slot> | hb pal <bar> next | prev | <name>';
end

------------------------------------------------------------
-- SETTINGS PAGE (modules/gui.lua: Hotbars)
------------------------------------------------------------
local name_buf = {};

local function int_slider(label, t, key, lo, hi, after)
    local v = { t[key] };
    local changed = imgui.SliderFloat(label, v, lo, hi, '%.0f', ImGuiSliderFlags_AlwaysClamp);
    if (changed) then t[key] = math.floor(v[1] + 0.5); if (after) then after(); end end
    if (W.released(changed)) then save(); rebind(); end
end

local function check(label, t, key, after)
    local v = { t[key] == true };
    if (imgui.Checkbox(label, v)) then t[key] = v[1]; if (after) then after(); end save(); end
end

function M.page()
    W.section('Hotbars', 'Right-click a slot to bind it (or click it while this window is open). Shift-drag a slot onto another to move or swap it (locked). Unlock to drag bars.');
    check('Lock position##hb_lock', S, 'locked');
    check('Key on each slot##hb_keys', S, 'show_keys');
    check('Cost (MP / item count)##hb_cost', S, 'show_cost');
    check('Recast##hb_recast', S, 'show_recast');
    check('Show empty slots##hb_empty', S, 'show_empty');
    check('Skillchain hints##hb_sc', S, 'sc_hints');
    W.tip('On weapon skills, for your target: the skillchain it would make (chip, dim until the window opens), the '
        .. 'window draining along the bottom, and a marching border on the highest-level one while you have 1000 TP. '
        .. 'Under 1000 TP weapon skills sit slightly dimmed; a gold line on top at 3000.');
    W.tip('Off: empty slots only while this window is open or the bars are unlocked.');
    local x = imgui.CalcTextSize('Labels') + imgui.GetFontSize() * 2;
    local pick = W.choice_row('Labels', { { 'goomui', 'goomui text' }, { 'pack', 'Icon\'s own' } }, S.labels, 'hb_labels', x);
    W.tip('goomui text: the icon\'s art with the name in goomui\'s font under it. Icon\'s own: the pack\'s label strip.');
    if (pick ~= nil) then S.labels = pick; save(); end
    imgui.TextDisabled(('Icons: %s'):fmt(icon_dir()));

    for idx, b in ipairs(S.bars) do
        imgui.PushID('hb_bar_' .. b.id);
        W.section(('%s  (bar %d)'):fmt(b.name, b.id));
        name_buf[b.id] = name_buf[b.id] or { b.name };
        imgui.PushItemWidth(imgui.GetFontSize() * 10);
        if (imgui.InputText('Name', name_buf[b.id], 32) and name_buf[b.id][1] ~= '') then b.name = name_buf[b.id][1]; end
        if (imgui.IsItemDeactivatedAfterEdit()) then save(); end
        imgui.PopItemWidth();
        if (b.cross) then
            check('On', b, 'on');
            W.tip('Hold L2 / R2 (or both, or double tap) and press a dpad or face button. Holding L2 + L1 / R2 + R1 '
                .. 'switches palette. Only the first crossbar that is on takes the controller.');
            local lx = imgui.CalcTextSize('Controller') + imgui.GetFontSize() * 2;
            local opts = {};
            for _, k in ipairs(pad.ORDER) do opts[#opts + 1] = { k, pad.DEVICES[k].name }; end
            local pick = W.choice_row('Controller', opts, b.device, 'hb_dev' .. b.id, lx);
            if (pick ~= nil) then b.device = pick; save(); end
            W.tip('DualSense works for most DirectInput pads, Xbox for most XInput pads (as in tCrossBar).');
            pick = W.choice_row('When idle', { { 'show', 'Show' }, { 'faint', 'Dim' }, { 'hide', 'Hide' } }, b.idle or 'show', 'hb_idle' .. b.id, lx);
            if (pick ~= nil) then b.idle = pick; save(); end
            check('Double tap sets (L2 x2, R2 x2)', b, 'dbl_tap');
            check('R2 > L2 set', b, 'priority');
            W.tip('On: holding R2 then L2 is its own set. Off: it shows the L2 > R2 set.');
            check('Triggers to the game in inventory / bank', b, 'inv_pass');
            local tv = { b.tap or 0.4 };
            if (imgui.SliderFloat('Double tap time', tv, 0.1, 1.5, '%.2f s', ImGuiSliderFlags_AlwaysClamp)) then b.tap = tv[1]; end
            if (W.released(false)) then save(); end
        else
            check('On', b, 'on', rebind);
            imgui.SameLine();
            check('Vertical', b, 'vertical');
            imgui.SameLine();
            check('Default keys', b, 'keyrows', rebind);
            W.tip('Row 1: 1-0, row 2: Ctrl, 3: Alt, 4: Shift, 5: Win. A slot\'s own key (slot editor) wins.');
            int_slider('Rows', b, 'rows', 1, 12);
            int_slider('Columns', b, 'cols', 1, 12);
        end
        local sv = { tonumber(b.scale) or 1.0 };
        if (imgui.SliderFloat('Scale', sv, 0.5, 2.0, '%.2f', ImGuiSliderFlags_AlwaysClamp)) then b.scale = sv[1]; end
        if (W.released(false)) then save(); end
        W.tip('Slots, gaps and text together. 1.00 = 48 px slots.');
        int_slider('Gap', b, 'gap', 0, 20);

        -- palettes (this job)
        local js = job_store(b);
        imgui.TextDisabled(('Palettes (%s):'):fmt(job_abbr()));
        for i, p in ipairs(js.pals) do
            imgui.SameLine();
            if (W.choice(p.name, js.pal == i, 'hb_pal' .. i)) then js.pal = i; save(); end
        end
        imgui.SameLine();
        if (imgui.SmallButton('+##hb_paladd')) then
            js.pals[#js.pals + 1] = { name = 'Palette ' .. (#js.pals + 1), slots = {} };
            js.pal = #js.pals;
            save();
        end
        W.tip(('Switch: /goomui hb pal %d next | prev | <name>  (bind it to a key: /bind ^up /goomui hb pal %d prev)')
            :fmt(b.id, b.id));
        local pn = { js.pals[js.pal].name };
        imgui.PushItemWidth(imgui.GetFontSize() * 10);
        if (imgui.InputText('Palette name', pn, 32) and pn[1] ~= '') then js.pals[js.pal].name = pn[1]; end
        if (imgui.IsItemDeactivatedAfterEdit()) then save(); end
        imgui.PopItemWidth();
        if (#js.pals > 1) then
            imgui.SameLine();
            if (imgui.SmallButton('Delete palette')) then table.remove(js.pals, js.pal); js.pal = 1; save(); end
        end

        if (#S.bars > 1) then
            if (imgui.SmallButton('Delete bar')) then
                table.remove(S.bars, idx);
                save(); rebind();
                imgui.PopID();
                break;
            end
        end
        imgui.PopID();
    end

    W.section('New bar');
    if (imgui.Button('Add 1 x 10')) then
        S.bars[#S.bars + 1] = new_bar(S.next_id, 'Bar ' .. S.next_id, 1, 10, false); S.next_id = S.next_id + 1; save();
    end
    imgui.SameLine();
    if (imgui.Button('Add 4 x 1 (items)')) then
        local b = new_bar(S.next_id, 'Items', 4, 1, false); S.next_id = S.next_id + 1;
        S.bars[#S.bars + 1] = b; save();
    end
    imgui.SameLine();
    if (imgui.Button('Add crossbar')) then
        S.bars[#S.bars + 1] = new_cross(S.next_id); S.next_id = S.next_id + 1; save();
    end
end

return M;
