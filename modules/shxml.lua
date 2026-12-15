--[[
* MeebUI Shorthand page, its file part: reads and edits Shorthand's settings XML (Thorny's Shorthand plugin) as text,
* so comments, spacing and tags Shorthand doesn't read stay as they are. No Ashita calls here (tested outside the game).
*
* What Shorthand reads (ThornyFFXI/shorthand fileio.cpp LoadSettingsXml, and its docs 'Xml Layout.htm'):
*   <shorthand> > <settings> > packetws, gearcheck, impact, honor, aria, dispelga, debug ('true' / 'false').
*   <shorthand> > <item|ability|spell|weaponskill id="N"> > <command> and <name> only; any other child is ignored.
*   rapidxml parse<0>: entities (&lt; &gt; &amp; &quot; &apos; &#N;) are decoded in values.
--]]

local X = {};

X.KINDS = { 'ability', 'spell', 'weaponskill', 'item' };
local IS_KIND = { ability = true, spell = true, weaponskill = true, item = true };

-- the settings Shorthand reads, in its own order, with its defaults (Structs.h settings_t) and how a value is read:
-- on_true: only 'true' turns it on; else only 'false' turns it off (gearcheck). fileio.cpp, case-insensitive.
X.SETTINGS = {
    { key = 'packetws', def = false, on_true = true },
    { key = 'gearcheck', def = true, on_true = false },
    { key = 'impact', def = false, on_true = true },
    { key = 'honor', def = false, on_true = true },
    { key = 'aria', def = false, on_true = true },
    { key = 'dispelga', def = false, on_true = true },
    { key = 'debug', def = false, on_true = true },
};

local ENT = { lt = '<', gt = '>', amp = '&', quot = '"', apos = "'" };
function X.unescape(s)
    return (s:gsub('&(#?x?)(%w+);', function (h, v)
        if (h == '') then return ENT[v]; end
        local n = (h == '#x') and tonumber(v, 16) or ((h == '#') and tonumber(v) or nil);
        if (n ~= nil and n < 128) then return string.char(n); end
        return nil;
    end));
