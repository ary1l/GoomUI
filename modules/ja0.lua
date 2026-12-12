--[[
* goomui ja0: /goomui ja0 [on|off] lets you move during job ability animations and while engaging, by patching two
* spots in FFXiMain.dll's code in memory. Off on every load, never saved; restored when turned off or on unload.
* From ButterFeet (banggugyangu), whose idea and patches are zechs6437's. Both under the MIT License:
*
* Copyright (c) 2021 banggugyangu
* Copyright (c) 2017 zechs6437 [github.com/zechs6437]
*
* Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
* documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
* rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
* permit persons to whom the Software is furnished to do so, subject to the following conditions:
*
* The above copyright notice and this permission notice shall be included in all copies or substantial portions of
* the Software.
*
* THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
* THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
* AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
* TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
* SOFTWARE.
]]--

require('common');
local chat = require('chat');

local J = { };

-- { pattern, the 7 bytes written there }
local PATCHES = {
    { '8B81FC00000040', { 0x8B, 0x81, 0xFC, 0x00, 0x00, 0x00, 0x90 } },                -- job ability lock
    { '66FF81????????66C781????????0807C3', { 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90 } }, -- engage lock
};
local on = nil; -- while on: { { at, the 7 bytes that were there } } per patch

local function say(text) print(chat.header('goomSwap'):append(chat.message(text))); end

function J.on()
    if (on ~= nil) then say('ja0 ON'); return; end
    local at = { };
    for i, p in ipairs(PATCHES) do
        at[i] = ashita.memory.find('FFXiMain.dll', 0, p[1], 0, 0) or 0;
        if (at[i] == 0) then say('ja0 is not available on this client.'); return; end
    end
    on = { };
    for i, p in ipairs(PATCHES) do
        on[i] = { at[i], ashita.memory.read_array(at[i], 7) };
        ashita.memory.write_array(at[i], p[2]);
    end
    say('ja0 ON');
end

-- quiet: on unload, no chat line
function J.off(quiet)
    if (on ~= nil) then
        for _, b in ipairs(on) do ashita.memory.write_array(b[1], b[2]); end
        on = nil;
    end
    if (not quiet) then say('ja0 OFF'); end
end

-- /goomui ja0 [on|off]: no word toggles
function J.command(arg)
    arg = arg and arg:lower() or nil;
    if (arg == 'on') then J.on();
    elseif (arg == 'off') then J.off();
    elseif (on ~= nil) then J.off();
    else J.on(); end
end

return J;
