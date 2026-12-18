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
function M.tag(base, tag)
    if ((tag == '<stal>' or tag == '<stpt>') and M.bad[base .. tag]) then return '<st>'; end
    return tag;
end

-- a pick was sent: base is the command without its tag; cb(tag) runs before a resend (target bar hand-off)
function M.sent(base, tag, cb)
    if (tag == '<stal>' or tag == '<stpt>') then pend = { base = base, tag = tag, t = os.clock(), cb = cb };
    else pend = nil; end
end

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
    if (p.cb ~= nil) then pcall(p.cb, '<st>'); end
    print('meeb: ' .. p.base .. ' ' .. p.tag .. ' refused, trying <st>');
    AshitaCore:GetChatManager():QueueCommand(-1, p.base .. ' <st>');
end);

return M;
