--[[
* goomui: hotbar set-up windows (modules/hotbar.lua draws and runs the bars).
*   Action library: stays open; pick a slot (click it, or a combo + button in controller bind mode), then click an
*     action, or drag one onto any slot. Yours (known / carried) or All; abilities, weapon skills, spells, items,
*     shared macros. Saves to the palette, the job, all jobs or the pet that is out.
*   Slot editor: lines, target, label, icon, key, layer; a shared macro is edited once for every slot using it.
*   Icon picker: the pack's pictures by folder, named from their ids.
*   Keybinds: every key of a bar, with conflicts (another goomui slot: red; bound by something else in Ashita: amber).
*   Key capture: press the key combination (Esc cancels).
*
* Sources:
*   id ranges, Yours = HasSpell(index) / HasAbility(id), /ja for every ability, default target <t> when
*   Targets & 0xFC else <me> ............................................ tHotBar bindinggui.lua (Thorny, MIT)
*   key_data event: e.key (DirectInput key), e.down, e.blocked ........... Ashita example addon (atom0s)
*   IKeyboard:D2S / S2D, IsBound ......................................... Ashita SDK annotations IInputManager.lua
*   ashita.fs.get_directory(path, mask) -> file names ..................... Ashita fs annotations, tHotBar configgui.lua
*   DirectInput key codes (modifiers 0x1D/0x9D ctrl, 0x2A/0x36 shift, 0x38/0xB8 alt, 0xDB/0xDC win, 0xDD apps,
*   0x01 escape) ......................................................... dinput.h DIK_* constants
*   library layout (Yours / All, categories, drag to slot, shared macros) .. XIUI+ action bar docs
--]]

require('common');
local bit   = require('bit');
local imgui = require('imgui');
local theme = require('modules/theme');
local W     = require('modules/widgets');
local pad   = require('modules/pad');

local U = {};
local H = nil;   -- hotbar internals (hotbar.lua)

local mm = AshitaCore:GetMemoryManager();
local rm = AshitaCore:GetResourceManager();

local BORDER = ((ashita.interface_version or 0) >= 4.3) and ImGuiChildFlags_Borders or true;
local WFLAGS = ImGuiWindowFlags_NoCollapse;

function U.init(h) H = h; end

------------------------------------------------------------
-- NAMES
------------------------------------------------------------
local DIRS = { 'Up', 'Right', 'Down', 'Left' };

function U.slot_title(b, n)
    if (b == nil) then return '-'; end
    if (b.cross) then
        local set, i = math.floor((n - 1) / 8) + 1, (n - 1) % 8 + 1;
        local btn = (i <= 4) and ('Dpad ' .. DIRS[i]) or pad.face_label(i - 4);
        return ('%s: %s + %s'):fmt(b.name, pad.SET_NAMES[set] or '?', btn);
    end
    local k = H.slot_key(b, n);
    if (k ~= '') then return ('%s: slot %d [%s]'):fmt(b.name, n, H.key_label(k)); end
    return ('%s: slot %d'):fmt(b.name, n);
end

function U.layer_name(where)
    if (where == 'pet') then return 'pet ' .. (H.pet() or '?'); end
    if (where == 'job') then return H.ctx_key() .. ', all palettes'; end
    if (where == 'all') then return 'all jobs'; end
    return 'palette';
end

