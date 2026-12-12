--[[
* goomui Settings > Battle log: the battle log's (SimpleLog's) options, filters and colours as goomui pages, in place of
* SimpleLog's own window. Each change is saved at once (modules/chatlog.lua M.save) for this character.
* Tabs (nav, under Battle log): 1 Messages, 2 Filters, 3 Colours.
]]--

require('common');
local imgui = require('imgui');
local W     = require('modules/widgets');
local boxpick = require('modules/boxpick');

local P = { TABS = { 'Messages', 'Filters', 'Colours' } };

local cl = nil;            -- modules/chatlog (set by draw)
local who, at = 'me', 'me';   -- Filters: whose actions; for monsters, done to whom
local pick = { list = nil, more = { false } };   -- Colours picker: the numbers More colours lists; More open

-- checkbox on a SimpleLog table; saved at once (what: 'settings' | 'filters')
local function cfg_check(label, t, key, what, tip)
    local v = { t[key] == true };
    local hit = imgui.Checkbox(label, v);
    if (hit) then
        t[key] = v[1];
        cl.save(what);
    end
    if (tip ~= nil) then W.hover(tip); end
    return hit;
end

----------------------------------------------------------------------------------------------------
-- Messages (config.lua: mode / lang)
----------------------------------------------------------------------------------------------------
local LANGS = { { 'en', 'English' }, { 'jp', 'Japanese' } };

local function tab_messages(s)
    local m, fs = s.mode, imgui.GetFontSize();
    W.section('Shorter lines');
    cfg_check('Short battle lines##cl_simplify', m, 'simplify', 'settings',
        'SimpleLog\'s own short line for each action. Off: the game\'s usual sentences.');
    cfg_check('One line for many targets##cl_ctarg', m, 'condensetargets', 'settings',
        'The same action on several targets (e.g. an area spell) on one line.');
    if (m.condensetargets) then
        imgui.Indent(fs);
        cfg_check('Count the targets##cl_tnum', m, 'targetnumber', 'settings',
            'Starts the line with {3}: when there is more than one target.');
        cfg_check('Same names once, with a count##cl_tname', m, 'condensetargetname', 'settings',
            'Five targets with one name: the name once, then {5}.');
        cfg_check('Oxford comma##cl_oxford', m, 'oxford', 'settings', 'A, B, and C.');
        cfg_check('Commas only##cl_comma', m, 'commamode', 'settings', 'A, B, C (no "and").');
        imgui.Unindent(fs);
    end
    cfg_check('One line for several hits##cl_cdmg', m, 'condensedamage', 'settings',
        'Several hits on one target in one action (a round of melee, a multi-hit weapon skill) on one line.');
    if (m.condensedamage) then
        imgui.Indent(fs);
        cfg_check('Count the hits##cl_swing', m, 'swingnumber', 'settings', 'Shows [3] before the line.');
        cfg_check('Add the damage up##cl_sum', m, 'sumdamage', 'settings', 'One total. Off: each hit, with commas.');
        cfg_check('Crits on the same line##cl_crits', m, 'condensecrits', 'settings',
            'Critical hits join the normal hits\' line.');
        imgui.Unindent(fs);
    end

    W.section('Show');
    cfg_check('Repeated messages once##cl_multi', m, 'cancelmultimsg', 'settings', 'Shows "Equipment changed" and "can\'t do that now" lines once when they repeat within a second.');
    cfg_check('Pet owners\' names##cl_owner', m, 'showpetownernames', 'settings', 'The owner\'s name after a pet\'s.');
    cfg_check('Crafting results early##cl_craft', m, 'crafting', 'settings',
        'The synthesis result in the log as soon as it is known.');
    cfg_check('Blocked!##cl_block', m, 'showblocks', 'settings', 'Adds Blocked! to a blocked hit.');
    cfg_check('Guarded!##cl_guard', m, 'showguards', 'settings', 'Adds Guarded! to a guarded hit.');
    cfg_check('Critical weapon skills##cl_critws', m, 'showcritws', 'settings',
        'Adds Critical Hit! to a weapon skill that crits.');
    cfg_check('Lucky / Unlucky rolls##cl_roll', m, 'showrollinfo', 'settings',
        'Adds (Lucky Roll!) or (Unlucky Roll!) to a Phantom Roll line.');

    if (W.advanced('chatlog')) then
        local cur = s.lang.msg_text;
        local k = W.choice_row('Language', LANGS, cur, 'cl_lang', fs * 6);
        if (k ~= nil and k ~= cur) then
            s.lang.msg_text = k;
            s.lang.object = (k == 'jp') and 2 or 1;
            s.lang.internal = (k == 'jp') and 1 or 2;
            cl.save('settings');
        end
        W.hover('Japanese is SimpleLog\'s experimental option.');
        cfg_check('Debug messages##cl_debug', m, 'show_debug_messages', 'settings',
            'A line when a target cannot be found.');
        W.advanced_end();
    end
