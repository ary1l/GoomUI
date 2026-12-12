--[[
    goomui: a precise clock. C.now(): seconds from the Windows high resolution counter (QueryPerformanceCounter,
    kernel32, through LuaJIT's ffi.C); os.clock() where that is missing (tests). os.clock() in the game counts whole
    milliseconds, too coarse for load budgets of a fraction of one (minimap, mapdat, zonemesh).
--]]

local ffi = require('ffi');

local M = {};

local cnt, inv = nil, nil;  -- cnt: the counter buffer (also keeps lohi's memory alive)
local lohi = nil;           -- the counter read as two uint32 halves: numbers, where reading the int64 boxes one each call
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

return M;