local function scope_items()
    local t = { { 'pal', 'Palette' }, { 'job', 'Job (' .. H.ctx_key() .. ')' }, { 'all', 'All jobs' } };
    if (H.pet() ~= nil) then t[#t + 1] = { 'pet', 'Pet (' .. H.pet() .. ')' }; end
    return t;
end
local function scope_ok(s) return s ~= 'pet' or H.pet() ~= nil; end

------------------------------------------------------------
-- ACTION LISTS
------------------------------------------------------------
local CMD = { ja = '/ja', ma = '/ma', ws = '/ws', item = '/item' };
local TARGETS = { '<t>', '<st>', '<me>', '<stpc>', '<stnpc>', '<bt>', '<stal>' };
local CARRIED = { 0, 3, 8, 10, 11, 12, 13, 14, 15, 16 };   -- inventory, temporary, wardrobes 1-8

local lists = {};   -- kind -> sorted { name, low, id, res }

local function rname(res)
    local nm = res and res.Name and res.Name[1];
    if (nm == nil or nm == '' or nm == '.') then return nil; end
    return nm;
end

local function sort_list(out) table.sort(out, function (a, b) return a.low < b.low; end); end

local function build_list(kind)
    if (lists[kind] ~= nil) then return lists[kind]; end
    local out, seen = {}, {};
    local function add(res, id)
        local nm = rname(res);
        if (nm ~= nil and not seen[nm]) then
            seen[nm] = true;
            out[#out + 1] = { name = nm, low = nm:lower(), id = id, res = res };
        end
    end
    if (kind == 'ma') then for i = 1, 0x400 do add(rm:GetSpellById(i), i); end
    elseif (kind == 'ws') then for i = 1, 0x1FF do add(rm:GetAbilityById(i), i); end
    elseif (kind == 'ja') then for i = 0x200, 0x600 do add(rm:GetAbilityById(i), i); end end
    sort_list(out);
    lists[kind] = out;
    return out;
end

-- carried items (inventory changes: rebuilt every 2 s while shown)
local carried = { t = -10, list = {} };
local function carried_items()
    local now = os.clock();
    if (now - carried.t < 2) then return carried.list; end
    carried.t = now;
    local out, seen = {}, {};
    local inv = mm:GetInventory();
    for _, c in ipairs(CARRIED) do
        for s = 1, (inv and inv:GetContainerCountMax(c) or 0) do
            local it = inv:GetContainerItem(c, s);
            if (it ~= nil and it.Id ~= 0 and it.Id ~= 65535 and not seen[it.Id]) then
                seen[it.Id] = true;
                local res = rm:GetItemById(it.Id);
                local nm = rname(res);
                if (nm ~= nil) then out[#out + 1] = { name = nm, low = nm:lower(), id = it.Id, res = res }; end
            end
        end
    end
    sort_list(out);
    carried.list = out;
    return out;
end

-- every item: read in chunks over frames (about 30k names)
local all_items = { next = 1, list = {}, done = false };
local function all_items_step()
    if (all_items.done) then return; end
    local last = math.min(all_items.next + 1999, 0xFFFE);
    for i = all_items.next, last do
        local res = rm:GetItemById(i);
        local nm = rname(res);
        if (nm ~= nil) then all_items.list[#all_items.list + 1] = { name = nm, low = nm:lower(), id = i, res = res }; end
    end
    all_items.next = last + 1;
    if (last >= 0xFFFE) then sort_list(all_items.list); all_items.done = true; end
end

local function knows(kind, e)
    local pl = mm:GetPlayer();
    if (pl == nil) then return false; end
    if (kind == 'ma') then return pl:HasSpell(e.res.Index); end
    if (kind == 'ja' or kind == 'ws') then return pl:HasAbility(e.id); end
    return true;
end

local function default_target(kind, e)
    if (kind == 'ws') then return '<t>'; end
    local t = e.res and e.res.Targets or 0;
    return (bit.band(t, 0xFC) ~= 0) and '<t>' or '<me>';
end

local function action_entry(kind, e)
    return { kind = kind, id = e.id, name = e.name, lines = { ('%s "%s" %s'):fmt(CMD[kind], e.name, default_target(kind, e)) } };
end

local function lines_of(text)
    local out = {};
    for l in (text or ''):gmatch('[^\r\n]+') do
        if (l:match('%S')) then out[#out + 1] = l; end
    end
    return out;
end

------------------------------------------------------------
-- ICON DRAWING (window draw list)
------------------------------------------------------------
local P1, P2, UV0, UV1 = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 1, 1 };
-- crop: a pack icon shows the square centre of its art (above the pack's label strip), filling sz x sz
local function draw_icon(dl, ic, x, y, sz, crop)
    P1[1], P1[2], P2[1], P2[2] = x, y, x + sz, y + sz;
    if (ic == nil or ic == false) then dl:AddRectFilled(P1, P2, H.C.empty, 3); return; end
    if (crop and ic.pack) then
        local a = ic.art;
        UV0[1], UV0[2], UV1[1], UV1[2] = (1 - a) / 2, 0, (1 + a) / 2, a;
    end
    dl:AddImage(ic.ptr, P1, P2, UV0, UV1, 0xFFFFFFFF);
    UV0[1], UV0[2], UV1[1], UV1[2] = 0, 0, 1, 1;
end

------------------------------------------------------------
-- KEY CAPTURE (key_data: DirectInput keys; every key blocked from the game while capturing)
------------------------------------------------------------
local MOD = { [0x1D] = 'ctrl', [0x9D] = 'ctrl', [0x2A] = 'shift', [0x36] = 'shift', [0x38] = 'alt', [0xB8] = 'alt',
    [0xDB] = 'win', [0xDC] = 'win', [0xDD] = 'apps' };
local cap = nil;   -- { b, n, mods = {}, got = nil }

function U.capture_key(b, n)
    if (b == nil or b.cross) then return; end
    cap = { b = b, n = n, mods = {} };
    H.unbind_all();
end

local function capture_end(key)
    local c = cap;
    cap = nil;
    if (key ~= nil) then H.set_key(c.b, c.n, key); else H.rebind(); end
end

ashita.events.register('key_data', 'goomui_hbui_key', function (e)
    if (cap == nil) then return; end
    e.blocked = true;
    local m = MOD[e.key];
    if (m ~= nil) then cap.mods[m] = e.down and true or nil; return; end
    if (not e.down) then return; end
    if (e.key == 0x01) then cap.done = false; return; end   -- Esc: cancel (finished on the next frame)
    local kb = AshitaCore:GetInputManager():GetKeyboard();
    local name = kb:D2S(e.key);
    if (name == nil or name == '') then return; end
    local p = '';
    if (cap.mods.ctrl) then p = p .. '^'; end
    if (cap.mods.alt) then p = p .. '!'; end
    if (cap.mods.shift) then p = p .. '+'; end
    if (cap.mods.win) then p = p .. '@'; end
    if (cap.mods.apps) then p = p .. '#'; end
    cap.done = p .. name;
end);

local function draw_capture()
    if (cap == nil) then return; end
    if (cap.done ~= nil) then capture_end(cap.done or nil); return; end
    local nc, nv = W.style_push();
    imgui.SetNextWindowSize({ theme.px(340), 0 }, ImGuiCond_Always);
    imgui.SetNextWindowFocus();
    if (imgui.Begin('Set key###goomui_hb_cap', { true }, bit.bor(WFLAGS, ImGuiWindowFlags_NoResize))) then
        imgui.Text(U.slot_title(cap.b, cap.n));
        local held = {};
        for _, k in ipairs({ 'ctrl', 'alt', 'shift', 'win', 'apps' }) do if (cap.mods[k]) then held[#held + 1] = k; end end
        imgui.TextColored(W.accent(), (#held > 0) and (table.concat(held, ' + ') .. ' + ...') or 'Press a key or combination');
        imgui.TextDisabled('Esc cancels. The game does not see these keys while this is open.');
        if (imgui.Button('No key##hbcap_none')) then cap.done = ''; end
        imgui.SameLine();
        if (imgui.Button('Cancel##hbcap_x')) then cap.done = false; end
    end
    imgui.End();
    W.style_pop(nc, nv);
end

------------------------------------------------------------
-- ICON PICKER
------------------------------------------------------------
local FOLDERS = { { 'abilities', 'Abilities' }, { 'spells', 'Spells' }, { 'weaponskills', 'Weapon skills' },
    { 'misc', 'Misc' }, { 'skillchains', 'Skillchains' } };
local PAGE = 60;
local pick = nil;          -- { set = fn(path or nil), folder, page, search = {''}, shown = {} }
local folder_files = {};   -- folder -> sorted { file, name, low }
local spell_by_index = nil;

local function icon_name(folder, base)
    local id = tonumber(base);
    if (id == nil) then return base; end
    if (folder == 'abilities') then return rname(rm:GetAbilityById(id + 0x200)) or base; end
    if (folder == 'weaponskills') then return rname(rm:GetAbilityById(id)) or base; end
    if (folder == 'spells') then
        if (spell_by_index == nil) then
            spell_by_index = {};
            for _, e in ipairs(build_list('ma')) do spell_by_index[e.res.Index] = e.name; end
        end
        return spell_by_index[id] or base;
    end
    return base;
end

local function files_of(folder)
    if (folder_files[folder] ~= nil) then return folder_files[folder]; end
    local out = {};
    local got = ashita.fs.get_directory(H.icon_dir() .. folder, '.*\\.png') or {};
    for _, f in pairs(got) do
        local file = tostring(f):match('([^\\/]+)$') or tostring(f);
        local base = file:match('^(.-)%.[Pp][Nn][Gg]$');
        if (base ~= nil) then
            local nm = icon_name(folder, base);
            out[#out + 1] = { file = folder .. '/' .. file, name = nm, low = (nm .. ' ' .. base):lower(), n = tonumber(base) };
        end
    end
    table.sort(out, function (a, b)
        if (a.n ~= nil and b.n ~= nil) then return a.n < b.n; end
        if ((a.n ~= nil) ~= (b.n ~= nil)) then return a.n == nil; end
        return a.low < b.low;
    end);
    folder_files[folder] = out;
    return out;
end

local function pick_free()
    if (pick == nil) then return; end
    for rel in pairs(pick.shown) do H.tex_drop(rel); end
    pick.shown = {};
end

local function open_picker(set)
    pick_free();
    pick = { set = set, folder = (pick and pick.folder) or 'abilities', page = 1, search = { '' }, shown = {} };
end

local function draw_picker()
    if (pick == nil) then return; end
    local nc, nv = W.style_push();
    imgui.SetNextWindowSize({ theme.px(520), theme.px(520) }, ImGuiCond_Appearing);
    local open = { true };
    if (imgui.Begin('Pick an icon###goomui_hb_icons', open, WFLAGS)) then
        local lw = imgui.CalcTextSize('Search') + imgui.GetFontSize() * 2;
        local f = W.choice_row('Folder', FOLDERS, pick.folder, 'hbic_f', lw);
        if (f ~= nil and f ~= pick.folder) then pick_free(); pick.folder, pick.page = f, 1; end
        W.row_label('Search', lw);
        imgui.PushItemWidth(-imgui.GetFontSize() * 8);
        if (imgui.InputText('##hbic_q', pick.search, 64)) then pick_free(); pick.page = 1; end
        imgui.PopItemWidth();
        imgui.SameLine();
        if (imgui.Button('Automatic##hbic_auto')) then pick.set(nil); pick_free(); pick = nil; end
        W.tip('The icon of the action (a command or macro: its last action line).');
        if (pick ~= nil) then
            local q = (pick.search[1] or ''):lower();
            local view = {};
            for _, e in ipairs(files_of(pick.folder)) do
                if (q == '' or e.low:find(q, 1, true)) then view[#view + 1] = e; end
            end
            local pages = math.max(1, math.ceil(#view / PAGE));
            if (pick.page > pages) then pick.page = pages; end
            if (imgui.SmallButton('<##hbic_prev') and pick.page > 1) then pick_free(); pick.page = pick.page - 1; end
            imgui.SameLine();
            imgui.Text(('Page %d / %d  (%d)'):fmt(pick.page, pages, #view));
            imgui.SameLine();
            if (imgui.SmallButton('>##hbic_next') and pick.page < pages) then pick_free(); pick.page = pick.page + 1; end
            if (#view == 0) then
                imgui.TextDisabled(#files_of(pick.folder) == 0 and ('No pictures in ' .. H.icon_dir() .. pick.folder) or 'No match');
            end
            imgui.BeginChild('##hbic_grid', { 0, 0 }, BORDER);
            local dl = imgui.GetWindowDrawList();
            local cell = theme.px(44);
            local per = math.max(1, math.floor((imgui.GetContentRegionAvail() or cell) / (cell + 4)));
            local first = (pick.page - 1) * PAGE + 1;
            for i = first, math.min(first + PAGE - 1, #view) do
                local e = view[i];
                local k = i - first;
                if (k % per ~= 0) then imgui.SameLine(0, 4); end
                local x, y = imgui.GetCursorScreenPos();
                if (imgui.InvisibleButton('##hbic' .. i, { cell, cell })) then
                    local set = pick.set;
                    pick_free(); pick = nil;
                    set(e.file);
                end
                local hov = imgui.IsItemHovered();
                if (pick ~= nil) then pick.shown[e.file] = true; end
                if (hov) then
                    P1[1], P1[2], P2[1], P2[2] = x - 1, y - 1, x + cell + 1, y + cell + 1;
                    dl:AddRectFilled(P1, P2, H.C.drop, 3);
                    imgui.BeginTooltip(); imgui.Text(e.name); imgui.TextDisabled(e.file); imgui.EndTooltip();
                end
                draw_icon(dl, H.tex_from_file(e.file), x + 2, y + 2, cell - 4, false);
            end
            imgui.EndChild();
        end
    end
    imgui.End();
    W.style_pop(nc, nv);
    if (not open[1]) then pick_free(); pick = nil; end
end

------------------------------------------------------------
-- MACRO EDITOR (shared macros)
------------------------------------------------------------
local med = nil;   -- { id (nil = new), name, lines, label, icon, then = fn(m) }

local function open_macro(m, after)
    med = { id = m and m.id or nil, name = { m and m.name or 'New macro' }, lines = { m and table.concat(m.lines or {}, '\n') or '' },
        label = { m and m.label or '' }, icon = m and m.icon or nil, after = after };
end

local function draw_icon_row(id, lw, get, set)
    W.row_label('Icon', lw);
    local cur = get();
    local dl = imgui.GetWindowDrawList();
    local x, y = imgui.GetCursorScreenPos();
    local s = imgui.GetFrameHeight();
    imgui.Dummy({ s, s });
    local ic = (cur ~= nil) and H.icon_path(cur) or nil;
    if (ic ~= nil) then draw_icon(dl, ic, x, y, s, false); end
    imgui.SameLine();
    imgui.Text(cur or 'Automatic');
    imgui.SameLine();
    if (imgui.Button('Pick...##' .. id)) then open_picker(set); end
    if (cur ~= nil) then
        imgui.SameLine();
        if (imgui.Button('Automatic##' .. id)) then set(nil); end
    end
end

local function draw_macro_editor()
    if (med == nil) then return; end
    local nc, nv = W.style_push();
    imgui.SetNextWindowSize({ theme.px(460), theme.px(380) }, ImGuiCond_Appearing);
    local open = { true };
    local title = med.id and 'Edit shared macro' or 'New shared macro';
    if (imgui.Begin(title .. '###goomui_hb_macro', open, WFLAGS)) then
        local lw = imgui.CalcTextSize('Label') + imgui.GetFontSize() * 2;
        W.row_label('Name', lw);
        imgui.PushItemWidth(-1);
        imgui.InputText('##hbm_name', med.name, 48);
        imgui.PopItemWidth();
        if (med.id ~= nil) then imgui.TextDisabled(('Used in %d slot(s): a change shows in all of them.'):fmt(H.macro_uses(med.id))); end
        imgui.TextDisabled('Lines: one command each; /wait 2 or a trailing <wait 2> pauses');
        imgui.InputTextMultiline('##hbm_lines', med.lines, 4096, { -1, theme.px(120) });
        W.row_label('Label', lw);
        imgui.PushItemWidth(theme.px(180));
        imgui.InputText('##hbm_label', med.label, 32);
        imgui.PopItemWidth();
        W.tip('Text on the slot. Empty: the macro name.');
        draw_icon_row('hbm_icon', lw, function () return med and med.icon; end, function (p) if (med) then med.icon = p; end end);
        imgui.Separator();
        local lines = lines_of(med.lines[1]);
        if (imgui.Button('Save##hbm_save') and #lines > 0) then
            local name = (med.name[1] ~= '') and med.name[1] or 'Macro';
            local label = (med.label[1] ~= '') and med.label[1] or nil;
            local m;
            if (med.id ~= nil and H.macros()[tostring(med.id)] ~= nil) then
                m = H.macros()[tostring(med.id)];
                m.name, m.lines, m.label, m.icon = name, lines, label, med.icon;
                H.forget(m);
                H.save();
            else
                m = H.macro_new(name, lines, label, med.icon);
            end
            local after = med.after;
            med = nil;
            if (after) then after(m); end
        end
        if (#lines == 0) then imgui.SameLine(); imgui.TextDisabled('(no lines)'); end
        imgui.SameLine();
        if (imgui.Button('Cancel##hbm_x')) then med = nil; end
    end
    imgui.End();
    W.style_pop(nc, nv);
    if (not open[1]) then med = nil; end
end

------------------------------------------------------------
-- SLOT EDITOR
------------------------------------------------------------
local ed = nil;

function U.open_editor(b, n)
    if (b == nil) then return; end
    local raw, where = H.slot_raw(b, n);
    ed = { b = b, n = n, where = where, scope = where or 'pal' };
    if (raw ~= nil and raw.macro ~= nil) then
        ed.macro = raw.macro;
        return;
    end
    local text = raw and table.concat(raw.lines or {}, '\n') or '';
    ed.kind, ed.id, ed.name = raw and raw.kind or 'cmd', raw and raw.id or nil, raw and raw.name or nil;
    ed.lines, ed.orig = { text }, text;
    ed.label = { raw and raw.label or '' };
    ed.icon = raw and raw.icon or nil;
end

local function ed_entry()
    local lines = lines_of(ed.lines[1]);
    if (#lines == 0) then return nil; end
    local e = { kind = ed.kind, id = ed.id, name = ed.name, lines = lines,
        label = (ed.label[1] ~= '') and ed.label[1] or nil, icon = ed.icon };
    if (ed.lines[1] ~= ed.orig or e.kind == nil or CMD[e.kind] == nil) then
        -- edited lines: a command; its icon and name come from its last action line
        e.kind, e.id = 'cmd', nil;
        local _, res = H.build_meta(e);
        e.name = rname(res) or e.label or 'Command';
    end
    return e;
end

local function ed_write(entry)
    local key = tostring(ed.n);
    if (not scope_ok(ed.scope)) then return false; end
    if (ed.where ~= nil and ed.where ~= ed.scope) then
        local old = H.layer(ed.b, ed.where);
        if (old ~= nil) then old[key] = nil; end
    end
    local t = H.layer(ed.b, ed.scope);
    if (t == nil) then return false; end
    t[key] = entry;
    H.save();
    ed.where = (entry ~= nil) and ed.scope or nil;
    return true;
end

local function draw_editor()
    if (ed == nil) then return; end
    local nc, nv = W.style_push();
    imgui.SetNextWindowSize({ theme.px(480), theme.px(460) }, ImGuiCond_Appearing);
    local open = { true };
    if (imgui.Begin(U.slot_title(ed.b, ed.n) .. '###goomui_hb_edit', open, WFLAGS)) then
        local lw = imgui.CalcTextSize('Save to') + imgui.GetFontSize() * 2;
        if (ed.where ~= nil) then imgui.TextDisabled('Now from: ' .. U.layer_name(ed.where)); end
        local s = W.choice_row('Save to', scope_items(), ed.scope, 'hbe_scope', lw);
        if (s ~= nil) then ed.scope = s; end
        W.tip('Palette: this palette only. Job: every palette of this job (a palette slot wins over it). '
            .. 'All jobs: under everything. Pet: only while this pet is out, over everything.');
        imgui.Separator();
        if (ed.macro ~= nil) then
            local m = H.macros()[tostring(ed.macro)];
            if (m == nil) then
                imgui.TextDisabled('This macro was deleted.');
            else
                imgui.Text('Shared macro: ' .. m.name);
                imgui.TextDisabled(('Used in %d slot(s). Editing it changes all of them.'):fmt(H.macro_uses(m.id)));
                for _, l in ipairs(m.lines or {}) do imgui.TextDisabled('  ' .. l); end
                if (imgui.Button('Edit macro##hbe_med')) then open_macro(m); end
                imgui.SameLine();
                if (imgui.Button('Make a copy for this slot##hbe_copy')) then
                    local raw = { kind = 'cmd', name = m.name, lines = {}, label = m.label or m.name, icon = m.icon };
                    for i, l in ipairs(m.lines or {}) do raw.lines[i] = l; end
                    ed_write(raw);
                    U.open_editor(ed.b, ed.n);
                end
                W.tip('This slot gets its own copy to change; the shared macro stays as it is.');
            end
            if (ed ~= nil and ed.macro ~= nil) then
                if (imgui.Button('Move to layer##hbe_mv')) then ed_write({ macro = ed.macro }); end
                W.tip('Puts this macro slot in the Save to layer (and takes it out of the one it is in now).');
            end
        else
            if (imgui.Button('Pick from the action library##hbe_lib')) then U.open_library(ed.b, ed.n); end
            imgui.TextDisabled('Lines: one command each; /wait 2 or a trailing <wait 2> pauses');
            imgui.InputTextMultiline('##hbe_lines', ed.lines, 4096, { -1, theme.px(90) });
            imgui.TextDisabled('Target:');
            for _, t in ipairs(TARGETS) do
                imgui.SameLine();
                if (imgui.SmallButton(t .. '##hbe_t')) then
                    -- the last line's trailing <target> (kept as an action when nothing else changed)
                    local txt = ed.lines[1] or '';
                    local head, last = txt:match('^(.*\n)([^\n]*)$');
                    if (last == nil) then head, last = '', txt; end
                    local nl, cnt = last:gsub('<%a+>(%s*)$', t .. '%1', 1);
                    if (cnt == 0 and last:match('%S')) then nl = last .. ' ' .. t; end
                    local new = head .. nl;
                    if (ed.kind ~= 'cmd' and CMD[ed.kind] ~= nil) then ed.orig = new; end
                    ed.lines[1] = new;
                end
            end
            W.row_label('Label', lw);
            imgui.PushItemWidth(theme.px(180));
            imgui.InputText('##hbe_label', ed.label, 32);
            imgui.PopItemWidth();
            W.tip('Text on the slot. Empty: the action\'s name.');
            draw_icon_row('hbe_icon', lw, function () return ed and ed.icon; end, function (p) if (ed) then ed.icon = p; end end);
        end
        if (ed ~= nil and not ed.b.cross) then
            W.row_label('Key', lw);
            local k = H.slot_key(ed.b, ed.n);
            imgui.Text((k ~= '') and H.key_label(k) or 'none');
            imgui.SameLine();
            if (imgui.Button('Set...##hbe_key')) then U.capture_key(ed.b, ed.n); end
            imgui.SameLine();
            if (imgui.Button('No key##hbe_nokey')) then H.set_key(ed.b, ed.n, ''); end
        end
        imgui.Separator();
        if (ed ~= nil and ed.macro == nil) then
            if (imgui.Button('Save##hbe_save')) then
                local e = ed_entry();
                if (ed_write(e)) then H.forget(e); ed = nil; end
            end
            if (ed ~= nil) then
                imgui.SameLine();
                if (imgui.Button('Save as shared macro##hbe_tomacro')) then
                    local e = ed_entry();
                    if (e ~= nil) then
                        local m = H.macro_new(e.label or e.name or 'Macro', e.lines, e.label, e.icon);
                        if (ed_write({ macro = m.id })) then U.open_editor(ed.b, ed.n); end
                    end
                end
                W.tip('Turns this into a shared macro (listed under Macros in the action library) that other slots can use.');
            end
        end
        if (ed ~= nil and ed.where ~= nil) then
            imgui.SameLine();
            if (imgui.Button(('Clear (%s)##hbe_clr'):fmt(U.layer_name(ed.where)))) then
                local t = H.layer(ed.b, ed.where);
                if (t ~= nil) then t[tostring(ed.n)] = nil; H.save(); end
                U.open_editor(ed.b, ed.n);
            end
        end
        if (ed ~= nil) then
            imgui.SameLine();
            if (imgui.Button('Close##hbe_x')) then ed = nil; end
        end
        if (ed ~= nil and ed.scope == 'pet' and H.pet() == nil) then imgui.TextColored({ 1, 0.6, 0.3, 1 }, 'No pet out: pick another layer.'); end
    end
    imgui.End();
    W.style_pop(nc, nv);
    if (not open[1]) then ed = nil; end
end

------------------------------------------------------------
-- ACTION LIBRARY
------------------------------------------------------------
local CATS = { { 'ja', 'Abilities' }, { 'ws', 'Weapon skills' }, { 'ma', 'Spells' }, { 'item', 'Items' }, { 'macro', 'Macros' } };
local lib = { open = false, b = nil, n = nil, cat = 'ja', mine = true, scope = 'pal', search = { '' },
    sel = 1, view = {}, key = '', vt = 0, scroll = false, confirm = nil };

function U.library_open() return lib.open; end
function U.target() return lib.open and lib.b or nil, lib.n; end
function U.set_target(b, n) lib.b, lib.n = b, n; end
function U.scope() return scope_ok(lib.scope) and lib.scope or 'pal'; end

function U.open_library(b, n)
    lib.open = true;
    if (b ~= nil) then lib.b, lib.n = b, n; end
end

local function cat_entry(e)
    if (lib.cat == 'macro') then return { macro = e.id }; end
    return action_entry(lib.cat, e);
end

local function macro_view()
    local out = {};
    for _, m in pairs(H.macros()) do
        out[#out + 1] = { id = m.id, name = m.name or ('Macro ' .. m.id), low = (m.name or ''):lower(), m = m };
    end
    sort_list(out);
    return out;
end

local function compute_view()
    local q = (lib.search[1] or ''):lower();
    local key = table.concat({ lib.cat, tostring(lib.mine), q }, '\0');
    local now = os.clock();
    if (lib.cat ~= 'macro' and key == lib.key and now - lib.vt < 1 and not (lib.cat == 'item' and not lib.mine and not all_items.done)) then
        return lib.view;
    end
    lib.key, lib.vt = key, now;
    local src;
    if (lib.cat == 'macro') then src = macro_view();
    elseif (lib.cat == 'item') then
        if (lib.mine) then src = carried_items();
        else
            all_items_step();
            src = (#q >= 3) and all_items.list or {};
        end
    else src = build_list(lib.cat); end
    local out = {};
    for _, e in ipairs(src) do
        if ((q == '' or e.low:find(q, 1, true)) and (not lib.mine or lib.cat == 'item' or lib.cat == 'macro' or knows(lib.cat, e))) then
            out[#out + 1] = e;
        end
    end
    lib.view = out;
    if (lib.sel > #out) then lib.sel = math.max(1, #out); end
    return out;
end

local function entry_icon(e)
    if (lib.cat == 'macro') then local i = H.get_info(e.m); return i.icon or nil; end
    return H.action_icon(lib.cat, e.res);
end

local function assign(e)
    if (lib.b == nil or e == nil) then return; end
    local entry = cat_entry(e);
    if (H.assign(lib.b, lib.n, entry, U.scope())) then H.forget(entry); end
end

function U.nav(cmd)
    if (not lib.open) then return; end
    local n = #lib.view;
    if (cmd == 'BindingUp') then lib.sel = math.max(1, lib.sel - 2);
    elseif (cmd == 'BindingDown') then lib.sel = math.min(math.max(n, 1), lib.sel + 2);
    elseif (cmd == 'BindingPrevious') then lib.sel = math.max(1, lib.sel - 1);
    elseif (cmd == 'BindingNext') then lib.sel = math.min(math.max(n, 1), lib.sel + 1);
    elseif (cmd == 'BindingTab') then
        for i, c in ipairs(CATS) do
            if (c[1] == lib.cat) then lib.cat = CATS[i % #CATS + 1][1]; break; end
        end
        lib.sel = 1;
    elseif (cmd == 'BindingConfirm') then assign(lib.view[lib.sel]);
    elseif (cmd == 'BindingCancel') then lib.open = false; pad.set_bind_mode(false); return;
    end
    lib.scroll = true;
end

local function draw_list(view)
    imgui.BeginChild('##hbl_list', { 0, -imgui.GetFrameHeightWithSpacing() * ((lib.cat == 'macro') and 2 or 1) }, BORDER);
    local dl = imgui.GetWindowDrawList();
    local isz = theme.px(28);
    local rh = isz + theme.px(4);
    local avail = imgui.GetContentRegionAvail() or 200;
    local cw = math.floor((avail - 4) / 2);
    local x0, y0 = imgui.GetCursorPosX(), imgui.GetCursorPosY();
    local rows = math.ceil(#view / 2);
    if (lib.scroll) then
        local r = math.floor((lib.sel - 1) / 2);
        imgui.SetScrollY(math.max(0, r * rh - imgui.GetWindowHeight() / 2 + rh / 2));
        lib.scroll = false;
    end
    local sy, wh = imgui.GetScrollY(), imgui.GetWindowHeight();
    local r0 = math.max(0, math.floor((sy - y0) / rh) - 1);
    local r1 = math.min(rows - 1, math.ceil((sy + wh) / rh) + 1);
    local fs = imgui.GetFontSize();
    for r = r0, r1 do
        for c = 0, 1 do
            local i = r * 2 + c + 1;
            local e = view[i];
            if (e ~= nil) then
                imgui.SetCursorPosX(x0 + c * (cw + 4));
                imgui.SetCursorPosY(y0 + r * rh);
                local x, y = imgui.GetCursorScreenPos();
                if (imgui.InvisibleButton('##hbl' .. i, { cw, rh - 2 })) then
                    lib.sel = i;
                    if (lib.b ~= nil) then assign(e); end
                end
                local hov, act = imgui.IsItemHovered(), imgui.IsItemActive();
                if (act and imgui.IsMouseDragging(0)) then H.lib_drag(cat_entry(e), e.name); end
                if (hov and lib.cat == 'macro' and imgui.IsMouseDoubleClicked(0)) then open_macro(e.m); end
                if (i == lib.sel or hov) then
                    P1[1], P1[2], P2[1], P2[2] = x, y, x + cw, y + rh - 2;
                    dl:AddRectFilled(P1, P2, (i == lib.sel) and theme.scale_alpha(H.C.drop, 0.35) or H.C.empty, 3);
                end
                draw_icon(dl, entry_icon(e), x + 2, y + 1, isz, true);
                P1[1], P1[2] = x + isz + 8, y + (rh - 2 - fs) / 2;
                dl:AddText(P1, H.C.txt, e.name);
            end
        end
    end
    imgui.SetCursorPosX(x0);
    imgui.SetCursorPosY(y0 + rows * rh);
    imgui.Dummy({ 1, 1 });
    if (#view == 0) then
        imgui.SetCursorPosY(y0);
        if (lib.cat == 'item' and not lib.mine) then
            imgui.TextDisabled(all_items.done and 'Type 3+ letters of an item name' or ('Reading items... %d%%'):fmt(math.floor(all_items.next / 0xFFFE * 100)));
        elseif (lib.cat == 'macro') then imgui.TextDisabled('No shared macros yet: New... below');
        else imgui.TextDisabled(lib.mine and 'None known: try All' or 'No match'); end
    end
    imgui.EndChild();
end

local function draw_library()
    if (not lib.open) then return; end
    local nc, nv = W.style_push();
    imgui.SetNextWindowSize({ theme.px(560), theme.px(560) }, ImGuiCond_Appearing);
    local open = { true };
    if (imgui.Begin('Action library###goomui_hb_lib', open, WFLAGS)) then
        local lw = imgui.CalcTextSize('Save to') + imgui.GetFontSize() * 2;
        W.row_label('Slot', lw);
        if (lib.b ~= nil) then
            imgui.TextColored(W.accent(), U.slot_title(lib.b, lib.n));
            imgui.SameLine();
            if (imgui.SmallButton('Edit##hbl_ed')) then U.open_editor(lib.b, lib.n); end
            imgui.SameLine();
            if (imgui.SmallButton('None##hbl_none')) then lib.b, lib.n = nil, nil; end
        else
            imgui.TextDisabled('click a slot to pick it, or drag an action onto any slot');
        end
        local s = W.choice_row('Save to', scope_items(), U.scope(), 'hbl_scope', lw);
        if (s ~= nil) then lib.scope = s; end
        local c = W.choice_row('Show', CATS, lib.cat, 'hbl_cat', lw);
        if (c ~= nil and c ~= lib.cat) then lib.cat, lib.sel = c, 1; end
        if (lib.cat ~= 'macro') then
            local m = W.choice_row('From', { { 'mine', (lib.cat == 'item') and 'Carried' or 'Yours' }, { 'all', 'All' } },
                lib.mine and 'mine' or 'all', 'hbl_mine', lw);
            if (m ~= nil) then lib.mine, lib.sel = (m == 'mine'), 1; end
        end
        W.row_label('Search', lw);
        imgui.PushItemWidth(-1);
        if (imgui.InputText('##hbl_q', lib.search, 64)) then lib.sel = 1; end
        imgui.PopItemWidth();
        local view = compute_view();
        draw_list(view);
        if (lib.cat == 'macro') then
            local e = view[lib.sel];
            if (imgui.Button('New...##hbl_new')) then open_macro(nil); end
            if (e ~= nil) then
                imgui.SameLine();
                if (imgui.Button('Edit...##hbl_edit')) then open_macro(e.m); end
                imgui.SameLine();
                if (imgui.Button('Duplicate##hbl_dup')) then
                    local l = {};
                    for i, x in ipairs(e.m.lines or {}) do l[i] = x; end
                    H.macro_new(e.m.name .. ' copy', l, e.m.label, e.m.icon);
                end
                imgui.SameLine();
                if (lib.confirm == e.id) then
                    if (imgui.Button(('Delete: %d slot(s) keep a copy. Sure?##hbl_del2'):fmt(H.macro_uses(e.id)))) then
                        H.macro_delete(e.id);
                        lib.confirm = nil;
                    end
                    imgui.SameLine();
                    if (imgui.Button('No##hbl_del3')) then lib.confirm = nil; end
                elseif (imgui.Button('Delete##hbl_del')) then lib.confirm = e.id; end
            end
        end
        imgui.TextDisabled('Click: put it in the slot. Drag: onto any slot. Controller: bind mode, dpad / confirm / tab.');
    end
    imgui.End();
    W.style_pop(nc, nv);
    if (not open[1]) then lib.open = false; pad.set_bind_mode(false); end
end

------------------------------------------------------------
-- KEYBINDS
------------------------------------------------------------
local kbw = { open = false, bar = nil };
local AMBER, RED = { 1.0, 0.72, 0.3, 1.0 }, { 1.0, 0.42, 0.38, 1.0 };

function U.open_keybinds() kbw.open = true; end

local function key_users()
    local t = {};
    for _, b in ipairs(H.bars()) do
        if (b.on and not b.cross) then
            for n = 1, b.rows * b.cols do
                local k = H.slot_key(b, n);
                if (k ~= '') then t[k] = t[k] or {}; t[k][#t[k] + 1] = { b = b, n = n }; end
            end
        end
    end
    return t;
end

local function draw_keybinds()
    if (not kbw.open) then return; end
    local nc, nv = W.style_push();
    imgui.SetNextWindowSize({ theme.px(520), theme.px(520) }, ImGuiCond_Appearing);
    local open = { true };
    if (imgui.Begin('Hotbar keys###goomui_hb_keys', open, WFLAGS)) then
        local items = {};
        for _, b in ipairs(H.bars()) do if (not b.cross) then items[#items + 1] = { b.id, b.name }; end end
        if (#items == 0) then
            imgui.TextDisabled('No keyboard bars (the crossbar uses the controller).');
        else
            if (kbw.bar == nil or H.find_bar(kbw.bar) == nil or H.find_bar(kbw.bar).cross) then kbw.bar = items[1][1]; end
            local lw = imgui.CalcTextSize('Bar') + imgui.GetFontSize() * 2;
            local p = W.choice_row('Bar', items, kbw.bar, 'hbk_bar', lw);
            if (p ~= nil) then kbw.bar = p; end
            local b = H.find_bar(kbw.bar);
            local users = key_users();
            imgui.TextColored(RED, 'red');
            imgui.SameLine(); imgui.TextDisabled('= used by another goomui slot (only the first gets it).');
            imgui.TextColored(AMBER, 'amber');
            imgui.SameLine(); imgui.TextDisabled('= also bound in Ashita by something else (a script or addon).');
            if (not b.on) then imgui.TextDisabled('This bar is off: its keys are not bound.'); end
            imgui.BeginChild('##hbk_list', { 0, 0 }, BORDER);
            if (imgui.BeginTable('##hbk_t', 4, ImGuiTableFlags_SizingFixedFit)) then
                for n = 1, b.rows * b.cols do
                    imgui.PushID('hbk' .. n);
                    imgui.TableNextRow();
                    imgui.TableNextColumn();
                    imgui.AlignTextToFramePadding();
                    imgui.Text(tostring(n));
                    imgui.TableNextColumn();
                    local bd = H.slot_binding(b, n);
                    local lb = bd and ((bd.label ~= nil and bd.label ~= '') and bd.label or bd.name) or '-';
                    imgui.Text(lb);
                    imgui.TableNextColumn();
                    local k = H.slot_key(b, n);
                    local u = users[k];
                    if (k == '') then imgui.TextDisabled('none');
                    elseif (u ~= nil and #u > 1) then
                        imgui.TextColored(RED, H.key_label(k));
                        if (imgui.IsItemHovered()) then
                            imgui.BeginTooltip();
                            for _, x in ipairs(u) do imgui.Text(U.slot_title(x.b, x.n)); end
                            imgui.EndTooltip();
                        end
                    elseif (H.bound_elsewhere(k)) then imgui.TextColored(AMBER, H.key_label(k));
                    else imgui.Text(H.key_label(k)); end
                    imgui.TableNextColumn();
                    if (imgui.SmallButton('Set')) then U.capture_key(b, n); end
                    imgui.SameLine();
                    if (imgui.SmallButton('None')) then H.set_key(b, n, ''); end
                    if (b.keys ~= nil and b.keys[tostring(n)] ~= nil and b.keyrows) then
                        imgui.SameLine();
                        if (imgui.SmallButton('Default')) then b.keys[tostring(n)] = nil; H.save(); H.rebind(); end
                    end
                    imgui.PopID();
                end
                imgui.EndTable();
            end
            imgui.EndChild();
        end
    end
    imgui.End();
    W.style_pop(nc, nv);
    if (not open[1]) then kbw.open = false; end
end

------------------------------------------------------------
function U.draw()
    -- a bar or slot that went away closes what pointed at it
    if (lib.b ~= nil and H.find_bar(lib.b.id) ~= lib.b) then lib.b, lib.n = nil, nil; end
    if (ed ~= nil and H.find_bar(ed.b.id) ~= ed.b) then ed = nil; end
    if (cap ~= nil and H.find_bar(cap.b.id) ~= cap.b) then cap = nil; H.rebind(); end
    draw_library();
    draw_editor();
    draw_macro_editor();
    draw_keybinds();
    draw_picker();
    draw_capture();
end

return U;
