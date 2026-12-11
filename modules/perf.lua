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
local say = print;

local function ms(s) return s * 1000; end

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
    if (not M.precise) then say('  (timer: os.clock, whole milliseconds only)'); end
end

-- The allocation second is running.
function M.pending() return mem ~= nil; end

-- Called every frame (goomui.lua) while on or pending: ends the timing window, then the allocation second.
function M.tick()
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
    collectgarbage('stop'); -- for the window: a piece's count difference is then what it allocated
    M.on = true;
end

return M;
