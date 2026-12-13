--[[
* goomui Shorthand page: view and edit the settings file of Thorny's Shorthand plugin (shortcuts and its settings).
* Shorthand itself is not part of goomui; this only edits its file, then runs /shh reload.
*
*   file ......... config/Shorthand/<Character>.xml when it exists, else config/Shorthand/default.xml: the file
*                  Shorthand loads (ThornyFFXI/shorthand common/Settings.h GetCharacterSettingsPath). Never made here.
*   format ....... modules/shxml.lua. Edits change only the lines they touch: comments, spacing and tags Shorthand
*                  doesn't read stay as they are.
*   ids .......... checked as Shorthand checks them (fileio.cpp): ability id + 512 and weaponskill id in the ability
*                  resources, spells by id, items by id and only usable or enchanted ones (flags 0x0200 / 0x0400).
*   save ......... the file on disk first goes to config/addons/goomui/shorthand_backups/ (newest 20 kept), then
*                  the new text is written and read back, then /shh reload. A file changed on disk since it was
*                  read is not overwritten without asking.
--]]

require('common');
local bit   = require('bit');
local imgui = require('imgui');
local W     = require('modules/widgets');
local X     = require('modules/shxml');

local S = { };

local KEEP = 20;          -- backups kept per file
local MAX_ROWS = 300;     -- rows listed at once
local BORDER = ((ashita.interface_version or 0) >= 4.3) and ImGuiChildFlags_Borders or true;
local KIND_LABEL = { ability = 'Ability', spell = 'Spell', weaponskill = 'Weaponskill', item = 'Item' };
local SETTING_UI = {
    packetws = { 'Send weaponskills as packets', 'Lets you weaponskill while disengaged. Does not work with <st> '
        .. 'targets. (Thorny\'s Xml Layout doc)' },
    gearcheck = { 'Gear check', 'Blocks Honor March, Impact and Dispelga from going out when the gear for them is not '
        .. 'in a bag you can equip from. (Thorny\'s Xml Layout doc)' },
    impact = { 'Show Impact as known', 'The client shows that you know the spell. You still need the gear on in '
        .. 'precast and midcast (LuAshitacast). (Thorny\'s Xml Layout doc)' },
    honor = { 'Show Honor March as known', 'The client shows that you know the song. You still need the gear on in '
        .. 'precast and midcast (LuAshitacast). (Thorny\'s Xml Layout doc)' },
    aria = { 'Show Aria of Passion as known', 'The same switch as Honor March, for Aria of Passion. It is in '
        .. 'Shorthand\'s code (/shh aria) but not in its Xml Layout doc.' },
    dispelga = { 'Show Dispelga as known', 'The client shows that you know the spell. You still need the gear on in '
        .. 'precast and midcast (LuAshitacast). (Thorny\'s Xml Layout doc)' },
    debug = { 'Debug log', 'Writes every typed command to Ashita\'s debug log. Ashita\'s logging must be set to '
        .. 'debug to see it. (Thorny\'s Xml Layout doc)' },
};

local st = {
    path = nil, file = nil, text = nil, orig = nil, m = nil, err = nil, ver = 0,
    prob = { }, pcount = 0, msg = nil, msg_bad = false, conflict = false, last = 0,
    sel = nil, q = { '' }, kind = 'all', used = { true }, warn_only = { false },
    rows = nil, rows_key = nil, counts = { all = 0 }, sort = 'file', bufs = { }, add_name = { '' }, add_cmd = { '' },
    new_kind = 'item', new_id = { '' }, new_name = { '' }, find = { '' }, new_cmd = { '' }, adding = false,
};

local function root() return AshitaCore:GetInstallPath(); end
local function dir() return root() .. 'config\\Shorthand\\'; end
local function backup_dir() return root() .. 'config\\addons\\goomui\\shorthand_backups\\'; end

local function read(path)
    local f = io.open(path, 'rb');
    if (f == nil) then return nil; end
    local t = f:read('*a');
    f:close();
    return t;
