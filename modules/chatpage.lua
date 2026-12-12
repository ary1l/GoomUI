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
local pick = { key = nil, list = nil };   -- Colours: the row whose colour is being picked

-- checkbox on a SimpleLog table; saved at once (what: 'settings' | 'filters')
local function cfg_check(label, t, key, what, tip)
    local v = { t[key] == true };
    local hit = imgui.Checkbox(label, v);
    if (hit) then
        t[key] = v[1];
        cl.save(what);
    end
    if (tip ~= nil) then W.tip(tip); end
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
        W.tip('Japanese is SimpleLog\'s experimental option.');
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
    W.tip('This job only: its own filters (a copy of these to start), used while you are on it. All jobs again: '
        .. 'that copy is removed.');

    W.section('Hide');
    who = W.choice_row('Whose actions', WHO, who, 'cl_who', x) or who;
    local t = fl[who];
    if (who == 'enemies' or who == 'monsters') then
        at = W.choice_row('Done to', AT, at, 'cl_at', x) or at;
        W.tip((who == 'enemies') and 'Monsters your party has claimed, acting on ...'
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

local function set_colour(co, key, n, label)
    co[key] = n;
    cl.save('colors');
    cl.sample(n, label);
end

local function picker(co)
    if (pick.key == nil) then return; end
    if (not imgui.BeginPopup('##cl_pick')) then pick.key = nil; return; end
    local fs = imgui.GetFontSize();
    local cur = tonumber(co[pick.key]) or 0;
    imgui.Text(pick.label);
    imgui.TextDisabled('Click a number: a sample line in that colour shows in your chat log.');
    if (W.choice('Game\'s own', cur == 0, 'cl_pk0')) then
        set_colour(co, pick.key, 0, pick.label);
        imgui.CloseCurrentPopup();
    end
    W.hover('No colour of its own: the line keeps the colour the game gives it.');
    imgui.SameLine();
    if (imgui.Button('Show every colour in chat##cl_pkt')) then cl.colour_test(); end
    W.hover('Every number below, each in its colour, in your chat log: find the one you want there.');
    pick.list = pick.list or cl.colour_list();
    local bw = { fs * 2.4, 0 };
    for i, n in ipairs(pick.list) do
        if ((i - 1) % 12 ~= 0) then imgui.SameLine(0, fs * 0.2); end
        if (W.choice(tostring(n), n == cur, 'cl_pk' .. n, bw)) then
            set_colour(co, pick.key, n, pick.label);
            imgui.CloseCurrentPopup();
        end
    end
    imgui.EndPopup();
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

local function tab_colours(co)
    local fs = imgui.GetFontSize();
    imgui.PushTextWrapPos(0);
    imgui.TextDisabled('The game draws these colours, so they show only in your chat log. Click a number to change it.');
    imgui.PopTextWrapPos();
    if (imgui.Button('Show mine in chat##cl_cmine')) then cl.show_colours(co, GROUPS); end
    W.hover('Each group below, each name in its colour, in your chat log.');
    imgui.SameLine();
    if (imgui.Button('Show every colour in chat##cl_ctest')) then cl.colour_test(); end
    W.hover('Every number you can pick, each in its colour, in your chat log.');
    sharing(co);
    schemes(co);

    W.section('Colours');
    local x, bw = fs * 10, { fs * 4, 0 };
    for gi, g in ipairs(GROUPS) do
        if (imgui.TreeNode(g[1] .. '##cl_g' .. gi)) then
            for _, r in ipairs(g[2]) do
                local n = tonumber(co[r[1]]) or 0;
                W.row_label(r[2], x);
                if (imgui.Button(((n == 0) and 'Game\'s' or tostring(n)) .. '##cl_c_' .. r[1], bw)) then
                    pick.key, pick.label, pick.open = r[1], g[1] .. ': ' .. r[2], true;
                end
                W.hover((n == 0) and 'The game\'s own colour. Click to pick one.' or ('Colour ' .. n .. '. Click to pick another.'));
                imgui.SameLine();
                if (imgui.SmallButton('Sample##cl_cs_' .. r[1])) then cl.sample(n, g[1] .. ': ' .. r[2]); end
                W.hover('A line in this colour in your chat log.');
            end
            if (imgui.SmallButton('Show this group in chat##cl_cg' .. gi)) then cl.show_colours(co, { g }); end
            imgui.TreePop();
        end
    end
    -- (opened here, outside the tree nodes: a popup's id includes the id stack it is opened from)
    if (pick.open) then imgui.OpenPopup('##cl_pick'); pick.open = false; end
    picker(co);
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