end

----------------------------------------------------------------------------------------------------
-- Filters (default_filters.lua or <JOB>.lua). true = hide.
----------------------------------------------------------------------------------------------------
local WHO = {
    { 'me', 'You' }, { 'party', 'Party' }, { 'alliance', 'Alliance' }, { 'others', 'Others' },
    { 'my_pet', 'Your pet' }, { 'my_fellow', 'Your fellow' }, { 'other_pets', 'Others\' pets' },
    { 'enemies', 'Claimed monsters' }, { 'monsters', 'Other monsters' },
};
local AT = WHO;   -- monsters acting on the same kinds of target
local KINDS = {
    { 'melee', 'Melee', 'Melee ("white") damage.' },
    { 'ranged', 'Ranged', 'Ranged attacks.' },
    { 'damage', 'Damage', 'Damage from spells, abilities and weapon skills.' },
    { 'healing', 'Healing', 'Healing.' },
    { 'misses', 'Misses', 'Misses.' },
    { 'items', 'Items', '"Name used an item. Name gains the effect of Reraise."' },
    { 'uses', 'Uses', '"Name uses an item."' },
    { 'readies', 'Readies', '"Name readies ..."' },
    { 'casting', 'Casting', '"Name begins casting ..."' },
};

local function tab_filters(fl, st)
    local fs = imgui.GetFontSize();
    local x = fs * 6.5;
    local job = cl.job_file();
    local mine = (job ~= nil and st.CurrentFilters == job);
    local k = W.choice_row('Filters for', { { 'all', 'All jobs' }, { 'job', (job or '?'):gsub('%.lua$', '') .. ' only' } },
        mine and 'job' or 'all', 'cl_fjob', x);
    if (k ~= nil and (k == 'job') ~= mine) then cl.set_job_filters(k == 'job'); return; end
    W.hover('This job only: its own filters (a copy of these to start), used while you are on it. All jobs again: '
        .. 'that copy is removed.');

    W.section('Hide');
    who = W.choice_row('Whose actions', WHO, who, 'cl_who', x) or who;
    local t = fl[who];
    if (who == 'enemies' or who == 'monsters') then
        at = W.choice_row('Done to', AT, at, 'cl_at', x) or at;
        W.hover((who == 'enemies') and 'Monsters your party has claimed, acting on ...'
            or 'Monsters not claimed by your party, acting on ...');
        t = (t ~= nil) and t[at] or nil;
    end
    if (t == nil) then imgui.TextDisabled('Not in this filter file.'); return; end

    imgui.Dummy({ 0, fs * 0.2 });
    cfg_check('Hide all of it##cl_fall', t, 'all', 'filters', 'Every message of this kind.');
    if (not t.all) then
        local cx = imgui.GetCursorPosX();
        for i, e in ipairs(KINDS) do
            local col = (i - 1) % 3;
            if (col > 0) then imgui.SameLine(cx + fs * 9 * col); end
            cfg_check(e[2] .. '##cl_f_' .. e[1], t, e[1], 'filters');
            if (imgui.IsItemHovered()) then imgui.SetTooltip(e[3]); end
        end
    end
    if (who == 'me') then
        imgui.Dummy({ 0, fs * 0.2 });
        cfg_check('Always show actions on you##cl_ftarget', t, 'target', 'filters',
            'Anything done to you shows, even when the actor\'s messages are hidden.');
    end
end