end

-- the file Shorthand loads for this character, as Shorthand picks it
local function find_file()
    local n = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or '';
    if (n ~= '' and ashita.fs.exists(dir() .. n .. '.xml')) then return dir() .. n .. '.xml', n .. '.xml'; end
    if (ashita.fs.exists(dir() .. 'default.xml')) then return dir() .. 'default.xml', 'default.xml'; end
    return nil, nil;
end

-- names from the game's resources, as Shorthand looks the ids up
local names = { };
local function res_of(kind, id)
    local rm = AshitaCore:GetResourceManager();
    if (kind == 'ability') then return rm:GetAbilityById(id + 512); end
    if (kind == 'weaponskill') then return rm:GetAbilityById(id); end
    if (kind == 'spell') then return rm:GetSpellById(id); end
    if (kind == 'item') then return rm:GetItemById(id); end
    return nil;
end
local function what(kind, id)
    if (id == nil) then return nil; end
    local k = kind .. ':' .. id;
    if (names[k] == nil) then
        local res = res_of(kind, id);
        local nm = res and res.Name and res.Name[1];
        names[k] = (nm ~= nil and nm ~= '' and nm ~= '.') and nm or false;
    end
    return names[k] or nil;
end
local function check(en)
    if (en.id > 65535) then return 'Shorthand turns this id down (too large).'; end
    local res = res_of(en.kind, en.id);
    if (res == nil or what(en.kind, en.id) == nil) then
        return ('Shorthand turns this id down: no %s has it.'):fmt(en.kind);
    end
    if (en.kind == 'item' and bit.band(res.Flags or 0, 0x0600) == 0) then
        return 'Shorthand only takes usable or enchanted items, so it skips this one.';
    end
    return nil;
end