end
function X.escape(s)
    return (s:gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;'));
end

-- line number of position i
local function line_of(text, i)
    local n = 1;
    for _ in text:sub(1, i):gmatch('\n') do n = n + 1; end
    return n;
end

-- Elements of text as a tree: { name, s (at '<'), oe (open tag's '>'), cs (at '</', or nil), e (last '>'), attrs,
-- kids, parent }. Comments, <? ?> and CDATA are skipped. nil and why when the tags don't match (as rapidxml would fail).
function X.parse(text)
    local root = { name = '', kids = {} };
    local cur = root;
    local i, n = 1, #text;
    while true do
        local lt = text:find('<', i, true);
        if (lt == nil) then break; end
        if (text:sub(lt, lt + 3) == '<!--') then
            local e = text:find('-->', lt + 4, true);
            if (e == nil) then return nil, 'a comment is not closed (line ' .. line_of(text, lt) .. ')'; end
            i = e + 3;
        elseif (text:sub(lt, lt + 8) == '<![CDATA[') then
            local e = text:find(']]>', lt + 9, true);
            if (e == nil) then return nil, 'CDATA is not closed (line ' .. line_of(text, lt) .. ')'; end
            i = e + 3;
        elseif (text:sub(lt, lt + 1) == '<?' or text:sub(lt, lt + 1) == '<!') then
            local e = text:find('>', lt + 2, true);
            if (e == nil) then return nil, 'a tag is not closed (line ' .. line_of(text, lt) .. ')'; end
            i = e + 1;
        elseif (text:sub(lt, lt + 1) == '</') then
            local nm, e = text:match('^</%s*([%w_:%.%-]+)%s*()>', lt);
            if (nm == nil) then return nil, 'bad closing tag (line ' .. line_of(text, lt) .. ')'; end
            if (cur == root or nm ~= cur.name) then
                return nil, ('</%s> does not match <%s> (line %d)'):format(nm, cur.name, line_of(text, lt));
            end
            cur.cs, cur.e = lt, e;
            cur = cur.parent;
            i = e + 1;
        else
            local nm = text:match('^<([%w_:%.%-]+)', lt);
            if (nm == nil) then return nil, 'bad tag (line ' .. line_of(text, lt) .. ')'; end
            -- the tag's end: the first '>' outside quotes
            local j, q = lt + 1 + #nm, nil;
            while (j <= n) do
                local c = text:sub(j, j);
                if (q ~= nil) then
                    if (c == q) then q = nil; end
                elseif (c == '"' or c == "'") then q = c;
                elseif (c == '>') then break; end
                j = j + 1;
            end
            if (j > n) then return nil, 'a tag is not closed (line ' .. line_of(text, lt) .. ')'; end
            local el = { name = nm, s = lt, oe = j, attrs = text:sub(lt + 1 + #nm, j - 1), kids = {}, parent = cur };
            cur.kids[#cur.kids + 1] = el;
            if (text:sub(j - 1, j - 1) == '/') then
                el.attrs = el.attrs:sub(1, -2);
                el.e = j;   -- self-closing: no value
            else
                cur = el;
            end
            i = j + 1;
        end
    end
    if (cur ~= root) then return nil, '<' .. cur.name .. '> is not closed'; end
    return root;
end

-- an element's text value, decoded (comments inside it left out)
function X.value(text, el)
    if (el.cs == nil) then return ''; end
    return X.unescape((text:sub(el.oe + 1, el.cs - 1):gsub('<!%-%-.-%-%->', '')));
end

local function kid(el, name)
    for _, k in ipairs(el.kids) do if (k.name:lower() == name) then return k; end end
    return nil;
end

-- The model: { root, settings (el or nil), set = { key -> el }, entries = { ... }, by = { 'kind:id' -> entry } }.
-- entry: { kind, id (number or nil), idstr, el, label (its <!--comment--> on the open tag's line), names, cmds }
-- names / cmds: { { el, v } } in file order. Tag names are matched without case, as _stricmp does.
function X.model(text)
    local doc, err = X.parse(text);
    if (doc == nil) then return nil, err; end
    local top = nil;
    for _, k in ipairs(doc.kids) do if (k.name == 'shorthand') then top = k; break; end end
    if (top == nil) then return nil, 'no <shorthand> tag'; end
    local m = { root = top, set = {}, entries = {}, by = {} };
    for _, el in ipairs(top.kids) do
        local nm = el.name:lower();
        if (nm == 'settings' and m.settings == nil) then
            m.settings = el;
            for _, s in ipairs(el.kids) do
                local k = s.name:lower();
                if (m.set[k] == nil) then m.set[k] = s; end
            end
        elseif (IS_KIND[nm]) then
            local idstr = el.attrs:match('id%s*=%s*"([^"]*)"') or el.attrs:match("id%s*=%s*'([^']*)'");
            local en = { kind = nm, idstr = idstr, el = el, names = {}, cmds = {} };
            if (idstr ~= nil and idstr:match('^%d+$')) then en.id = tonumber(idstr); end
            local line_end = text:find('\n', el.oe, true) or #text;
            local stop = math.min(line_end, el.cs or el.e);
            en.label = text:sub(el.oe + 1, stop):match('<!%-%-%s*(.-)%s*%-%->');
            for _, s in ipairs(el.kids) do
                local k = s.name:lower();
                if (k == 'name') then en.names[#en.names + 1] = { el = s, v = X.value(text, s) };
                elseif (k == 'command') then en.cmds[#en.cmds + 1] = { el = s, v = X.value(text, s) }; end
            end
            m.entries[#m.entries + 1] = en;
            if (en.id ~= nil and m.by[nm .. ':' .. en.id] == nil) then m.by[nm .. ':' .. en.id] = en; end
        end
    end
    return m;
end

-- a setting's state: on (bool), written (its tag is there)
function X.setting(text, m, def)
    local el = m.set[def.key];
    if (el == nil) then return def.def, false; end
    local v = X.value(text, el):lower();
    if (def.on_true) then return v == 'true', true; end
    return v ~= 'false', true;
end

-- Edits: each returns the new text. eol: '\r\n' when the file uses it.
function X.eol(text) return text:find('\r\n', 1, true) and '\r\n' or '\n'; end

local function line_start(text, i)
    local j = i;
    while (j > 1 and text:sub(j - 1, j - 1) ~= '\n') do j = j - 1; end
    return j;
end
local function indent_at(text, i)
    local ls = line_start(text, i);
    return text:sub(ls, i - 1):match('^[ \t]*') or '';
end

function X.set_value(text, el, v)
    if (el.cs == nil) then -- <tag/>: write it out
        return text:sub(1, el.s - 1) .. '<' .. el.name .. el.attrs .. '>' .. X.escape(v) .. '</' .. el.name .. '>'
            .. text:sub(el.e + 1);
    end
    return text:sub(1, el.oe) .. X.escape(v) .. text:sub(el.cs);
end

-- removes el; its whole line too when nothing else is on it
function X.remove(text, el)
    local a, b = el.s, el.e;
    local ls = line_start(text, a);
    local le = text:find('\n', b, true);
    local before = text:sub(ls, a - 1);
    local after = text:sub(b + 1, (le or #text + 1) - 1);
    if (before:match('^[ \t]*$') and after:match('^[ \t\r]*$')) then
        return text:sub(1, ls - 1) .. text:sub((le or #text) + 1);
    end
    return text:sub(1, a - 1) .. text:sub(b + 1);
end

-- adds <tag>v</tag> as parent's last child, on its own line, indented like a sibling (else the parent's + a tab)
function X.add_child(text, parent, tag, v)
    local eol = X.eol(text);
    local ind = nil;
    for _, k in ipairs(parent.kids) do ind = indent_at(text, k.s); end
    local pind = indent_at(text, parent.s);
    ind = ind or (pind .. '\t');
    local item = '<' .. tag .. '>' .. X.escape(v) .. '</' .. tag .. '>';
    if (parent.cs == nil) then -- <parent/>: open it up
        return text:sub(1, parent.s - 1) .. '<' .. parent.name .. parent.attrs .. '>' .. eol .. ind .. item .. eol
            .. pind .. '</' .. parent.name .. '>' .. text:sub(parent.e + 1);
    end
    local ls = line_start(text, parent.cs);
    if (text:sub(ls, parent.cs - 1):match('^[ \t]*$')) then -- the closing tag starts its line
        return text:sub(1, ls - 1) .. ind .. item .. eol .. text:sub(ls);
    end
    return text:sub(1, parent.cs - 1) .. eol .. ind .. item .. eol .. pind .. text:sub(parent.cs);
end

-- adds a new entry (kind, id, comment label) with one child; after the last entry of that kind, else before </shorthand>
function X.add_entry(text, m, kind, id, label, tag, v)
    local eol = X.eol(text);
    local last = nil;
    for _, en in ipairs(m.entries) do if (en.kind == kind) then last = en.el; end end
    local ind = last and indent_at(text, last.s) or (indent_at(text, m.root.s) .. '\t');
    local note = (label ~= nil and label ~= '') and (' <!--' .. label:gsub('%-%-+', '-'):gsub('%-$', '') .. '-->') or '';
    local block = ind .. '<' .. kind .. ' id="' .. id .. '">' .. note .. eol
        .. ind .. '<' .. tag .. '>' .. X.escape(v) .. '</' .. tag .. '>' .. eol
        .. ind .. '</' .. kind .. '>' .. eol;
    local at;
    if (last ~= nil) then
        local le = text:find('\n', last.e, true);
        at = le and (le + 1) or (#text + 1);
        if (le == nil) then block = eol .. block; end
    else
        at = line_start(text, m.root.cs);
        if (not text:sub(at, m.root.cs - 1):match('^[ \t]*$')) then at = m.root.cs; block = eol .. block; end
    end
    return text:sub(1, at - 1) .. block .. text:sub(at);
end

-- adds the <settings> block (when the file has none) with one setting
function X.add_setting(text, m, key, v)
    if (m.settings ~= nil) then return X.add_child(text, m.settings, key, v); end
    local eol = X.eol(text);
    local ind = indent_at(text, m.root.s) .. '\t';
    local block = eol .. ind .. '<settings>' .. eol .. ind .. '\t<' .. key .. '>' .. v .. '</' .. key .. '>' .. eol
        .. ind .. '</settings>' .. eol;
    return text:sub(1, m.root.oe) .. block .. text:sub(m.root.oe + 1);
end

-- How Shorthand compares a typed name with a <name> (helpers.cpp RelaxedMatch): letters and digits only, any case.
-- (It also takes roman numerals for digits and a trailing 1; those are not folded here.)
function X.fold(s) return (s:lower():gsub('[^%w]', '')); end

-- Problems, per entry: { [entry] = { 'text', ... } }, and the count. what(kind, id) -> a display name or nil.
-- check(entry) -> text or nil: the id is one Shorthand turns down (it says 'Invalid ... in settings file').
function X.problems(m, what, check)
    local out, count = {}, 0;
    local function add(en, t)
        out[en] = out[en] or {};
        local l = out[en];
        for _, x in ipairs(l) do if (x == t) then return; end end
        l[#l + 1] = t;
    end
    local names = {}; -- kind -> folded -> { { en, v } }
    local cmds = {};  -- lower -> { { en, v } }
    for _, en in ipairs(m.entries) do
        if (en.id == nil) then
            add(en, 'Its id is not a whole number, so Shorthand skips it.');
        elseif (check ~= nil) then
            local why = check(en);
            if (why ~= nil) then add(en, why); end
        end
        for _, n in ipairs(en.names) do
            local f = X.fold(n.v);
            if (f == '') then add(en, 'A name is empty.');
            else
                names[en.kind] = names[en.kind] or {};
                local l = names[en.kind][f] or {};
                l[#l + 1] = { en = en, v = n.v };
                names[en.kind][f] = l;
            end
        end
        for _, c in ipairs(en.cmds) do
            local k = c.v:lower():match('^%s*(.-)%s*$');
            if (k == '') then add(en, 'A command is empty.');
            else
                local l = cmds[k] or {};
                l[#l + 1] = { en = en, v = c.v };
                cmds[k] = l;
            end
        end
    end
    local function nm(en) return what(en.kind, en.id) or en.label or (en.kind .. ' ' .. (en.idstr or '?')); end
    for _, by in pairs(names) do
        for _, l in pairs(by) do
            if (#l > 1) then
                for _, a in ipairs(l) do
                    for _, b in ipairs(l) do
                        if (a ~= b) then
                            if (a.en == b.en) then
                                add(a.en, ('The name "%s" is listed twice.'):format(a.v));
                            else
                                add(a.en, ('The name "%s" is also a name for %s; Shorthand uses only one.'):format(a.v, nm(b.en)));
                            end
                        end
                    end
                end
            end
        end
    end
    for _, l in pairs(cmds) do
        if (#l > 1) then
            for _, a in ipairs(l) do
                for _, b in ipairs(l) do
                    if (a ~= b) then
                        if (a.en == b.en) then add(a.en, ('The command "%s" is listed twice.'):format(a.v));
                        else add(a.en, ('The command "%s" is also a command for %s; Shorthand uses only one.'):format(a.v, nm(b.en))); end
                    end
                end
            end
        end
    end
    for _ in pairs(out) do count = count + 1; end
    return out, count;
end

-- Find by name: list = { { id =, n = name }, ... } (the game's own names). Every word of q must be in the name, as typed
-- or folded (case, spaces, punctuation left out). Best first: the whole name, then names that start with q, then the
-- shortest. At most limit (default 12); the count of all matches second.
function X.search(list, q, limit)
    local words = { };
    for w in (q or ''):lower():gmatch('%S+') do words[#words + 1] = { w, X.fold(w) }; end
    if (#words == 0) then return { }, 0; end
    local qf = X.fold(q);
    local hits = { };
    for _, e in ipairs(list) do
        e.l = e.l or e.n:lower();
        e.f = e.f or X.fold(e.n);
        local ok = true;
        for _, w in ipairs(words) do
            if (e.l:find(w[1], 1, true) == nil and (w[2] == '' or e.f:find(w[2], 1, true) == nil)) then ok = false; break; end
        end
        if (ok) then hits[#hits + 1] = e; end
    end
    local function rank(e)
        if (e.f == qf) then return 0; end
        if (e.f:sub(1, #qf) == qf) then return 1; end
        return 2;
    end
    table.sort(hits, function(a, b)
        local x, y = rank(a), rank(b);
        if (x ~= y) then return x < y; end
        if (#a.n ~= #b.n) then return #a.n < #b.n; end
        if (a.n ~= b.n) then return a.n < b.n; end
        return a.id < b.id;
    end);
    local out = { };
    for i = 1, math.min(#hits, limit or 12) do out[i] = hits[i]; end
    return out, #hits;
end

return X;
