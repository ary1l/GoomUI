--[[
* MeebUI hotbars: share a layout with a friend as a text to paste (or a .txt file). One main job's whole layout
* (every bar: main job layer, palettes, pet and sub job layers), or one bar's palette or layer.
* The same file is MeebSwap's app companion/src/hbshare.lua: keep the two the same.
*
* Text: 'MEEBHB1:' .. base64 of a plain table literal. It is read by the small reader below, never run as Lua, so a
* pasted text cannot run code. An action goes as its kind, id (spells: the spell's Index, as MeebUI's slots keep it;
* abilities and weapon skills: Id; items: Id) and target; the importer's own game data names it again. A slot whose
* lines were edited keeps its lines. Commands and shared macros go as their lines.
* Import: into the share's main job (sub job layers: JOB/SUB), on bars of the same kind (crossbar / keyboard), by
* name, else in order. Spells: flagged when not learned, or not castable by that job at any level (LevelRequired < 0,
* as MeebUI's spell_jobs). Job abilities: flagged when not known, only while the importer is on that job (HasAbility
* is the current job's). Weapon skills and items: not checked (weapon / bags change). Flagged ones go in greyed, or
* are left out.
--]]

local Z = {}
local TAG = 'MEEBHB1:'
local OLD_TAG = 'GOOMHB1:' -- goomui's shares (before MeebUI) read too
local CMD = { ma = '/ma', ja = '/ja', ws = '/ws', item = '/item' }
local WORD = { ma = 'spell', ja = 'ability', ws = 'weapon skill', item = 'item' }
local MAX = 262144   -- longest text read

------------------------------------------------------------
-- text: a plain table literal (sorted keys: the same text for the same table)
------------------------------------------------------------
local function ser(v, out)
    local t = type(v)
    if t == 'table' then
        out[#out + 1] = '{'
        local keys = {}
        for k in pairs(v) do if type(k) == 'string' or type(k) == 'number' then keys[#keys + 1] = k end end
        table.sort(keys, function(a, b)
            local ta, tb = type(a), type(b)
            if ta ~= tb then return ta < tb end
            return a < b
        end)
        for _, k in ipairs(keys) do
            if type(k) == 'number' then out[#out + 1] = '[' .. string.format('%d', k) .. ']='
            elseif k:match('^[%a_][%w_]*$') then out[#out + 1] = k .. '='
            else out[#out + 1] = '[' .. string.format('%q', k) .. ']=' end
            ser(v[k], out)
            out[#out + 1] = ','
        end
        out[#out + 1] = '}'
    elseif t == 'string' then out[#out + 1] = string.format('%q', v)
    elseif t == 'number' then out[#out + 1] = (v == math.floor(v)) and string.format('%d', v) or tostring(v)
    elseif t == 'boolean' then out[#out + 1] = tostring(v)
    else out[#out + 1] = 'nil' end
end

local ESC = { n = '\n', t = '\t', r = '\r', a = '\a', b = '\b', f = '\f', v = '\v', ['\\'] = '\\', ['"'] = '"',
    ["'"] = "'", ['\n'] = '\n' }
-- the reader: tables, strings, numbers, true / false / nil; nothing else (error on anything else)
local function read(s)
    local pos = 1
    local function ws() pos = s:find('[^%s]', pos) or (#s + 1) end
    local function str()
        local q = s:sub(pos, pos)
        pos = pos + 1
        local buf = {}
        while true do
            local c = s:sub(pos, pos)
            if c == '' then error('bad text') end
            if c == q then pos = pos + 1; break end
            if c == '\\' then
                local d = s:match('^%d%d?%d?', pos + 1)
                if d ~= nil then
                    if tonumber(d) > 255 then error('bad text') end
                    buf[#buf + 1] = string.char(tonumber(d))
                    pos = pos + 1 + #d
                else
                    local m = ESC[s:sub(pos + 1, pos + 1)]
                    if m == nil then error('bad text') end
                    buf[#buf + 1] = m
                    pos = pos + 2
                end
            else
                buf[#buf + 1] = c
                pos = pos + 1
            end
        end
        return table.concat(buf)
    end
    local val
    local function tbl(depth)
        if depth > 12 then error('bad text') end
        pos = pos + 1
        local t, n = {}, 0
        while true do
            ws()
            local c = s:sub(pos, pos)
            if c == '}' then pos = pos + 1; return t end
            local k, v
            if c == '[' then
                pos = pos + 1
                k = val(depth)
                ws()
                if s:sub(pos, pos) ~= ']' then error('bad text') end
                pos = pos + 1
                ws()
                if s:sub(pos, pos) ~= '=' then error('bad text') end
                pos = pos + 1
                v = val(depth)
            else
                local id = s:match('^[%a_][%w_]*', pos)
                local after = id and s:match('^%s*=', pos + #id)
                if id ~= nil and after ~= nil and id ~= 'true' and id ~= 'false' and id ~= 'nil' then
                    k = id
                    pos = pos + #id + #after
                    v = val(depth)
                else
                    n = n + 1
                    k, v = n, val(depth)
                end
            end
            if type(k) ~= 'string' and (type(k) ~= 'number' or k ~= k) then error('bad text') end
            t[k] = v
            ws()
            c = s:sub(pos, pos)
            if c == ',' or c == ';' then pos = pos + 1
            elseif c ~= '}' then error('bad text') end
        end
    end
    val = function(depth)
        ws()
        local c = s:sub(pos, pos)
        if c == '{' then return tbl(depth + 1) end
        if c == '"' or c == "'" then return str() end
        local num = s:match('^-?%d[%w%.%+%-]*', pos)
        if num ~= nil then
            local v = tonumber(num)
            if v == nil then error('bad text') end
            pos = pos + #num
            return v
        end
        for w, v in pairs({ ['true'] = true, ['false'] = false }) do
            if s:sub(pos, pos + #w - 1) == w then pos = pos + #w; return v end
        end
        if s:sub(pos, pos + 2) == 'nil' then pos = pos + 3; return nil end
        error('bad text')
    end
    local v = val(0)
    ws()
    if pos <= #s then error('bad text') end
    return v
end

local B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local D64 = {}
for i = 1, 64 do D64[B64:byte(i)] = i - 1 end
local function b64e(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1, c2, c3, c4 = math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64
        out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1) .. (b and B64:sub(c3 + 1, c3 + 1) or '=')
            .. (c and B64:sub(c4 + 1, c4 + 1) or '=')
    end
    return table.concat(out)
end
local function b64d(s)
    if #s % 4 ~= 0 then return nil end
    local out = {}
    for i = 1, #s, 4 do
        local a, b, c, d = s:byte(i, i + 3)
        local x, y, z, w = D64[a], D64[b], D64[c], D64[d]
        if x == nil or y == nil then return nil end
        local n = x * 262144 + y * 4096 + (z or 0) * 64 + (w or 0)
        out[#out + 1] = string.char(math.floor(n / 65536) % 256)
        if c ~= 61 then
            if z == nil then return nil end
            out[#out + 1] = string.char(math.floor(n / 256) % 256)
        end
        if d ~= 61 then
            if w == nil or c == 61 then return nil end
            out[#out + 1] = string.char(n % 256)
        end
    end
    return table.concat(out)
end

------------------------------------------------------------
-- export
------------------------------------------------------------
local function strs(l)
    local o = {}
    for _, x in ipairs(type(l) == 'table' and l or {}) do if type(x) == 'string' then o[#o + 1] = x end end
    return o
end
local function str(v) return (type(v) == 'string' and v ~= '') and v or nil end
local function pat(s) return (s:gsub('[%^%$%(%)%%%.%[%]%*%+%-%?]', '%%%0')) end

local function pack_entry(v)
    if type(v) ~= 'table' then return nil end
    if v.macro ~= nil then return { m = tonumber(v.macro) or tostring(v.macro) } end
    local o = { b = str(v.label), c = str(v.icon) }
    local lines = strs(v.lines)
    local id = tonumber(v.id)
    if CMD[v.kind] ~= nil and id ~= nil then
        o.k, o.i = v.kind, id
        local tgt = (#lines == 1 and type(v.name) == 'string')
            and lines[1]:match('^' .. CMD[v.kind] .. ' "' .. pat(v.name) .. '" (<%a+>)$') or nil
        if tgt ~= nil then o.t = tgt else o.l = lines end
    else
        if #lines == 0 then return nil end
        o.k, o.n, o.l = 'cmd', str(v.name), lines
    end
    return o
end
local function pack_slots(slots, used)
    if type(slots) ~= 'table' then return nil end
    local o, any = {}, false
    for key, v in pairs(slots) do
        local n = tonumber(key)
        local e = n and pack_entry(v)
        if e ~= nil then
            o[tostring(n)] = e
            any = true
            if e.m ~= nil then used[tostring(e.m)] = true end
        end
    end
    return any and o or nil
end
local function bar_of(S, id) for _, b in ipairs(S.bars or {}) do if tostring(b.id) == tostring(id) then return b end end end

-- What can be shared for main job `job` ('WAR'): { { label, opts } }, opts for Z.pack.
function Z.choices(S, job)
    local binds = S.binds or {}
    local out = { { job .. ': every bar (main job, palettes, pet and sub job layers)', { what = 'job', job = job } } }
    local function has(t) return type(t) == 'table' and next(t) ~= nil end
    for _, b in ipairs(S.bars or {}) do
        local id, nm = tostring(b.id), tostring(b.name or ('Bar ' .. tostring(b.id)))
        local js = binds[job] and binds[job][id]
        if type(js) == 'table' then
            for i, p in ipairs(type(js.pals) == 'table' and js.pals or {}) do
                if type(p) == 'table' and has(p.slots) then
                    out[#out + 1] = { nm .. ': palette ' .. tostring(p.name), { what = 'pal', job = job, bar = b.id, pal = i } }
                end
            end
            if has(js.slots) then
                out[#out + 1] = { nm .. ': main job (' .. job .. ')', { what = 'layer', layer = 'job', job = job, bar = b.id } }
            end
            local pets = {}
            for pet, pv in pairs(type(js.pets) == 'table' and js.pets or {}) do
                if type(pv) == 'table' and has(pv.slots) then pets[#pets + 1] = tostring(pet) end
            end
            table.sort(pets)
            for _, pet in ipairs(pets) do
                out[#out + 1] = { nm .. ': pet ' .. pet, { what = 'layer', layer = 'pet', job = job, pet = pet, bar = b.id } }
            end
        end
        local subs = {}
        for key, bs in pairs(binds) do
            local sub = type(key) == 'string' and key:match('^' .. pat(job) .. '/(.+)$')
            local ss = sub and type(bs) == 'table' and bs[id]
            if type(ss) == 'table' and has(ss.slots) then subs[#subs + 1] = sub end
        end
        table.sort(subs)
        for _, sub in ipairs(subs) do
            out[#out + 1] = { nm .. ': sub job (' .. job .. '/' .. sub .. ')',
                { what = 'layer', layer = 'sub', job = job, sub = sub, bar = b.id } }
        end
        local a = binds.ALL and binds.ALL[id]
        if type(a) == 'table' and has(a.slots) then
            out[#out + 1] = { nm .. ': all jobs', { what = 'layer', layer = 'all', job = job, bar = b.id } }
        end
    end
    return out
end

-- The share (a table) for opts from Z.choices; nil, why when there is nothing.
function Z.pack(S, o, by)
    local binds, used = S.binds or {}, {}
    local P = { v = 1, what = o.what, job = o.job, by = by, bars = {}, macros = {} }
    local function head(b)
        return { name = tostring(b.name or ''), cross = (b.cross == true) or nil, n = (tonumber(b.rows) or 1) * (tonumber(b.cols) or 1) }
    end
    local function subs_of(pb, id, only)
        for key, bs in pairs(binds) do
            local sub = type(key) == 'string' and key:match('^' .. pat(o.job) .. '/(.+)$')
            local ss = sub and (only == nil or sub == only) and type(bs) == 'table' and bs[id]
            local ps = type(ss) == 'table' and pack_slots(ss.slots, used)
            if ps then pb.subs = pb.subs or {}; pb.subs[sub] = ps end
        end
    end
    if o.what == 'job' then
        for _, b in ipairs(S.bars or {}) do
            local id, pb = tostring(b.id), head(b)
            local js = binds[o.job] and binds[o.job][id]
            if type(js) == 'table' then
                pb.job = pack_slots(js.slots, used)
                for _, p in ipairs(type(js.pals) == 'table' and js.pals or {}) do
                    local ps = type(p) == 'table' and pack_slots(p.slots, used)
                    if ps then pb.pals = pb.pals or {}; pb.pals[#pb.pals + 1] = { name = tostring(p.name or ''), slots = ps } end
                end
                for pet, pv in pairs(type(js.pets) == 'table' and js.pets or {}) do
                    local ps = type(pv) == 'table' and pack_slots(pv.slots, used)
                    if ps then pb.pets = pb.pets or {}; pb.pets[tostring(pet)] = ps end
                end
            end
            subs_of(pb, id, nil)
            if pb.job or pb.pals or pb.pets or pb.subs then P.bars[#P.bars + 1] = pb end
        end
    else
        local b = bar_of(S, o.bar)
        if b == nil then return nil, 'That bar is gone.' end
        local id, pb = tostring(b.id), head(b)
        local js = binds[o.job] and binds[o.job][id]
        js = (type(js) == 'table') and js or {}
        if o.what == 'pal' then
            local p = type(js.pals) == 'table' and js.pals[o.pal]
            local ps = type(p) == 'table' and pack_slots(p.slots, used)
            if ps then pb.pals = { { name = tostring(p.name or ''), slots = ps } } end
        elseif o.layer == 'job' then pb.job = pack_slots(js.slots, used) or nil
        elseif o.layer == 'pet' then
            local pv = type(js.pets) == 'table' and js.pets[o.pet]
            local ps = type(pv) == 'table' and pack_slots(pv.slots, used)
            if ps then pb.pets = { [tostring(o.pet)] = ps } end
        elseif o.layer == 'sub' then subs_of(pb, id, o.sub)
        elseif o.layer == 'all' then
            local a = binds.ALL and binds.ALL[id]
            pb.all = type(a) == 'table' and pack_slots(a.slots, used) or nil
            P.job = nil
        end
        if pb.job or pb.pals or pb.pets or pb.subs or pb.all then P.bars[1] = pb end
    end
    if #P.bars == 0 then return nil, 'Nothing there to share yet.' end
    for id in pairs(used) do
        local m = (S.macros or {})[id]
        if type(m) == 'table' then
            P.macros[id] = { name = str(m.name), lines = strs(m.lines), label = str(m.label), icon = str(m.icon) }
        end
    end
    return P
end

function Z.encode(P)
    local out = {}
    ser(P, out)
    return TAG .. b64e(table.concat(out))
end

-- A share from any text holding one (a chat line, a file); nil, why.
function Z.decode(text)
    if type(text) ~= 'string' then return nil, 'Nothing to read.' end
    if #text > MAX then return nil, 'Too long to be a MeebUI hotbar share.' end
    local at, tag = text:find(TAG, 1, true), TAG
    if at == nil then at, tag = text:find(OLD_TAG, 1, true), OLD_TAG end -- (made before MeebUI was goomui)
    if at == nil then return nil, 'No MeebUI hotbar share in it (it starts ' .. TAG .. ').' end
    local body = (text:sub(at + #tag):match('^[%w%+/=%s]*') or ''):gsub('%s', '')
    local raw = b64d(body)
    if raw == nil then return nil, 'The share text is cut or changed: copy it again.' end
    local ok, P = pcall(read, raw)
    if not ok or type(P) ~= 'table' or type(P.bars) ~= 'table' then return nil, 'The share text does not read: copy it again.' end
    if P.v ~= 1 then return nil, 'Made by a newer MeebUI: update first.' end
    if P.job ~= nil and (type(P.job) ~= 'string' or not P.job:match('^%u%u%u$')) then return nil, 'The share names no job.' end
    for _, pb in ipairs(P.bars) do
        if type(pb) ~= 'table' then return nil, 'The share text does not read.' end
        if P.job == nil and (pb.job or pb.pals or pb.pets or pb.subs) then return nil, 'The share names no job.' end
    end
    if type(P.macros) ~= 'table' then P.macros = {} end
    return P
end

-- 'WAR from Name: Main (main job, palettes Base, Nuke; sub job SAM), Crossbar (pet Carbuncle)'
function Z.describe(P)
    local parts = {}
    for _, pb in ipairs(P.bars) do
        local w = {}
        if type(pb.all) == 'table' then w[#w + 1] = 'all jobs' end
        if type(pb.job) == 'table' then w[#w + 1] = 'main job' end
        local pn = {}
        for _, p in ipairs(type(pb.pals) == 'table' and pb.pals or {}) do if type(p) == 'table' then pn[#pn + 1] = tostring(p.name) end end
        if #pn > 0 then w[#w + 1] = ((#pn > 1) and 'palettes ' or 'palette ') .. table.concat(pn, ', ') end
        local sn = {}
        for s in pairs(type(pb.subs) == 'table' and pb.subs or {}) do sn[#sn + 1] = tostring(s) end
        table.sort(sn)
        if #sn > 0 then w[#w + 1] = 'sub job ' .. table.concat(sn, ', ') end
        local tn = {}
        for s in pairs(type(pb.pets) == 'table' and pb.pets or {}) do tn[#tn + 1] = tostring(s) end
        table.sort(tn)
        if #tn > 0 then w[#w + 1] = 'pet ' .. table.concat(tn, ', ') end
        parts[#parts + 1] = tostring(pb.name) .. ((pb.cross and not tostring(pb.name):lower():find('cross', 1, true)) and ' crossbar' or '') .. ' (' .. table.concat(w, '; ') .. ')'
    end
    return (P.job or 'All jobs') .. ((type(P.by) == 'string') and (' from ' .. P.by) or '') .. ': ' .. table.concat(parts, ', ')
end

-- A file name for it (no folder): 'WAR Main palette Nuke.txt'
function Z.file_name(P, label)
    local s = tostring(label or Z.describe(P)):gsub('[^%w%s%-]', ' '):gsub('%s+', ' '):sub(1, 60)
    return (s:gsub('^%s+', ''):gsub('%s+$', '')) .. '.txt'
end

------------------------------------------------------------
-- import
------------------------------------------------------------
local function name_of(r)
    local n = r and r.Name and r.Name[1]
    return (type(n) == 'string' and n ~= '' and n ~= '.') and n or nil
end
local function icon_ok(c)
    if type(c) ~= 'string' then return nil end
    if c:match('^item:%d+$') then return c end
    if c:find('..', 1, true) or not c:match('^[%w_%-/\\ ]+%.png$') then return nil end
    return c
end

-- env: spell(index) / ability(id) / item(id) -> resource; learned(index), has_ability(id) -> bool (nil: unknown);
-- job_id(abbr) -> job number; main, sub: the importer's jobs now ('WAR', 'SAM').
local function problem(k, res, id, env, job, spot)
    if k == 'ma' then
        if env.learned ~= nil and env.learned(res.Index or id) == false then return 'not learned' end
        if spot.layer ~= 'all' and job ~= nil and env.job_id ~= nil and res.LevelRequired ~= nil then
            local lr = res.LevelRequired
            local function can(ab)
                local j = ab and env.job_id(ab)
                local v = j and lr[j + 1]
                return v == nil or v >= 0
            end
            if not (can(job) or (spot.layer == 'sub' and can(spot.sub))) then
                return 'not a ' .. job .. ((spot.layer == 'sub') and ('/' .. spot.sub) or '') .. ' spell'
            end
        end
    elseif k == 'ja' then
        if env.has_ability ~= nil and env.main == job and spot.layer ~= 'all'
            and (spot.layer ~= 'sub' or env.sub == spot.sub) and env.has_ability(id) == false then
            return 'not on your ' .. job .. ((spot.layer == 'sub') and ('/' .. spot.sub) or '') .. ' now'
        end
    end
    return nil
end

local function unpack_entry(e, env, job, spot)
    if type(e) ~= 'table' then return nil, 'unreadable slot' end
    if e.m ~= nil then return { macro = tostring(e.m) }, nil end
    local label, icon = str(e.b), icon_ok(e.c)
    if CMD[e.k] ~= nil then
        local id = tonumber(e.i)
        local res = nil
        if id ~= nil then
            if e.k == 'ma' then res = env.spell(id) elseif e.k == 'item' then res = env.item(id) else res = env.ability(id) end
        end
        local nm = name_of(res)
        if nm == nil then return nil, 'unknown ' .. WORD[e.k] .. ' id ' .. tostring(e.i) end
        local plain = ('%s "%s" %s'):format(CMD[e.k], nm, (type(e.t) == 'string' and e.t:match('^<%a+>$')) and e.t or '<t>')
        local lines = (e.l ~= nil) and strs(e.l) or { plain }
        if #lines == 0 then return nil, nm .. ': no lines' end
        -- own lines (not just the action itself): counted with the commands, to be read before use
        local own = not ((#lines == 1) and (lines[1]:match('^' .. CMD[e.k] .. ' "' .. pat(nm) .. '" <%a+>$') ~= nil))
        return { kind = e.k, id = id, name = nm, lines = lines, label = label, icon = icon }, problem(e.k, res, id, env, job, spot), own
    end
    local lines = strs(e.l)
    if #lines == 0 then return nil, 'a command with no lines' end
    return { kind = 'cmd', name = str(e.n) or lines[1], lines = lines, label = label, icon = icon }, nil
end

-- What an import would do on S (nothing changed): R for Z.apply and Z.report.
function Z.plan(S, P, env)
    -- (groups: the flagged by reason, { why, names } in the order met; cmdList: the slots with their own lines, 'name (bar n)')
    local R = { P = P, items = {}, flagged = {}, gone = {}, nobar = {}, outside = 0, cmds = 0, n = 0, groups = {}, cmdList = {} }
    local byWhy = {}
    local taken = {}
    local function target(pb)
        local cross = pb.cross == true
        local nm = tostring(pb.name or ''):lower()
        for _, b in ipairs(S.bars or {}) do
            if not taken[b] and (b.cross == true) == cross and tostring(b.name or ''):lower() == nm then return b end
        end
        for _, b in ipairs(S.bars or {}) do if not taken[b] and (b.cross == true) == cross then return b end end
        return nil
    end
    for _, pb in ipairs(P.bars) do
        local b = target(pb)
        if b == nil then
            R.nobar[#R.nobar + 1] = tostring(pb.name) .. (pb.cross and ' (a crossbar)' or '')
        else
            taken[b] = true
            local size = (tonumber(b.rows) or 1) * (tonumber(b.cols) or 1)
            local it = { id = tostring(b.id), bar = tostring(b.name), pals = {}, pets = {}, subs = {} }
            local function conv(slots, spot)
                if type(slots) ~= 'table' then return nil end
                local o = {}
                for key, e in pairs(slots) do
                    local n = tonumber(key)
                    if n == nil or n < 1 or n > size or n % 1 ~= 0 then
                        R.outside = R.outside + 1
                    else
                        local v, why, own = unpack_entry(e, env, P.job, spot)
                        if v == nil then
                            R.gone[#R.gone + 1] = why
                        else
                            o[tostring(n)] = { v = v, why = why }
                            R.n = R.n + 1
                            if v.kind == 'cmd' or v.macro ~= nil or own then
                                R.cmds = R.cmds + 1
                                R.cmdList[#R.cmdList + 1] = tostring(v.name or v.label or ((v.macro ~= nil) and 'a macro') or '?') .. ' (' .. it.bar .. ' ' .. n .. ')'
                            end
                            if why ~= nil then
                                R.flagged[#R.flagged + 1] = v.name .. ' (' .. why .. ')'
                                local g = byWhy[why]
                                if g == nil then g = { why = why, names = {} }; byWhy[why] = g; R.groups[#R.groups + 1] = g end
                                g.names[#g.names + 1] = tostring(v.name)
                            end
                        end
                    end
                end
                return o
            end
            it.job = conv(pb.job, { layer = 'job' })
            it.all = conv(pb.all, { layer = 'all' })
            for _, p in ipairs(type(pb.pals) == 'table' and pb.pals or {}) do
                if type(p) == 'table' and str(p.name) then it.pals[#it.pals + 1] = { name = p.name, slots = conv(p.slots, { layer = 'pal' }) } end
            end
            for pet, ps in pairs(type(pb.pets) == 'table' and pb.pets or {}) do
                if str(pet) then it.pets[pet] = conv(ps, { layer = 'pet' }) end
            end
            for sub, ps in pairs(type(pb.subs) == 'table' and pb.subs or {}) do
                if type(sub) == 'string' and sub:match('^%u%u%u$') then it.subs[sub] = conv(ps, { layer = 'sub', sub = sub }) end
            end
            R.items[#R.items + 1] = it
        end
    end
    table.sort(R.flagged)
    return R
end

-- Puts R's slots in S (drop: the flagged ones left out). Each layer the share has is replaced on its bar; a palette
-- of the same name is replaced, else added; the share's macros become new ones here. Returns the slots put in.
function Z.apply(S, R, drop)
    local P, job = R.P, R.P.job
    S.binds = (type(S.binds) == 'table') and S.binds or {}
    S.macros = (type(S.macros) == 'table') and S.macros or {}
    local remap, n = {}, 0
    local function macro(old)
        if remap[old] ~= nil then return remap[old] end
        local m = P.macros[old] or P.macros[tonumber(old) or old]
        if type(m) ~= 'table' then return nil end
        local id = tonumber(S.next_macro) or 1
        while S.macros[tostring(id)] ~= nil do id = id + 1 end
        S.next_macro = id + 1
        local lines = strs(m.lines)
        S.macros[tostring(id)] = { id = id, name = str(m.name) or ('Macro ' .. id), lines = lines, label = str(m.label),
            icon = icon_ok(m.icon) }
        remap[old] = id
        return id
    end
    local function take(slots)
        local o = {}
        for key, x in pairs(slots or {}) do
            if not (drop and x.why) then
                if x.v.macro ~= nil then
                    local id = macro(x.v.macro)
                    if id ~= nil then o[key] = { macro = id }; n = n + 1 end
                else
                    local c = {}
                    for k, v in pairs(x.v) do c[k] = v end
                    c.lines = strs(x.v.lines)
                    o[key] = c
                    n = n + 1
                end
            end
        end
        return o
    end
    local function js_of(id)
        S.binds[job] = (type(S.binds[job]) == 'table') and S.binds[job] or {}
        local js = S.binds[job][id]
        if type(js) ~= 'table' then js = { pal = 1, pals = { { name = 'Base', slots = {} } } }; S.binds[job][id] = js end
        if type(js.pals) ~= 'table' or #js.pals == 0 then js.pals = { { name = 'Base', slots = {} } } end
        if js.pal == nil or js.pals[js.pal] == nil then js.pal = 1 end
        if type(js.slots) ~= 'table' then js.slots = {} end
        if type(js.pets) ~= 'table' then js.pets = {} end
        return js
    end
    for _, it in ipairs(R.items) do
        if it.all ~= nil then
            S.binds.ALL = (type(S.binds.ALL) == 'table') and S.binds.ALL or {}
            S.binds.ALL[it.id] = { slots = take(it.all) }
        end
        if job ~= nil then
            if it.job ~= nil then js_of(it.id).slots = take(it.job) end
            for _, p in ipairs(it.pals) do
                local js, hit = js_of(it.id), nil
                for _, q in ipairs(js.pals) do if tostring(q.name):lower() == p.name:lower() then hit = q; break end end
                if hit ~= nil then hit.slots = take(p.slots) else js.pals[#js.pals + 1] = { name = p.name, slots = take(p.slots) } end
            end
            for pet, ps in pairs(it.pets) do js_of(it.id).pets[pet] = { slots = take(ps) } end
            for sub, ps in pairs(it.subs) do
                local key = job .. '/' .. sub
                S.binds[key] = (type(S.binds[key]) == 'table') and S.binds[key] or {}
                S.binds[key][it.id] = { slots = take(ps) }
            end
        end
    end
    return n
end

-- One line for the importer (before: what it would do; after: what it did).
function Z.report(R, drop, done)
    local w = {}
    local put = drop and (R.n - #R.flagged) or R.n
    w[#w + 1] = ('%d slot(s) %s'):format(put, done and 'put in' or 'to put in')
    if #R.flagged > 0 then
        w[#w + 1] = ('%d you can\'t use%s: %s'):format(#R.flagged, drop and ' left out' or ' (greyed)',
            table.concat(R.flagged, ', ', 1, math.min(#R.flagged, 12)) .. ((#R.flagged > 12) and ' ...' or ''))
    end
    if #R.gone > 0 then w[#w + 1] = ('%d left out: %s'):format(#R.gone, table.concat(R.gone, ', ', 1, math.min(#R.gone, 6))) end
    if #R.nobar > 0 then w[#w + 1] = 'no bar here for: ' .. table.concat(R.nobar, ', ') end
    if R.outside > 0 then w[#w + 1] = ('%d past the end of your bars'):format(R.outside) end
    if R.cmds > 0 then w[#w + 1] = ('%d slot(s) with their own command lines or macros: read them before you use them'):format(R.cmds) end
    return table.concat(w, '; ') .. '.'
end

Z.TAG = TAG
return Z