----------------------------------------------------------------------------------------------------
-- Colours (chat_colors.lua): numbers, as the game client draws them (only the chat log can show them)
----------------------------------------------------------------------------------------------------
local GROUPS = {
    { 'Your party', { { 'p0', 'You' }, { 'p1', 'Member 2' }, { 'p2', 'Member 3' }, { 'p3', 'Member 4' },
        { 'p4', 'Member 5' }, { 'p5', 'Member 6' } } },
    { 'Alliance: second party', { { 'al0', 'Member 1' }, { 'al1', 'Member 2' }, { 'al2', 'Member 3' },
        { 'al3', 'Member 4' }, { 'al4', 'Member 5' }, { 'al5', 'Member 6' } } },
    { 'Alliance: third party', { { 'a20', 'Member 1' }, { 'a21', 'Member 2' }, { 'a22', 'Member 3' },
        { 'a23', 'Member 4' }, { 'a24', 'Member 5' }, { 'a25', 'Member 6' } } },
    { 'Others', { { 'other', 'Other players' }, { 'mob', 'Monsters' } } },
    { 'Damage', { { 'mydmg', 'Yours' }, { 'partydmg', 'Party' }, { 'allydmg', 'Alliance' }, { 'otherdmg', 'Others' },
        { 'mobdmg', 'Monsters' } } },
    { 'Action names', { { 'spellcol', 'Spells' }, { 'mobspellcol', 'Monster spells' }, { 'abilcol', 'Abilities' },
        { 'wscol', 'Weapon skills' }, { 'mobwscol', 'Monster TP moves' }, { 'statuscol', 'Status effects' },
        { 'enfeebcol', 'Enfeebles' }, { 'itemcol', 'Items' } } },
};

-- Colour numbers that are one of the game's own Font Colors settings (Windower's chat colour list, libs/chat/colors.lua:
-- 0x1F n, as SimpleLog writes 1-255), so they look like that setting does in the player's own game.
-- { number, 'same as' name, the setting in the game's Font Colors options }
local NAMED = {
    { 1, 'Say text', 'Chat > Immediate vicinity (Say)' }, { 2, 'Shout text', 'Chat > Wide area (Shout)' },
    { 3, 'Yell text', 'Chat > Extremely wide area (Yell)' }, { 4, 'Tell text', 'Chat > Tell target only (Tell)' },
    { 5, 'Party text', 'Chat > All party members (Party)' }, { 6, 'Linkshell text', 'Chat > Linkshell group' },
    { 7, 'Emote text', 'Chat > Emotes' }, { 17, 'Message text', 'Chat > Messages' },
    { 142, 'NPC text', 'Chat > NPC Conversations' },
    { 30, 'Your healing', 'For Self > HP/MP you recover' }, { 28, 'Your HP loss', 'For Self > HP/MP you lose' },
    { 56, 'Your buffs', 'For Self > Beneficial effects you are granted' },
    { 57, 'Your debuffs', 'For Self > Detrimental effects you receive' },
    { 59, 'Your resists', 'For Self > Effects you resist' }, { 29, 'Your evades', 'For Self > Actions you evade' },
    { 22, 'Others\' healing', 'For Others > HP/MP others recover' },
    { 20, 'Others\' HP loss', 'For Others > HP/MP others lose' },
    { 60, 'Others\' buffs', 'For Others > Beneficial effects others are granted' },
    { 61, 'Others\' debuffs', 'For Others > Detrimental effects others receive' },
    { 63, 'Others\' resists', 'For Others > Effects others resist' },
    { 21, 'Others\' evades', 'For Others > Actions others evade' },
    { 8, 'Calls for help', 'System > Calls for help' }, { 50, 'Battle text', 'System > Standard battle messages' },
    { 121, 'System text', 'System > Basic system messages' },
};
local NAME_OF = { };
for _, e in ipairs(NAMED) do NAME_OF[e[1]] = e; end

-- party / alliance member names for the examples (slot 0-17), else nil
local function member(i)
    local ok, n = pcall(function () return AshitaCore:GetMemoryManager():GetParty():GetMemberName(i); end);
    return (ok and type(n) == 'string' and n ~= '') and n or nil;
end

-- each row's short example: { text, colour key or nil } pieces (the row's own key is the part it colours)
local function example(key)
    local me = member(0) or 'You';
    local slot = (key:match('^p%d$') and 0) or (key:match('^al%d$') and 6) or (key:match('^a2%d$') and 12) or nil;
    if (slot ~= nil) then
        local d = tonumber(key:sub(-1));
        local who = (key == 'p0') and me or member(slot + d) or ('Member ' .. (d + 1));
        return { { who, key }, { ' hits for 120' } };
    end
    local E = {
        other = { { 'Someone', 'other' }, { ' hits for 35' } },
        mob = { { 'Goblin', 'mob' }, { ' hits you for 30' } },
        mydmg = { { me, 'p0' }, { ' hits for ' }, { '120', 'mydmg' } },
        partydmg = { { member(1) or 'Member 2', 'p1' }, { ' hits for ' }, { '98', 'partydmg' } },
        allydmg = { { member(6) or 'Member 1', 'al0' }, { ' hits for ' }, { '87', 'allydmg' } },
        otherdmg = { { 'Someone', 'other' }, { ' hits for ' }, { '35', 'otherdmg' } },
        mobdmg = { { 'Goblin', 'mob' }, { ' hits you for ' }, { '30', 'mobdmg' } },
        spellcol = { { me, 'p0' }, { ' casts ' }, { 'Fire IV', 'spellcol' } },
        mobspellcol = { { 'Goblin', 'mob' }, { ' casts ' }, { 'Blizzard', 'mobspellcol' } },
        abilcol = { { me, 'p0' }, { ' uses ' }, { 'Provoke', 'abilcol' } },
        wscol = { { me, 'p0' }, { ' uses ' }, { 'Savage Blade', 'wscol' } },
        mobwscol = { { 'Goblin', 'mob' }, { ' uses ' }, { 'Goblin Rush', 'mobwscol' } },
        statuscol = { { me, 'p0' }, { ' gains ' }, { 'Protect', 'statuscol' } },
        enfeebcol = { { 'Goblin', 'mob' }, { ' gets ' }, { 'Paralysis', 'enfeebcol' } },
        itemcol = { { me, 'p0' }, { ' uses ' }, { 'Hi-Potion', 'itemcol' } },
    };
    return E[key] or { { key, key } };
