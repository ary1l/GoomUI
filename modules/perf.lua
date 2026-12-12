--[[
    goomui: frame timing.

    M.now(): seconds from the Windows high resolution counter (QueryPerformanceCounter, kernel32, through LuaJIT's
    ffi.C as crumb.lua reaches VirtualAlloc); os.clock() where that is missing (tests). os.clock() in the game counts
    whole milliseconds, too coarse for pieces that take a fraction of one.

    /goomui perf [seconds]: every goomui draw callback and packet handler timed for that long (default 10, 2-60).
    The report: goomui's whole frame (its pieces in one frame added up), each piece's average and longest time and the
    Lua memory it allocates per second (the collector is stopped for the window, so the counts are exact), the
    packets handled; then Lua memory allocated per second in all, measured over 1 s.
--]]

local ffi = require('ffi');
local imgui = require('imgui');

local M = { on = false };

local cnt, inv = nil, nil;
local lohi = nil;   -- the counter read as two uint32 halves: numbers, where reading the int64 boxes one each call
pcall(ffi.cdef, 'int __stdcall QueryPerformanceCounter(int64_t* count);');
pcall(ffi.cdef, 'int __stdcall QueryPerformanceFrequency(int64_t* freq);');
pcall(function ()
    local f = ffi.new('int64_t[1]');
    if (ffi.C.QueryPerformanceFrequency(f) ~= 0 and f[0] > 0) then
        local c = ffi.new('int64_t[1]');
        ffi.C.QueryPerformanceCounter(c);
        inv, cnt = 1 / tonumber(f[0]), c;
        lohi = ffi.cast('uint32_t *', c);   -- (x86: little end first)
    end
end);
local C, clock = ffi.C, os.clock;

function M.now()
    if (cnt == nil) then return clock(); end
    C.QueryPerformanceCounter(cnt);
    return (lohi[1] * 4294967296 + lohi[0]) * inv;
end
M.precise = (cnt ~= nil);

local rec, order = {}, {};  -- label -> { sum, longest, calls }; labels in first-seen order
local pk = { 0, 0, 0 };     -- packets: sum, longest, calls
local fr = { sum = 0, longest = 0, n = 0, acc = 0, key = nil };
local t_start, t_stop = 0, 0;
local mem = nil;            -- the allocation second: { at, base }
local bench_wanted = false; -- /goomui perf bench asked (run in the next frame)
local say = print;

local function ms(s) return s * 1000; end

-- JIT trace events during the window (LuaJIT jit.attach, 'trace': start / stop / abort / flush). Compiling a trace
-- allocates Lua-counted memory that no line of goomui's Lua makes; a flush (machine code area full) throws every
-- trace away and hot code compiles again. Top places by trace starts, so a piece's KB that its own Lua can't make
-- (an offline LuaJIT run of the Rings target ring makes 0 B) can be laid at the compiler's door, or not.
local jt = nil;
local jit_ok, jutil = pcall(require, 'jit.util');
if (not jit_ok) then jutil = nil; end
local vmdef = nil;
do local ok, v = pcall(require, 'jit.vmdef'); if (ok) then vmdef = v; end end
local function on_trace(what, tr, func, pc, otr, oex)
    local c = jt;
    if (c == nil) then return; end
    c[what] = (c[what] or 0) + 1;
    -- What flushes (lj_trace.c / lj_mcode.c, LuaJIT 2.1 and moonjit 2.2.0): no free trace number (maxtrace), or
    -- machine code out (abort error 27 'failed to allocate mcode memory': maxmcode reached, flushall follows).
    -- Error 29 'hit mcode limit (retrying)' is a new mcode area taken, no flush.
    if (what == 'start' and type(tr) == 'number' and tr > c.maxno) then c.maxno = tr; end
    if (what == 'abort' and (otr == 27 or otr == 29)) then c['e' .. otr] = (c['e' .. otr] or 0) + 1; end
    if (what == 'abort') then   -- otr: the error number, oex: its argument (LuaJIT jit/dump.lua)
        local why = vmdef and vmdef.traceerr and vmdef.traceerr[otr];
        if (type(why) == 'string' and why:find('%%', 1, true)) then
            local ok, f = pcall(string.format, why, oex);
            if (ok) then why = f; end
        end
        why = why or ('error ' .. tostring(otr));
        if (jutil ~= nil and func ~= nil) then
            local ok, fi = pcall(jutil.funcinfo, func, pc);
            if (ok and fi ~= nil and fi.loc ~= nil) then why = why .. ' at ' .. fi.loc; end
        end
        c.why[why] = (c.why[why] or 0) + 1;
    end
    if (what == 'start' and jutil ~= nil and func ~= nil) then
        local ok, fi = pcall(jutil.funcinfo, func, pc);
        if (ok and fi ~= nil and fi.loc ~= nil) then
            local n = c.at[fi.loc];
            if (n == nil) then c.at_n = c.at_n + 1; end
            c.at[fi.loc] = (n or 0) + 1;
        end
    end
