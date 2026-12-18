--[[
* meeb Commands / lists: sub-target fallback (dev 12-18 on 1635).
* The game refused /ma "Protect" <stal> at once ("You cannot perform that action on the selected sub-target", no
* arrow; Protect's Targets = 29: Self, Party, Alliance, Npc, no Player), as it refused <stpt> for self-only spells
* (dev 12-17 on 1464). Which party / alliance tags it takes for which spells isn't documented (bg-wiki Macro lists the
* tags only), so: after a <stal> / <stpt> pick, that line within 2 s hides and the same command goes again with <st>
* (no limit on who, bg-wiki Macro); that spell then goes straight to <st> for the rest of the session.
--]]

local M = { bad = {} };
local pend = nil;   -- { base = '/ma "Protect"', tag = '<stal>', t = os.clock(), cb = fn }
local MSG = 'cannot perform that action on the selected sub-target';

-- the tag to use for this command: <st> once the game refused this one
local NEXT = { ['<stal>'] = '<stpt>', ['<stpt>'] = '<st>' };   -- refused: alliance -> party -> any
function M.tag(base, tag)
    while (NEXT[tag] ~= nil and M.bad[base .. tag]) do tag = NEXT[tag]; end
    return tag;
end

-- a pick was sent: base is the command without its tag; cb(tag) runs before a resend (target bar hand-off)
function M.sent(base, tag, cb)
    if (tag == '<stal>' or tag == '<stpt>') then pend = { base = base, tag = tag, t = os.clock(), cb = cb };
    else pend = nil; end
end

-- dev 12-18 in game: most refusals came from the game's target arrow still being up from the pick before. A new
-- /ma ... <st..> then goes straight to whoever that arrow is on ("You cannot perform that action on the selected
-- sub-target" when it sits on an NPC). So a pick made while the arrow is up waits until it closes (Enter picks, Esc
-- cancels), then goes; a later pick replaces a waiting one. Ashita ITarget:GetIsSubTargetActive.
local function arrow_up()
    local ok, a = pcall(function () return AshitaCore:GetMemoryManager():GetTarget():GetIsSubTargetActive(); end);
    return ok and a ~= nil and a ~= 0 and a ~= false;
end
local held = nil;   -- { base, tag, cb, send, t }
local function run(h)
    if (h.cb ~= nil) then pcall(h.cb, h.tag); end
    M.sent(h.base, h.tag, h.cb);
    h.send(h.base .. ' ' .. h.tag);
end
local last_go = { base = nil, t = 0 };
function M.go(base, tag, cb, send)
    -- the same pick again within 1.5 s (a held Enter repeats: dev 12-18 log, four sends in one second) is dropped
    local now = os.clock();
    if (last_go.base == base and now - last_go.t < 1.5) then return; end
    last_go.base, last_go.t = base, now;
    local h = { base = base, tag = tag, cb = cb, send = send, t = now };
    if (not arrow_up()) then held = nil; run(h); return; end
    held = h;
    print('meeb: the target arrow is still up (Enter picks, Esc cancels); ' .. base:gsub('^/%a+ ', '') .. ' goes after.');
end
ashita.events.register('d3d_present', 'meebui_stfall_tick', function ()
    if (held == nil) then return; end
    if (os.clock() - held.t > 15) then held = nil; return; end
    if (arrow_up()) then return; end
    local h = held;
    held = nil;
    run(h);
end);

ashita.events.register('text_in', 'meebui_stfall_text', function (e)
    if (pend == nil) then return; end
    if (os.clock() - pend.t > 2) then pend = nil; return; end
    local hit = false;   -- (meebChat may already have taken or changed the line: both copies are checked)
    for _, m in ipairs({ e.message_modified, e.message }) do
        if (type(m) == 'string' and m:lower():find(MSG, 1, true)) then hit = true; end
    end
    if (not hit) then return; end
    local p = pend;
    pend = nil;
    M.bad[p.base .. p.tag] = true;
    e.blocked = true;
    local nt = M.tag(p.base, p.tag);
    print('meeb: ' .. p.base .. ' ' .. p.tag .. ' refused, trying ' .. nt);
    if (p.cb ~= nil) then pcall(p.cb, nt); end
    if (nt == '<stal>' or nt == '<stpt>') then M.sent(p.base, nt, p.cb); end
    AshitaCore:GetChatManager():QueueCommand(1, p.base .. ' ' .. nt);   -- 1 = Typed, as modules/cmdmenu.lua send
end);

return M;