end

-- the example in this window: the part the row colours in plain text, underlined, the rest dim. (Its real colour
-- can't be drawn here: the game decides it. An underline says which part without pretending to be the colour.)
local UNDER = nil;
local function draw_example(keys, line)
    local fs, fh = imgui.GetFontSize(), imgui.GetFrameHeight();
    UNDER = UNDER or imgui.GetColorU32({ 0.85, 0.85, 0.85, 0.9 });
    imgui.AlignTextToFramePadding();
    imgui.BeginGroup();
    for i, piece in ipairs(line) do
        if (i > 1) then imgui.SameLine(0, 0); end
        if (piece[2] ~= nil and keys[piece[2]]) then
            local x, y = imgui.GetCursorScreenPos();
            imgui.Text(piece[1]);
            local yy = y + (fh + fs) / 2;
            imgui.GetWindowDrawList():AddLine({ x, yy }, { x + (imgui.CalcTextSize(piece[1]) or 0), yy }, UNDER, 1);
        else
            imgui.TextDisabled(piece[1]);
        end
    end
    imgui.EndGroup();
end

-- the example in the chat log, every coloured part in its real colour
local function chat_example(co, line)
    local out = { };
    for _, piece in ipairs(line) do
        out[#out + 1] = (piece[2] ~= nil) and cl.colour_text(co[piece[2]], piece[1]) or piece[1];
    end
    AshitaCore:GetChatManager():AddChatMessage(6, false, table.concat(out));
end

-- a row's colour, by name: 'Emote text', 'Colour 204', 'Game's own'; 'Mixed': a group's rows differ (n nil)
local function colour_name(n)
    if (n == nil) then return 'Mixed'; end
    if (n == 0) then return 'Game\'s own'; end
    local e = NAME_OF[n];
    return (e ~= nil) and e[2] or ('Colour %d'):fmt(n);
end
local function colour_tip(n)
    if (n == nil) then return 'Its rows have different colours. Click to give them all one.'; end
    if (n == 0) then return 'The game\'s own colour for the line. Click to pick one.'; end
    local e = NAME_OF[n];
    if (e ~= nil) then
        return ('Looks like your %s in game (Font Colors > %s; colour %d). Click to pick another.')
            :fmt(e[2]:lower(), e[3], n);
    end
    return ('Colour %d. Click to pick another.'):fmt(n);
end

-- the row just picked: 'Shown in chat' beside it for a few seconds
local shown = { id = nil, t = 0 };

-- rows: { key = true } being set; lines: their examples, printed in chat at once in the new colour
local function set_colour(co, rows, n, lines, id)
    for k in pairs(rows) do co[k] = n; end
    cl.save('colors');
    for _, l in ipairs(lines) do chat_example(co, l); end
    shown.id, shown.t = id, os.clock();
end

-- the picker, a popup by the row: the game's named text colours (in the Font Colors groups), Game's own, and
-- behind More colours every other number. A click sets it, prints the example in chat in it, and closes.
local SECTIONS = { { 'Chat', 'Chat' }, { 'For Self', 'Yours' }, { 'For Others', 'Others\'' }, { 'System', 'System' } };
local NAMED_W = nil;
local function picker(co, rows, cur, lines, id)
    local fs = imgui.GetFontSize();
    local function take(n) set_colour(co, rows, n, lines, id); imgui.CloseCurrentPopup(); end
    if (NAMED_W == nil) then
        NAMED_W = 0;
        for _, e in ipairs(NAMED) do NAMED_W = math.max(NAMED_W, W.button_w(e[2])); end
    end
    imgui.TextDisabled('Looks like this text in your game:');
    for _, sec in ipairs(SECTIONS) do
        imgui.TextDisabled(sec[2]);
        local k = 0;
        for _, e in ipairs(NAMED) do
            if (e[3]:sub(1, #sec[1] + 2) == sec[1] .. ' >') then
                if (k % 3 ~= 0) then imgui.SameLine(0, fs * 0.2); end
                k = k + 1;
                if (W.choice(e[2], e[1] == cur, 'cl_pn' .. e[1], { NAMED_W, 0 })) then take(e[1]); end
                W.hover(('Colour %d: your game\'s Font Colors > %s.'):fmt(e[1], e[3]));
            end
        end
    end
    imgui.Separator();
    if (W.choice('Game\'s own', cur == 0, 'cl_pk0')) then take(0); end
    W.hover('No colour of its own: the part keeps the colour the game gives the line.');
    imgui.SameLine();
    imgui.Checkbox('More colours##cl_pmore', pick.more);
    W.hover('Every other colour number. They don\'t follow your game\'s options; only your chat log shows them.');
    if (not pick.more[1]) then return; end
    if (imgui.Button('Show every number in chat##cl_pkt')) then cl.colour_test(); end
    W.hover('Every number below, each in its colour, in your chat log.');
    pick.list = pick.list or cl.colour_list();
    local bw = { fs * 2.4, 0 };
    for i, n in ipairs(pick.list) do
        if ((i - 1) % 14 ~= 0) then imgui.SameLine(0, fs * 0.2); end
        if (W.choice(tostring(n), n == cur, 'cl_pk' .. n, bw)) then take(n); end
        if (NAME_OF[n] ~= nil) then W.hover(('Same as your %s.'):fmt(NAME_OF[n][2]:lower())); end
    end
end

-- Schemes: built in first, then the player's own (every character)
local BUILT_IN = { 'SimpleLog\'s colours', 'Game\'s own (no colours)' };
local sch = { sel = 1, name = nil };
local function schemes(co)
    local fs = imgui.GetFontSize();
    local own, names = cl.schemes();
    local list = { BUILT_IN[1], BUILT_IN[2] };
    for _, n in ipairs(names) do list[#list + 1] = n; end
    if (sch.sel > #list) then sch.sel = 1; end
    W.section('Schemes');
    imgui.SetNextItemWidth(fs * 14);
    if (imgui.BeginCombo('##cl_sch', list[sch.sel])) then
        for i, n in ipairs(list) do
            if (i == 3) then imgui.Separator(); end
            if (imgui.Selectable(n .. '##cl_sch' .. i, i == sch.sel)) then sch.sel = i; end
        end
        imgui.EndCombo();
    end
    W.hover('A whole set of colours at once. Your own are saved for every character.');
    imgui.SameLine();
    if (imgui.Button('Use##cl_schuse')) then
        local from;
        if (sch.sel == 1) then from = cl.default_colours();
        elseif (sch.sel == 2) then
            from = { };
            for k in pairs(co) do from[k] = 0; end
        else from = own[list[sch.sel]] or { }; end
        cl.use_scheme(co, from, GROUPS);
    end
    W.hover('Puts this scheme on this character\'s colours (saved at once) and shows them in chat.');
    if (sch.sel > 2) then
        imgui.SameLine();
        if (W.confirm('Delete', 'cl_schdel')) then cl.delete_scheme(list[sch.sel]); sch.sel = 1; end
    end
    sch.name = sch.name or { '' };
    imgui.SetNextItemWidth(fs * 14);
    if (imgui.InputTextWithHint ~= nil) then imgui.InputTextWithHint('##cl_schname', 'name for your colours', sch.name, 32);
    else imgui.InputText('##cl_schname', sch.name, 32); end
    imgui.SameLine();
    local nm = (sch.name[1] or ''):gsub('^%s+', ''):gsub('%s+$', '');
    if (imgui.Button('Save mine as##cl_schsave') and nm ~= '' and nm ~= BUILT_IN[1] and nm ~= BUILT_IN[2]) then
        if (cl.save_scheme(nm, co)) then
            sch.name[1] = '';
            local _, nn = cl.schemes();
            for i, n in ipairs(nn) do if (n == nm) then sch.sel = i + 2; end end
        end
    end
    W.hover('Saves these colours as a scheme (same name: replaced), to use on any character.');
end

-- Colour code: 'GOOMCOL1:' then each key of GROUPS, in order, as two base-36 digits (0-508)
local CODE, B36 = 'GOOMCOL1:', '0123456789abcdefghijklmnopqrstuvwxyz';
local KEYS = { };
for _, g in ipairs(GROUPS) do for _, r in ipairs(g[2]) do KEYS[#KEYS + 1] = r[1]; end end

local function code_of(co)
    local out = { CODE };
    for _, k in ipairs(KEYS) do
        local n = math.floor(tonumber(co[k]) or 0);
        if (n < 0 or n > 508) then n = 0; end
        local hi, lo = math.floor(n / 36) + 1, n % 36 + 1;
        out[#out + 1] = B36:sub(hi, hi) .. B36:sub(lo, lo);
    end
    return table.concat(out);
end

-- key -> number, or nil when the text is not a whole colour code
local function code_read(text)
    local body = (text or ''):match('GOOMCOL1:(%w+)');
    if (body == nil or #body ~= #KEYS * 2) then return nil; end
    local t = { };
    for i, k in ipairs(KEYS) do
        local n = tonumber(body:sub(i * 2 - 1, i * 2), 36);
        if (n == nil or n > 508) then return nil; end
        t[k] = n;
    end
    return t;
end

local share = { msg = nil };
local function sharing(co)
    if (imgui.Button('Copy code##cl_ccode')) then
        imgui.SetClipboardText(code_of(co));
        share.msg = 'Code copied: paste it to a friend or another character.';
    end
    W.hover('These colours as a short code, on your clipboard.');
    imgui.SameLine();
    if (imgui.Button('Paste code##cl_pcode')) then
        local t = code_read(imgui.GetClipboardText());
        if (t == nil) then share.msg = 'Your clipboard has no colour code (it starts GOOMCOL1:).';
        else cl.use_scheme(co, t, GROUPS); share.msg = 'Colours set from the code and shown in chat.'; end
    end
    W.hover('Sets this character\'s colours from a code on your clipboard (saved at once).');
    imgui.SameLine();
    if (imgui.Button('Copy to character...##cl_cto')) then share.open = true; end
    W.hover('These colours onto your other characters.');
    if (share.msg ~= nil) then imgui.TextDisabled(share.msg); end
end

local function copy_popup(co)
    if (share.open) then imgui.OpenPopup('##cl_copyto'); share.open = false; end
    if (not imgui.BeginPopup('##cl_copyto')) then return; end
    imgui.Text('Copy these colours to:');
    local n = boxpick.draw('cl_col');
    imgui.TextDisabled('Logged-in characters reload them (needs MultiSend); the rest use them when they log in.');
    if (n > 0 and imgui.Button(('Copy to %d##cl_cgo'):fmt(n))) then
        local root = boxpick.where();
        local dirs = boxpick.targets();
        local done = (root ~= nil) and cl.copy_colours(co, root, dirs) or 0;
        AshitaCore:GetChatManager():QueueCommand(-1, '/mso /goomui reloadcfg');
        share.msg = ('Colours copied to %d character(s).'):fmt(done);
        imgui.CloseCurrentPopup();
    end
    imgui.EndPopup();
end

-- one row: label, colour button (its picker pops up by it), example (click: shown in chat). id: the row;
-- rows: keys it sets
local function colour_row(co, id, label, rows, line, lines, x, bw)
    local n = nil;
    for k in pairs(rows) do
        local v = tonumber(co[k]) or 0;
        if (n == nil) then n = v; elseif (n ~= v) then n = false; break; end
    end
    if (n == false) then n = nil; end
    local pid = '##cl_pick_' .. id;
    W.row_label(label, x);
    if (imgui.Button(colour_name(n) .. '##cl_c_' .. id, bw)) then imgui.OpenPopup(pid); end
    W.hover(colour_tip(n));
    imgui.SameLine();
    draw_example(rows, line);
    if (imgui.IsItemHovered()) then imgui.SetTooltip('Click to see this in chat in its colours.'); end
    if (imgui.IsItemClicked ~= nil and imgui.IsItemClicked()) then
        for _, l in ipairs(lines) do chat_example(co, l); end
        shown.id, shown.t = id, os.clock();
    end
    if (shown.id == id and os.clock() - shown.t < 4) then
        imgui.SameLine();
        imgui.TextDisabled('< shown in your chat log');
    end
    if (imgui.BeginPopup(pid)) then
        picker(co, rows, n, lines, id);
        imgui.EndPopup();
    end
end

local opened = false;   -- (the first group starts open)
local function tab_colours(co)
    local fs = imgui.GetFontSize();
    local x, bw = fs * 8, { fs * 12, 0 };
    for gi, g in ipairs(GROUPS) do
        if (not opened and gi == 1 and imgui.SetNextItemOpen ~= nil) then imgui.SetNextItemOpen(true); opened = true; end
        if (imgui.TreeNode(g[1] .. '##cl_g' .. gi)) then
            local rows, lines = { }, { };
            for _, r in ipairs(g[2]) do rows[r[1]] = true; lines[#lines + 1] = example(r[1]); end
            colour_row(co, 'g' .. gi, 'All', rows, lines[1], lines, x, bw);
            local each = (gi <= 3) and 'Set each member' or 'Set each one';
            if (imgui.TreeNode(each .. '##cl_ge' .. gi)) then
                for i, r in ipairs(g[2]) do colour_row(co, r[1], r[2], { [r[1]] = true }, lines[i], { lines[i] }, x, bw); end
                imgui.TreePop();
            end
            imgui.TreePop();
        end
    end

    W.section('Share and save');
    if (imgui.Button('Show all in chat##cl_cmine')) then
        for _, g in ipairs(GROUPS) do for _, r in ipairs(g[2]) do chat_example(co, example(r[1])); end end
    end
    W.hover('Every example above in your chat log, in its colours (the game draws them, so only the chat log can).');
    imgui.SameLine();
    sharing(co);
    schemes(co);
    copy_popup(co);
end

----------------------------------------------------------------------------------------------------
-- tab: 1-3 (P.TABS); chatlog: modules/chatlog (running)
function P.draw(tab, chatlog)
    cl = chatlog;
    local s, fl, co, st = cl.data();
    if (s == nil) then imgui.TextDisabled('The battle log is still loading.'); return; end
    if (cl.saving_off()) then
        imgui.TextColored({ 1.0, 0.45, 0.40, 1.0 }, 'A battle log file did not load (see chat): changes are not saved.');
    end
    if (tab == 2) then tab_filters(fl, st);
    elseif (tab == 3) then tab_colours(co);
    else tab_messages(s); end
end

return P;