end
local function jit_begin()
    if (jit == nil or jit.attach == nil) then return; end
    jt = { at = { }, at_n = 0, why = { }, maxno = 0 };
    pcall(jit.attach, on_trace, 'trace');
end
local function jit_report()
    if (jt == nil) then
        say('  JIT: no jit.attach here');
        return;
    end
    pcall(jit.attach, on_trace);
    local c = jt;
    jt = nil;
    say(('  JIT %s (%s): traces started %d, compiled %d, aborted %d, flushes %d'):format(
        tostring(jit.version), (jit.status ~= nil and jit.status()) and 'on' or 'off', c.start or 0, c.stop or 0, c.abort or 0, c.flush or 0));
    say(('    flush causes: highest trace number %d (maxtrace 4000: goomui.lua), machine code out (error 27) %d, new mcode area (error 29) %d'):format(
        c.maxno, c.e27 or 0, c.e29 or 0));
    local list = { };
    for loc, n in pairs(c.at) do list[#list + 1] = { loc, n }; end
    table.sort(list, function (a, b) return a[2] > b[2]; end);
    for i = 1, math.min(8, #list) do
        say(('    %4d starts at %s'):format(list[i][2], list[i][1]));
    end
    list = { };
    for w, n in pairs(c.why) do list[#list + 1] = { w, n }; end
    table.sort(list, function (a, b) return a[2] > b[2]; end);
    for i = 1, math.min(8, #list) do
        say(('    %4d aborts: %s'):format(list[i][2], list[i][1]));
    end
end

-- Lua memory in use, KB (collectgarbage('count')): a piece's allocation is the count after it less the count before
function M.kb() return collectgarbage('count'); end

local function note(label, dt, kb)
    local r = rec[label];
    if (r == nil) then r = { 0, 0, 0, 0 }; rec[label] = r; order[#order + 1] = label; end
    r[1], r[3] = r[1] + dt, r[3] + 1;
    if (kb ~= nil and kb > 0) then r[4] = r[4] + kb; end
    if (dt > r[2]) then r[2] = dt; end
    return r;
end

-- A part of a callback (label 'Piece: part'): reported like a callback, not counted in the frame again.
function M.sub(label, dt, kb) note(label, dt, kb); end

-- Times one draw callback (label) of the frame: dt seconds.
function M.add(label, dt, kb)
    local r = note(label, dt, kb);
    -- a frame runs each callback once: the first label seen marks where one frame ends and the next begins
    if (fr.key == nil) then fr.key = label; end
    if (label == fr.key and r[3] > 1) then
        fr.sum, fr.n = fr.sum + fr.acc, fr.n + 1;
        if (fr.acc > fr.longest) then fr.longest = fr.acc; end
        fr.acc = 0;
    end
    fr.acc = fr.acc + dt;
end

function M.packet(dt)
    pk[1], pk[3] = pk[1] + dt, pk[3] + 1;
    if (dt > pk[2]) then pk[2] = dt; end
end

local function report()
    local span = M.now() - t_start;
    say(('goomui perf, %.1f s, %d frames (%.0f per second): whole goomui frame avg %.3f ms, longest %.3f ms'):format(
        span, fr.n, fr.n / math.max(span, 0.001), ms(fr.sum / math.max(fr.n, 1)), ms(fr.longest)));
    table.sort(order, function (a, b) return rec[a][1] > rec[b][1]; end);
    for _, l in ipairs(order) do
        local r = rec[l];
        say(('  %-24s avg %.3f ms, longest %.3f ms (%d calls), %.0f KB/s'):format(l, ms(r[1] / math.max(r[3], 1)),
            ms(r[2]), r[3], r[4] / math.max(span, 0.001)));
    end
    say(('  %-24s %d handled, %.3f ms per second in all, longest %.3f ms'):format('Packets', pk[3],
        ms(pk[1] / math.max(span, 0.001)), ms(pk[2])));
    jit_report();
    if (not M.precise) then say('  (timer: os.clock, whole milliseconds only)'); end
end

-- The allocation second is running.
function M.pending() return mem ~= nil or bench_wanted; end

-- /goomui perf bench: Lua memory per call of the calls goomui makes most (collector stopped), inside one frame
-- (draw lists need one). What a sol2 call hands back to Lua is measured here, not guessed.
function M.bench(out) say = out or print; bench_wanted = true; end
local V1, V2 = { 10, 10 }, { 12, 12 };
M.bench_extra = { };   -- { label, fn } rows a module adds to /goomui perf bench; fn errors when it can't run here
local function bench_run()
    bench_wanted = false;
    local N = 2000;
    local mm, en = AshitaCore:GetMemoryManager(), nil;
    local dl = imgui.GetForegroundDrawList();
    local pt, pl, tg = mm:GetParty(), mm:GetPlayer(), mm:GetTarget();
    -- a readable address: your own actor (never 0: no memory read test then)
    local actor = mm:GetEntity():GetActorPointer(pt:GetMemberTargetIndex(0));
    local tests = {
        { 'perf.now()', function () M.now(); end },
        { 'imgui.GetForegroundDrawList()', function () imgui.GetForegroundDrawList(); end },
        { 'dl.AddRectFilled (lookup only)', function () local _ = dl.AddRectFilled; end },
        { 'dl:AddRectFilled(t, t, col, r)', function () dl:AddRectFilled(V1, V2, 0, 4); end },
        { 'dl:AddRect(t, t, col, r, 0, w)', function () dl:AddRect(V1, V2, 0, 4, 0, 1); end },
        { 'dl:AddText(t, col, s)', function () dl:AddText(V1, 0, 'x'); end },
        { 'imgui.GetFontSize()', function () imgui.GetFontSize(); end },
        { 'imgui.CalcTextSize(s)', function () imgui.CalcTextSize('abc'); end },
        { 'imgui.GetCursorScreenPos()', function () imgui.GetCursorScreenPos(); end },
        { 'imgui.GetIO()', function () imgui.GetIO(); end },
        { 'imgui.GetStyle()', function () imgui.GetStyle(); end },
        { 'AshitaCore:GetMemoryManager()', function () AshitaCore:GetMemoryManager(); end },
        { 'mm:GetParty()', function () mm:GetParty(); end },
        { 'mm:GetEntity()', function () mm:GetEntity(); end },
        { 'mm:GetPlayer()', function () mm:GetPlayer(); end },
        { 'mm:GetTarget()', function () mm:GetTarget(); end },
        { 'entity:GetName(i)', function () en = en or mm:GetEntity(); en:GetName(0); end },
        { 'entity:GetHPPercent(i)', function () en = en or mm:GetEntity(); en:GetHPPercent(0); end },
        { 'GetEntity(i) (global)', function () GetEntity(0); end },
        { 'entity:GetActorPointer(i)', function () en = en or mm:GetEntity(); en:GetActorPointer(0); end },
        { 'entity:GetLocalPositionX(i)', function () en = en or mm:GetEntity(); en:GetLocalPositionX(0); end },
        { 'ashita.memory.read_uint32(a)', function () ashita.memory.read_uint32(actor); end },
        { 'ashita.memory.read_float(a)', function () ashita.memory.read_float(actor + 0x678); end },
        -- the target ring's per-draw getters (modules/ring.lua draw_ring)
        { 'entity:GetRenderFlags0(i)', function () en = en or mm:GetEntity(); en:GetRenderFlags0(0); end },
        { 'entity:GetSpawnFlags(i)', function () en = en or mm:GetEntity(); en:GetSpawnFlags(0); end },
        { 'entity:GetType(i)', function () en = en or mm:GetEntity(); en:GetType(0); end },
        { 'entity:GetModelSize(i)', function () en = en or mm:GetEntity(); en:GetModelSize(0); end },
        { 'entity:GetModelHitboxSize(i)', function () en = en or mm:GetEntity(); en:GetModelHitboxSize(0); end },
        { 'entity:GetDistance(i)', function () en = en or mm:GetEntity(); en:GetDistance(0); end },
        { 'entity:GetClaimStatus(i)', function () en = en or mm:GetEntity(); en:GetClaimStatus(0); end },
        { 'party:GetMemberName(0)', function () pt:GetMemberName(0); end },
        { 'party:GetMemberHPPercent(0)', function () pt:GetMemberHPPercent(0); end },
        { 'player:GetBuffs()', function () pl:GetBuffs(); end },
        { 'target:GetTargetIndex(0)', function () tg:GetTargetIndex(0); end },
        { 'entity:GetRawEntity(me)', function () en = en or mm:GetEntity(); en:GetRawEntity(pt:GetMemberTargetIndex(0)); end },
        { 'AshitaCore:GetFontManager()', function () AshitaCore:GetFontManager(); end },
        { 'ashita.time.get_tick64()', function () ashita.time.get_tick64(); end },
        { 'os.clock()', function () os.clock(); end },
    };
    for _, t in ipairs(M.bench_extra) do tests[#tests + 1] = t; end   -- rows other modules add (Rings)
    local AddRF = dl.AddRectFilled;   -- looked up once, called with the list as its first argument
    tests[#tests + 1] = { 'AddRectFilled(dl, t, t, col, r) (kept)', function () AddRF(dl, V1, V2, 0, 4); end };
    collectgarbage('stop');
    say(('goomui bench: Lua memory per call (%d calls each, collector stopped)'):format(N));
    -- Does a method looked up on one draw list act on the list it is given? (the background list's
    -- GetClipRectMin, called with the foreground list after a clip rect pushed on that one only)
    local ok, err = pcall(function ()
        local fg = imgui.GetForegroundDrawList();
        local bg = (imgui.GetBackgroundDrawList ~= nil) and imgui.GetBackgroundDrawList() or nil;
        say(('  lists: foreground %s, background %s'):format(tostring(fg), tostring(bg)));
        -- what a looked-up method carries (C closure upvalues): the list itself would make it one list's only
        local function ups(f)
            local o = {};
            for i = 1, 8 do
                local nm, v = debug.getupvalue(f, i);
                if (nm == nil) then break; end
                o[#o + 1] = ('%s=%s'):format(type(v), tostring(v));
            end
            return table.concat(o, ' '), #o;
        end
        local u1, n1 = ups(fg.AddRectFilled);
        say(('  fg.AddRectFilled carries %d: %s'):format(n1, u1));
        if (bg ~= nil) then
            local u2 = ups(bg.AddRectFilled);
            say(('  bg.AddRectFilled carries the same: %s'):format(tostring(u1 == u2)));
            fg:PushClipRect({ 3, 5 }, { 7, 9 }, false);
            local ok2, r = pcall(bg.GetClipRectMin, fg);
            fg:PopClipRect();
            local x = ok2 and (type(r) == 'table' or type(r) == 'userdata') and (r.x or r[1]) or nil;
            say(('  kept method on another list: %s (got %s; 3 = the list given)'):format(
                (x == 3) and 'WORKS' or 'NO', tostring(ok2 and x or r)));
        end
    end);
    if (not ok) then say('  list check failed: ' .. tostring(err)); end
    for _, t in ipairs(tests) do
        local runs = ((t[1] ~= 'ashita.memory.read_uint32(a)' and t[1] ~= 'ashita.memory.read_float(a)') or (actor ~= nil and actor ~= 0)) and pcall(t[2]);   -- (a call this Ashita lacks: skipped)
        if (runs) then
            local k0, t0 = collectgarbage('count'), M.now();
            for _ = 1, N do t[2](); end
            local dt, kb = M.now() - t0, collectgarbage('count') - k0;
            say(('  %-34s %6.0f bytes, %.4f ms'):format(t[1], kb * 1024 / N, dt * 1000 / N));
        else
            say(('  %-34s (not here)'):format(t[1]));
        end
    end
    collectgarbage('restart');
end

-- Called every frame (goomui.lua) while on or pending: ends the timing window, then the allocation second.
function M.tick()
    if (bench_wanted) then
        local ok, err = pcall(bench_run);
        collectgarbage('restart');
        if (not ok) then say('goomui bench failed: ' .. tostring(err)); end
        bench_wanted = false;
        return;
    end
    if (M.on) then
        if (M.now() < t_stop) then return; end
        M.on = false;
        report();
        collectgarbage('restart');
        collectgarbage('stop');
        mem = { at = M.now(), base = collectgarbage('count') };
        return;
    end
    if (mem ~= nil and M.now() - mem.at >= 1) then
        local kb = (collectgarbage('count') - mem.base) / (M.now() - mem.at);
        collectgarbage('restart');
        say(('  Lua memory: %.0f KB allocated per second (1 s, collector stopped); %.1f MB in use'):format(kb,
            collectgarbage('count') / 1024));
        mem = nil;
    end
end

-- Starts a timing window of secs seconds; out(line) prints the report.
function M.start(secs, out)
    say = out or print;
    if (mem ~= nil) then collectgarbage('restart'); mem = nil; end
    rec, order, pk = {}, {}, { 0, 0, 0 };
    fr = { sum = 0, longest = 0, n = 0, acc = 0, key = nil };
    t_start = M.now();
    t_stop = t_start + secs;
    jit_begin();
    collectgarbage('stop'); -- for the window: a piece's count difference is then what it allocated
    M.on = true;
end

return M;
