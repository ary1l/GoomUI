--[[
* goomui Settings > Chat log: the chat log's (SimpleLog's) options, filters and colours as goomui pages, in place of
* SimpleLog's own window. Each change is saved at once (modules/chatlog.lua M.save) for this character.
* Tabs (nav, under Chat log): 1 Messages, 2 Filters, 3 Colours.
]]--

require('common');
local imgui = require('imgui');
local W     = require('modules/widgets');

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
    cfg_check('Repeated messages once##cl_multi', m, 'cancelmultimsg', 'settings', 'Blocks the same message repeated.');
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
    imgui.TextDisabled(pick.label .. ': pick a number, a sample shows in your chat log.');
    if (W.choice('Game\'s own', cur == 0, 'cl_pk0')) then
        set_colour(co, pick.key, 0, pick.label);
        imgui.CloseCurrentPopup();
    end
    W.tip('0: the colour the game gives the line.');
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

local function tab_colours(co)
    local fs = imgui.GetFontSize();
    imgui.PushTextWrapPos(0);
    imgui.TextDisabled('The game draws chat colours by number, so they only show in the chat log. Pick a number: '
        .. 'a sample line shows there.');
    imgui.PopTextWrapPos();
    if (imgui.Button('Show every colour in chat##cl_ctest')) then cl.colour_test(); end
    W.tip('Every number you can pick, each in its colour, in your chat log.');

    local x, bw = fs * 9, { fs * 4, 0 };
    for _, g in ipairs(GROUPS) do
        W.section(g[1]);
        for _, r in ipairs(g[2]) do
            local n = tonumber(co[r[1]]) or 0;
            W.row_label(r[2], x);
            if (imgui.Button(((n == 0) and 'Game\'s' or tostring(n)) .. '##cl_c_' .. r[1], bw)) then
                pick.key, pick.label = r[1], g[1] .. ': ' .. r[2];
                imgui.OpenPopup('##cl_pick');
            end
            imgui.SameLine();
            if (imgui.SmallButton('Sample##cl_cs_' .. r[1])) then cl.sample(n, g[1] .. ': ' .. r[2]); end
        end
    end
    picker(co);
end

----------------------------------------------------------------------------------------------------
-- tab: 1-3 (P.TABS); chatlog: modules/chatlog (running)
function P.draw(tab, chatlog)
    cl = chatlog;
    local s, fl, co, st = cl.data();
    if (s == nil) then imgui.TextDisabled('The chat log is still loading.'); return; end
    if (cl.saving_off()) then
        imgui.TextColored({ 1.0, 0.45, 0.40, 1.0 }, 'A chat log file did not load (see chat): changes are not saved.');
    end
    if (tab == 2) then tab_filters(fl, st);
    elseif (tab == 3) then tab_colours(co);
    else tab_messages(s); end
end

return P;