-- Find by name: the game's own names of each kind, read as Shorthand reads them (its Structs.h: abilities 512..1511
-- less 512, weaponskills 0..511, spells 0..2047, items 0..65534 that are usable or enchanted). Items: a few thousand a
-- frame, so the page never stalls; the rest at once.
local RANGE = { item = { 0, 65534, 0 }, ability = { 512, 1511, 512 }, weaponskill = { 0, 511, 0 }, spell = { 0, 2047, 0 } };
local found = { }; -- kind -> { list = { { id, n } }, at = the next id to read, done }
local function index(kind)
    local f = found[kind];
    if (f == nil) then f = { list = { }, at = RANGE[kind][1], done = false }; found[kind] = f; end
    if (f.done) then return f; end
    local rm = AshitaCore:GetResourceManager();
    local last = (kind == 'item') and math.min(RANGE[kind][2], f.at + 3999) or RANGE[kind][2];
    for x = f.at, last do
        local r = (kind == 'spell') and rm:GetSpellById(x) or ((kind == 'item') and rm:GetItemById(x) or rm:GetAbilityById(x));
        local nm = (r ~= nil) and r.Name and r.Name[1] or nil;
        if (nm ~= nil and #nm > 1 and (kind ~= 'item' or bit.band(r.Flags or 0, 0x0600) ~= 0)) then
            f.list[#f.list + 1] = { id = x - RANGE[kind][3], n = nm };
        end
    end
    f.at = last + 1;
    f.done = f.at > RANGE[kind][2];
    return f;
end

local function say(t, bad) st.msg, st.msg_bad = t, bad == true; end

-- takes new text: parsed, checked, listed again
local function apply(text)
    local m, err = X.model(text);
    if (m == nil) then say('That change was not made: ' .. err, true); return false; end
    st.text, st.m, st.ver = text, m, st.ver + 1;
    st.prob, st.pcount = X.problems(m, what, check);
    st.rows = nil;
    return true;
end

local function load()
    st.path, st.file = find_file();
    st.text, st.orig, st.m, st.err, st.conflict, st.sel = nil, nil, nil, nil, false, nil;
    if (st.path == nil) then st.err = 'none'; return; end
    local t = read(st.path);
    if (t == nil) then st.err = 'Could not read ' .. st.file .. '.'; return; end
    local m, err = X.model(t);
    if (m == nil) then st.err = ('Could not read %s: %s. Shorthand will not load it either; fix it by hand.'):fmt(st.file, err); return; end
    st.orig = t;
    apply(t);
end

local function dirty() return st.text ~= nil and st.text ~= st.orig; end

-- the file on disk, before it is replaced; the newest KEEP for this file are kept
local function backup(disk)
    local d = backup_dir();
    ashita.fs.create_directory(d);
    local base = st.file:gsub('%.xml$', '');
    local name = ('%s-%s.xml'):fmt(base, os.date('%Y%m%d-%H%M%S'));
    local n = 1;
    while (ashita.fs.exists(d .. name)) do n = n + 1; name = ('%s-%s-%d.xml'):fmt(base, os.date('%Y%m%d-%H%M%S'), n); end
    local f = io.open(d .. name, 'wb');
    if (f == nil) then return nil; end
    local ok = f:write(disk);
    f:close();
    if (not ok or read(d .. name) ~= disk) then return nil; end
    local list = ashita.fs.get_directory(d, '^' .. base:gsub('[^%w_]', '.') .. '-\\d{8}-\\d{6}.*\\.xml$') or { };
    table.sort(list);
    for i = 1, #list - KEEP do os.remove(d .. list[i]); end
    return name;
end

local function save(force)
    local disk = read(st.path);
    if (disk ~= st.orig and not force) then st.conflict = true; return; end
    st.conflict = false;
    local b = nil;
    if (disk ~= nil) then
        b = backup(disk);
        if (b == nil) then say('Not saved: the backup could not be written to config/addons/goomui/shorthand_backups/.', true); return; end
    end
    local f = io.open(st.path, 'wb');
    if (f == nil) then say('Not saved: ' .. st.file .. ' could not be opened for writing.', true); return; end
    local ok = f:write(st.text);
    f:close();
    if (not ok or read(st.path) ~= st.text) then
        say('The save did not go through. Your last file is in shorthand_backups: ' .. (b or '?'), true);
        return;
    end
    st.orig = st.text;
    AshitaCore:GetChatManager():QueueCommand(-1, '/shh reload');
    say(('Saved, and /shh reload sent. Backup: %s'):fmt(b or 'none (there was no file)'));
end

-- the rows the filters let through. Search: every word must be in the action's name, a name, a command or the id,
-- as typed or folded the way Shorthand compares names (case, spaces and punctuation left out).
local function display(en) return what(en.kind, en.id) or en.label or ('id ' .. (en.idstr or '?')); end
local function rows()
    local key = table.concat({ st.ver, st.q[1], st.kind, tostring(st.used[1]), tostring(st.warn_only[1]), st.sort }, '|');
    if (st.rows ~= nil and st.rows_key == key) then return st.rows; end
    local words = { };
    for w in (st.q[1] or ''):lower():gmatch('%S+') do words[#words + 1] = { w, X.fold(w) }; end
    local out, counts = { }, { all = 0 };
    for _, en in ipairs(st.m.entries) do
        local ok = true;
        if (st.used[1]) then ok = (#en.names + #en.cmds) > 0 or st.prob[en] ~= nil; end
        if (ok and st.warn_only[1]) then ok = st.prob[en] ~= nil; end
        if (ok and #words > 0) then
            local hay = { display(en):lower(), (en.label or ''):lower(), en.idstr or '' };
            for _, n in ipairs(en.names) do hay[#hay + 1] = n.v:lower(); end
            for _, c in ipairs(en.cmds) do hay[#hay + 1] = c.v:lower(); end
            local h = table.concat(hay, '\n');
            local hf = X.fold(h);
            for _, w in ipairs(words) do
                if (h:find(w[1], 1, true) == nil and (w[2] == '' or hf:find(w[2], 1, true) == nil)) then ok = false; break; end
            end
        end
        if (ok) then
            counts.all = counts.all + 1;
            counts[en.kind] = (counts[en.kind] or 0) + 1;
            if (st.kind == 'all' or en.kind == st.kind) then out[#out + 1] = en; end
        end
    end
    if (st.sort == 'az') then
        for i, en in ipairs(out) do en.sort_i = i; end
        table.sort(out, function (a, b)
            local x, y = display(a):lower(), display(b):lower();
            if (x ~= y) then return x < y; end
            return a.sort_i < b.sort_i;
        end);
    end
    st.rows, st.rows_key, st.counts = out, key, counts;
    return out;
end

local function key_of(en) return en.kind .. ':' .. (en.idstr or ''); end
local function selected()
    if (st.sel == nil) then return nil; end
    for _, en in ipairs(st.m.entries) do if (key_of(en) == st.sel) then return en; end end
    return nil;
end

local function trim(s) return (s or ''):match('^%s*(.-)%s*$'); end

-- one editable value: a box, committed when you leave it, and Remove
-- a name as typed: leading slashes dropped (//amp -> amp). Shorthand compares letters and digits only (RelaxedMatch),
-- so they never mattered; without them the file shows what a name is.
local function clean(tag, v)
    v = trim(v);
    if (tag == 'name') then v = trim((v:gsub('^/+', ''))); end
    return v;
end

local function value_row(en, list, i, tag, id)
    local fs = imgui.GetFontSize();
    local b = st.bufs[id];
    if (b == nil) then b = { list[i].v }; st.bufs[id] = b; end
    imgui.PushItemWidth(-fs * 5);
    local ch = imgui.InputText('##' .. id, b, 256);
    imgui.PopItemWidth();
    if (W.released(ch)) then
        local v = clean(tag, b[1]);
        if (v == '') then b[1] = list[i].v;
        elseif (v ~= list[i].v) then apply(X.set_value(st.text, list[i].el, v)); return true; end
    end
    imgui.SameLine();
    if (imgui.SmallButton('Remove##' .. id .. '_rm')) then apply(X.remove(st.text, list[i].el)); return true; end
    return false;
end

-- a new command starts as the game's own syntax for the action: /ma "Flurry II", /ja, /ws, /item (edit it to taste)
local PREFIX = { spell = '/ma', ability = '/ja', weaponskill = '/ws', item = '/item' };
local function default_cmd(en)
    local n = what(en.kind, en.id) or en.label;
    if (n == nil or PREFIX[en.kind] == nil) then return ''; end
    return ('%s "%s"'):fmt(PREFIX[en.kind], n);
end

local function add_row(en, tag, buf, label, id)
    local fs = imgui.GetFontSize();
    imgui.PushItemWidth(-fs * 7.5);
    local enter = imgui.InputText('##' .. id, buf, 256, ImGuiInputTextFlags_EnterReturnsTrue);
    imgui.PopItemWidth();
    imgui.SameLine();
    if ((imgui.Button(label .. '##' .. id .. '_b') or enter) and clean(tag, buf[1]) ~= '') then
        if (apply(X.add_child(st.text, en.el, tag, clean(tag, buf[1])))) then buf[1] = ''; end
    end
end

local function editor(en)
    if (st.bufs.ver ~= st.ver or st.bufs.sel ~= st.sel) then st.bufs = { ver = st.ver, sel = st.sel }; end
    local fs = imgui.GetFontSize();
    imgui.Text(display(en));
    imgui.SameLine();
    imgui.TextDisabled(('%s %s'):fmt(KIND_LABEL[en.kind], en.idstr or '?'));
    for _, p in ipairs(st.prob[en] or { }) do W.warn(p); end

    imgui.Dummy({ 0, fs * 0.2 });
    local ex = (en.names[1] ~= nil) and en.names[1].v or 'amp';
    imgui.Text('Names');
    imgui.SameLine();
    imgui.TextDisabled(('you type //%s or %s %s'):fmt(ex, PREFIX[en.kind] or '/ma', ex));
    W.hover('Extra names for this action. With heal as Cure II\'s name: //heal Name or /ma heal Name. '
        .. 'Case, spaces and punctuation do not matter. (Thorny\'s Xml Layout doc)\n'
        .. 'The action\'s own name always works too, so removing it here does not stop it: //panacea still finds'
        .. ' Panacea. (Shorthand reads every name from the game first: its Structs.h)');
    for i = 1, #en.names do
        if (value_row(en, en.names, i, 'name', ('sh_n_%s_%d'):fmt(st.sel, i))) then return; end -- the rest: next frame
    end
    add_row(en, 'name', st.add_name, 'Add name', 'sh_addn');

    imgui.Dummy({ 0, fs * 0.2 });
    imgui.Text('Commands');
    imgui.SameLine();
    imgui.TextDisabled(('you type it at the start of the line, like %s'):fmt((en.cmds[1] ~= nil) and en.cmds[1].v or '/castcure'));
    W.hover('What you type to use it. Shorthand checks the start of the line (case does not matter) and the rest is the '
        .. 'target: with /castcure as Cure II\'s command, /castcure Name casts Cure II on Name. (Thorny\'s processinput.cpp)');
    for i = 1, #en.cmds do
        if (value_row(en, en.cmds, i, 'command', ('sh_c_%s_%d'):fmt(st.sel, i))) then return; end
    end
    if (st.cmd_for ~= st.sel) then -- the game's syntax, unless the entry has it already
        local d = default_cmd(en);
        for _, c in ipairs(en.cmds) do if (c.v:lower() == d:lower()) then d = ''; end end
        st.add_cmd[1], st.cmd_for = d, st.sel;
    end
    add_row(en, 'command', st.add_cmd, 'Add command', 'sh_addc');
end

local function list_box()
    local fs = imgui.GetFontSize();
    local r = rows();
    imgui.BeginChild('##sh_list', { 0, -1 }, BORDER);
    local tx, nx = fs * 10, fs * 14.5;
    for i = 1, math.min(#r, MAX_ROWS) do
        local en = r[i];
        local k = key_of(en);
        if (imgui.Selectable(display(en) .. '##sh_r' .. i, st.sel == k)) then
            if (st.sel ~= k) then st.add_name[1], st.add_cmd[1] = '', ''; end
            st.sel, st.adding = k, false; -- a pick from the list leaves Add new
        end
        imgui.SameLine(tx);
        imgui.TextDisabled(KIND_LABEL[en.kind]);
        imgui.SameLine(nx);
        local bits = { };
        for _, n in ipairs(en.names) do bits[#bits + 1] = n.v; end
        for _, c in ipairs(en.cmds) do bits[#bits + 1] = c.v; end
        local t = (#bits > 0) and table.concat(bits, ', ') or '-';
        if (st.prob[en] ~= nil) then imgui.TextColored(W.accent(), '! ' .. t); else imgui.Text(t); end
    end
    if (#r == 0) then -- the filter that hides them
        local t;
        if (st.warn_only[1]) then
            t = (st.pcount == 0) and 'No warnings left. Untick "Only warnings" to see the rest.'
                or 'Nothing matches. Untick "Only warnings" to see the rest.';
        elseif (trim(st.q[1]) ~= '') then
            t = 'Nothing matches the search.' .. (st.used[1] and ' Untick "Only with names or commands" to search every action.' or '');
        elseif (st.kind ~= 'all') then
            t = 'None of this type here. Pick All.';
        else
            t = st.used[1] and 'Nothing matches. Untick "Only with names or commands" to see every action.' or 'Nothing here.';
        end
        imgui.TextDisabled(t);
    end
    if (#r > MAX_ROWS) then imgui.TextDisabled(('%d more: type more of a name to narrow the list.'):fmt(#r - MAX_ROWS)); end
    imgui.EndChild();
end

local function add_entry_box()
    local fs = imgui.GetFontSize();
    local pick = W.choice_row('Type', { { 'item', 'Item' }, { 'ability', 'Ability' }, { 'spell', 'Spell' },
        { 'weaponskill', 'Weaponskill' } }, st.new_kind, 'sh_nk', fs * 5);
    if (pick ~= nil) then st.new_kind = pick; st.find[1], st.new_id[1] = '', ''; end
    W.row_label('Find', fs * 5);
    imgui.PushItemWidth(-1);
    if (imgui.InputTextWithHint ~= nil) then imgui.InputTextWithHint('##sh_find', 'its name, like mog amp', st.find, 64);
    else imgui.InputText('##sh_find', st.find, 64); end
    imgui.PopItemWidth();
    W.hover('Searches the game\'s own names of this type (the ones Shorthand takes). Pick one to fill in its id.');
    if (trim(st.find[1]) ~= '') then
        local f = index(st.new_kind);
        if (not f.done) then
            imgui.TextDisabled(('Reading the game\'s item list... %d%%'):fmt(math.floor(f.at * 100 / RANGE.item[2])));
        else
            local hits, n = X.search(f.list, st.find[1], 12);
            for i, e in ipairs(hits) do
                local inside = st.m.by[st.new_kind .. ':' .. e.id] ~= nil;
                if (imgui.Selectable(('%s  (%d)%s##sh_fd%d'):fmt(e.n, e.id, inside and '  in the file' or '', i),
                    tostring(e.id) == st.new_id[1])) then
                    st.new_id[1] = tostring(e.id);
                end
            end
            if (n == 0) then imgui.TextDisabled('No ' .. st.new_kind .. ' has that name.'); end
            if (n > #hits) then imgui.TextDisabled(('%d more: type more of the name.'):fmt(n - #hits)); end
        end
    end
    W.row_label('Id', fs * 5);
    imgui.PushItemWidth(fs * 6);
    imgui.InputText('##sh_nid', st.new_id, 8, ImGuiInputTextFlags_CharsDecimal);
    imgui.PopItemWidth();
    W.hover('Or type the id: Find fills it in. Item ids are also on FFXIAH (the number in the item\'s address).');
    local id = tonumber(st.new_id[1] or '');
    if (id == nil) then
        imgui.TextDisabled('Find it by name (or type its id), then give it a name or a command.');
        return;
    end
    imgui.SameLine();
    local en = st.m.by[st.new_kind .. ':' .. id];
    if (en ~= nil) then
        imgui.TextDisabled(display(en) .. ' is in the file.');
        imgui.SameLine();
        if (imgui.SmallButton('Show it##sh_show')) then
            st.sel = key_of(en); st.q[1] = ''; st.kind = 'all'; st.used[1] = false; st.adding = false;
        end
        return;
    end
    local why = check({ kind = st.new_kind, id = id });
    if (why ~= nil) then W.warn(why); return; end
    imgui.Text(what(st.new_kind, id));
    local key = st.new_kind .. ':' .. id;
    if (st.new_for ~= key) then -- a new pick: its command starts as the game's syntax
        st.new_cmd[1], st.new_for = default_cmd({ kind = st.new_kind, id = id }), key;
    end
    local function add(tag, buf)
        if (apply(X.add_entry(st.text, st.m, st.new_kind, id, what(st.new_kind, id), tag, clean(tag, buf[1])))) then
            st.sel, st.adding = key, false;
            st.q[1], st.kind, st.warn_only[1] = '', 'all', false;
            st.new_id[1], st.new_name[1], st.new_cmd[1], st.find[1], st.new_for = '', '', '', '', nil;
        end
    end
    W.row_label('Name', fs * 5);
    imgui.PushItemWidth(-fs * 3.5);
    local ent = imgui.InputText('##sh_nname', st.new_name, 64, ImGuiInputTextFlags_EnterReturnsTrue);
    imgui.PopItemWidth();
    W.hover('A short name: you type //name (or /item name, /ma name...). Case, spaces and punctuation do not matter.');
    imgui.SameLine();
    if ((imgui.Button('Add##sh_nadd') or ent) and clean('name', st.new_name[1]) ~= '') then add('name', st.new_name); return; end
    W.row_label('Command', fs * 5);
    imgui.PushItemWidth(-fs * 3.5);
    local entc = imgui.InputText('##sh_ncmd', st.new_cmd, 256, ImGuiInputTextFlags_EnterReturnsTrue);
    imgui.PopItemWidth();
    W.hover('What you type to use it, like /castcure. Anything after it is the target. (Thorny\'s processinput.cpp)');
    imgui.SameLine();
    if ((imgui.Button('Add##sh_ncadd') or entc) and trim(st.new_cmd[1]) ~= '') then add('command', st.new_cmd); end
end

function S.page()
    local fs = imgui.GetFontSize();
    -- opened again after a while: pick up a new character's file or an outside edit (unless changes wait)
    if (not dirty() and ((st.text == nil and st.err == nil) or os.clock() - st.last > 1)) then
        local p = find_file();
        if (st.text == nil or p ~= st.path or read(p or '') ~= st.orig) then load(); end
    end
    st.last = os.clock();

    W.section('Shorthand', 'Edits the settings file of Thorny\'s Shorthand plugin. Shorthand itself stays a '
        .. 'separate plugin (/load shorthand).');
    if (st.err == 'none') then
        W.warn('No Shorthand file yet. /load shorthand once and it writes config/Shorthand/default.xml.', true);
        return;
    end
    if (st.err ~= nil or st.text == nil) then
        W.warn(st.err or 'Could not read the file.');
        if (imgui.Button('Read it again##sh_retry')) then load(); end
        return;
    end

    imgui.TextDisabled('File');
    imgui.SameLine();
    imgui.Text('config/Shorthand/' .. st.file);
    W.hover('The file Shorthand loads for this character: <Character>.xml when there is one, else default.xml.');
    if (dirty()) then
        if (imgui.Button('Save##sh_save')) then save(false); end
        W.hover('Backs up the file to config/addons/goomui/shorthand_backups/ (newest 20 kept), saves, then sends '
            .. '/shh reload.');
        imgui.SameLine();
        if (W.confirm('Undo all changes', 'sh_revert')) then apply(st.orig); st.conflict = false; say(nil); end
        imgui.SameLine();
        imgui.TextColored(W.accent(), 'Not saved yet');
    else
        if (imgui.Button('Read the file again##sh_reload')) then load(); say(nil); end
        W.hover('After you edit the file by hand.');
    end
    if (st.conflict) then
        W.warn(st.file .. ' changed on disk since it was read here.');
        if (imgui.Button('Save over it##sh_force')) then save(true); end
        W.hover('The file on disk still goes to the backups first.');
        imgui.SameLine();
        if (W.confirm('Drop my changes and read it', 'sh_drop')) then load(); say(nil); end
    end
    if (st.msg ~= nil) then W.warn(st.msg, not st.msg_bad); end

    W.section('Settings', 'Shorthand\'s <settings> block. Saved with the Save button.');
    if (W.choice(st.show_set and 'Hide settings' or 'Show settings', false, 'sh_showset')) then st.show_set = not st.show_set; end
    if (st.show_set) then
        for _, d in ipairs(X.SETTINGS) do
            local on, written = X.setting(st.text, st.m, d);
            local ui = SETTING_UI[d.key];
            local v = { on };
            if (imgui.Checkbox(ui[1] .. '##sh_set_' .. d.key, v)) then
                local val = v[1] and 'true' or 'false';
                if (written) then apply(X.set_value(st.text, st.m.set[d.key], val));
                else apply(X.add_setting(st.text, st.m, d.key, val)); end
            end
            W.hover(ui[2] .. (written and '' or (' Not in the file: Shorthand\'s default, ' .. (d.def and 'on' or 'off') .. '.')));
        end
    end

    W.section('Shortcuts', 'Each ability, spell, weaponskill or item in the file, with its names and commands.');
    imgui.PushItemWidth(fs * 16);
    imgui.InputTextWithHint('##sh_q', 'Search: name, command, id', st.q, 64);
    imgui.PopItemWidth();
    W.hover('Every word must match. Case, spaces and punctuation do not matter, as in Shorthand: "holycircle" finds '
        .. 'Holy Circle.');
    if ((st.q[1] or '') ~= '') then
        imgui.SameLine();
        if (imgui.SmallButton('Clear##sh_qx')) then st.q[1] = ''; end
    end
    imgui.SameLine();
    if (W.choice(st.adding and 'Cancel add new' or 'Add new', st.adding, 'sh_addnew')) then st.adding = not st.adding; end
    W.hover('Add an item, ability, spell or weaponskill that is not in the file yet (on the right).');
    imgui.Checkbox('Only with names or commands##sh_used', st.used);
    W.hover('Untick to list every action in the file, to give one its first name.');
    if (st.pcount > 0 or st.warn_only[1]) then -- (kept while it is on, so it can be turned off at 0)
        imgui.SameLine();
        imgui.Checkbox(('Only warnings (%d)##sh_warn'):fmt(st.pcount), st.warn_only);
        W.hover('Names or commands used twice, ids Shorthand turns down, empty values.');
    end
    rows(); -- (the counts on the buttons)
    local c = st.counts;
    local pick = W.choice_row('Show', {
        { 'all', ('All %d'):fmt(c.all or 0) }, { 'ability', ('Abilities %d'):fmt(c.ability or 0) },
        { 'spell', ('Spells %d'):fmt(c.spell or 0) }, { 'weaponskill', ('Weaponskills %d'):fmt(c.weaponskill or 0) },
        { 'item', ('Items %d'):fmt(c.item or 0) } }, st.kind, 'sh_kind', fs * 4);
    if (pick ~= nil) then st.kind = pick; end
    pick = W.choice_row('Order', { { 'file', 'As in the file' }, { 'az', 'A to Z' } }, st.sort, 'sh_sort', fs * 4);
    if (pick ~= nil) then st.sort = pick; end

    -- the list on the left; on the right the one picked (or Add new), with Save right there
    local aw, ah = imgui.GetContentRegionAvail();
    aw = aw or fs * 40;
    local h = math.max(fs * 18, (ah or 0) - fs * 0.5);
    imgui.BeginChild('##sh_left', { math.floor(aw * 0.5), h });
    local before = st.sel;
    list_box();
    if (st.sel ~= before) then st.adding = false; end
    imgui.EndChild();
    imgui.SameLine();
    imgui.BeginChild('##sh_right', { 0, h }, BORDER);
    if (dirty()) then
        imgui.TextColored(W.accent(), 'Not saved yet');
        imgui.SameLine();
        if (imgui.Button('Save##sh_save2')) then save(false); end
        W.hover('Saves the file (backed up first), then sends /shh reload so Shorthand uses it at once.');
        imgui.SameLine();
        if (W.confirm('Undo all changes', 'sh_revert2')) then apply(st.orig); st.conflict = false; say(nil); end
        imgui.Separator();
    elseif (st.msg ~= nil) then
        W.warn(st.msg, not st.msg_bad);
        imgui.Separator();
    end
    local en = selected();
    if (st.adding) then
        imgui.AlignTextToFramePadding();
        imgui.TextColored(W.accent(), 'Add new');
        imgui.SameLine();
        if (imgui.Button('Cancel##sh_addx')) then st.adding = false; end
        W.hover('Back to the one picked in the list.');
        add_entry_box();
    elseif (en ~= nil) then
        editor(en);
    else
        imgui.TextDisabled('Pick one on the left to edit it, or press Add new.');
    end
    imgui.EndChild();
end

return S;
