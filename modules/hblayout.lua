--[[
* goomui hotbars: copy the layout to every character, and saved job layouts (Hotbars page). Shares hotbar.lua's
* internals (H) as modules/hbui.lua does.
--]]

local chat     = require('chat');
local settings = require('settings');

local mm = AshitaCore:GetMemoryManager();
local H = nil;
local L = {};   -- put on hotbar's M by init

-- Copy hotbar layout to all characters: this file's bars and look over every other <Name>_<id> folder's hotbar.lua;
-- each keeps its own binds and macros. Logged-in boxes reload it on their 2 s disk check.
function L.layout_apply_all(targets)   -- targets: folder -> true (modules/boxpick.lua), nil = all
    H.save();
    local S = H.store();
    local path = settings.settings_path();
    local root, src = path:match('^(.*\\)([^\\]+)\\$');
    if (root == nil or not src:match('^%a+_%d+$')) then
        print(chat.header(addon.name):append(chat.error('Log in first: nothing to copy from.')));
        return;
    end
    local n = 0;
    for _, dir in ipairs(ashita.fs.get_directory(root) or { }) do
        if (dir ~= src and dir:match('^%a+_%d+$') and (targets == nil or targets[dir])) then
            local fp = ('%s%s\\hotbar.lua'):fmt(root, dir);
            local theirs = H.parse_text(H.read_text(fp)) or { };
            local t = H.deep_copy(S);   -- (was parse_text(ser_text(S)): no "return", so it read nil and the copy failed)
            t.binds, t.macros = theirs.binds or { }, theirs.macros or { };
            t.next_macro = theirs.next_macro or 1;
            t.next_id = math.max(S.next_id or 2, theirs.next_id or 2);
            local out = { '-- goomui hotbars (written by goomui; edit in game: /goomui > Hotbars)\nreturn ' };
            H.ser(t, '', out);
            out[#out + 1] = ';\n';
            local f = io.open(fp, 'w');
            if (f ~= nil) then f:write(table.concat(out)); f:close(); n = n + 1; end
        end
    end
    print(chat.header(addon.name):append(chat.message(('Hotbar layout copied from %s to %d character(s).'):fmt(src, n))));
end

-- Saved job layouts: one shared file per main job (config/addons/goomui/hotbar_jobs/<JOB>.lua) with that job's
-- actions on each bar (palettes, pet layers, its sub job layers in subs[SUB]) and the macros they use. Save writes this
-- character's; Load puts the file's in this character's bars of the same id (else the same name), macros as new ones.
local function jobs_dir()
    local root = settings.settings_path():match('^(.*\\)[^\\]+\\$') or settings.settings_path()
    return root .. 'hotbar_jobs\\'
end
local function job_file(ctx) return jobs_dir() .. ctx:gsub('[^%w]', '_') .. '.lua' end
local function walk_macros(t, fn) -- every macro reference in a job's slots
    if (type(t) ~= 'table') then return; end
    if (t.macro ~= nil) then fn(t); end
    for _, v in pairs(t) do if (type(v) == 'table') then walk_macros(v, fn); end end
end
local function say_hb(msg, bad)
    print(chat.header(addon.name):append(bad and chat.error(msg) or chat.message(msg)))
end
-- the page asks every frame: the file is read again after 2 s, a job change or a save
local saved = { ctx = nil, t = nil, at = 0 }
function L.job_saved(ctx)
    ctx = ctx or H.ctx_key()
    local now = os.clock()
    if (saved.ctx ~= ctx or now - saved.at > 2) then
        saved.ctx, saved.t, saved.at = ctx, H.parse_text(H.read_text(job_file(ctx))), now
    end
    return saved.t
end
function L.job_save()
    local S = H.store()
    local ctx = H.ctx_key()
    local out = { ctx = ctx, by = (mm:GetParty() and mm:GetParty():GetMemberName(0)) or '?', at = os.time(),
        bars = {}, names = {}, macros = {} }
    local function take(js) walk_macros(js, function (v)
        local m = S.macros[tostring(v.macro)]
        if (m ~= nil) then out.macros[tostring(v.macro)] = H.deep_copy(m) end
    end) end
    for _, b in ipairs(S.bars) do
        local id = tostring(b.id)
        local js = S.binds[ctx] and S.binds[ctx][id]
        if (js ~= nil) then
            out.bars[id] = H.deep_copy(js)
            out.names[id] = b.name
            take(js)
        end
        for k, bs in pairs(S.binds) do   -- its sub job layers
            local sub = type(k) == 'string' and k:match('^' .. ctx .. '/(.+)$')
            if (sub ~= nil and type(bs) == 'table' and bs[id] ~= nil) then
                out.subs = out.subs or {}
                out.subs[sub] = out.subs[sub] or {}
                out.subs[sub][id] = H.deep_copy(bs[id])
                out.names[id] = b.name
                take(bs[id])
            end
        end
    end
    if (next(out.bars) == nil) then say_hb('Nothing to save: no actions on ' .. ctx .. ' yet.', true); return end
    local mk = ashita.fs.create_dir or ashita.fs.create_directory
    if (mk ~= nil and not ashita.fs.exists(jobs_dir())) then pcall(mk, jobs_dir()) end
    local body = { '-- goomui saved job layout (written by goomui: /goomui > Hotbars > Job layouts)\nreturn ' }
    H.ser(out, '', body)
    body[#body + 1] = ';\n'
    local f = io.open(job_file(ctx), 'w')
    if (f == nil) then say_hb('Could not write ' .. job_file(ctx), true); return end
    f:write(table.concat(body)); f:close()
    saved.ctx = nil   -- read again
    say_hb(('Saved %s layout: any character loads it from Hotbars > Job layouts.'):fmt(ctx))
end
function L.job_load()
    local S = H.store()
    local ctx = H.ctx_key()
    local t = L.job_saved(ctx)
    if (t == nil or type(t.bars) ~= 'table') then say_hb('No saved ' .. ctx .. ' layout yet.', true); return end
    -- the file's macros as new ones here
    local remap = {}
    for old, m in pairs(t.macros or {}) do
        local id = S.next_macro or 1
        S.next_macro = id + 1
        local nm = H.deep_copy(m); nm.id = id
        S.macros[tostring(id)] = nm
        remap[tostring(old)] = id
    end
    local function bar_of(id)
        for _, b in ipairs(S.bars) do if (tostring(b.id) == id) then return b; end end
        for _, b in ipairs(S.bars) do if (b.name == (t.names or {})[id]) then return b; end end
        return nil
    end
    local function put(key, id, js)
        local bar = bar_of(id)
        if (bar == nil) then return false end
        local c = H.deep_copy(js)
        walk_macros(c, function (v) v.macro = remap[tostring(v.macro)] or v.macro end)
        S.binds[key] = S.binds[key] or {}
        S.binds[key][tostring(bar.id)] = c
        return true
    end
    local n, miss = 0, {}
    for id, js in pairs(t.bars) do
        if (put(ctx, id, js)) then n = n + 1; else miss[#miss + 1] = tostring((t.names or {})[id] or id) end
    end
    for sub, bs in pairs(type(t.subs) == 'table' and t.subs or {}) do
        for id, ss in pairs(bs) do put(ctx .. '/' .. sub, id, ss) end
    end
    H.save()
    pcall(H.rebind)
    say_hb(('Loaded %s layout onto %d bar(s)%s. Undo puts back what was here.'):fmt(ctx, n,
        (#miss > 0) and (' (no bar here for: ' .. table.concat(miss, ', ') .. ')') or ''))
end

return { init = function (h, m) H = h; for k, v in pairs(L) do m[k] = v; end end };
