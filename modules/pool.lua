--[[
    goomui: treasure pool window. Items in the pool, time left, and every member's lot / pass.

    Sources (checked 2026-11):
      items ........ Ashita v4 SDK ffxi/inventory.h treasureitem_t via IInventory:GetTreasurePoolItem(0-9)
                     (ItemId, Count, Lot, WinningLot, WinningEntityName, DropTime). Own Lot: 0 = none,
                     65535 = passed (XIUI treasurepool/data.lua).
      0x0D2 ........ XiPackets GP_SERV_COMMAND_TROPHY_LIST: item found -> pool. 0x10 TrophyItemNo u16,
                     0x14 TrophyItemIndex u8 (pool slot).
      0x0D3 ........ XiPackets GP_SERV_COMMAND_TROPHY_SOLUTION: someone lotted / passed, or the item was
                     judged. 0x08 EntryUniqueNo u32, 0x12 EntryPoint i16, 0x14 TrophyItemIndex u8,
                     0x15 JudgeFlg u8 (>= 1: item gone), 0x26 sLootName2[16] (who acted).
                     Lot vs pass is read from EntryPoint (< 0 = pass, as XIUI does): XiPackets and XIUI
                     disagree on the EntryFlg bit, so it is not used. Lots are 0-999 (FFXIclopedia "Cast Lots").
      timeout ...... 5 minutes from the drop (FFXIclopedia "Treasure Pool"). Timed from when goomui saw the
                     0x0D2; items already in the pool at load / zone-in show no timer.
    Lots made before goomui loaded (or before you zoned in) are not known; the leader still comes from memory.

    Docked (pool_dock, the default): a one-line summary (items, how many you have not acted on, soonest time left)
    sits between the party list and alliance 1; clicking it shows or hides the full window. Not docked: the window.

    Buttons (lot / pass, lot all / pass all) send what the client sends from its own treasure menu:
      0x041 ........ XiPackets GP_CLI_COMMAND_TROPHY_ENTRY (size 0x08): 0x04 TrophyItemIndex, 0x05 PropertyItemIndex.
                     PropertyItemIndex sent as 0, as XIUI treasurepool/actions.lua does.
      0x042 ........ XiPackets GP_CLI_COMMAND_TROPHY_ABSENCE (size 0x06, sent padded to 8 as XIUI does):
                     0x04 TrophyItemIndex.
      injected with AshitaCore:GetPacketManager():AddOutgoingPacket(id, bytes) (Ashita v4 IPacketManager).

    Lot here, the other characters pass (/goomui pool mine; pool_mine = every lot on this character):
      trigger ...... the server's 0x0D3 for our own lot (EntryUniqueNo = our server id, EntryPoint >= 0, JudgeFlg 0),
                     not the click: a lot the server refuses (full inventory, rare item already owned) sends no
                     0x0D3 (LandSandBoat CTreasurePool::lotItem), so nobody passes for it.
      send ......... '/mso /goomui pool passfor <name> <slot>:<item> ...' (MultiSend: /mso = every character but
                     this one; /mss includes this one. ThornyFFXI/MultiSend README).
      receive ...... one pool per party / alliance in a zone, same slot numbers for every member (LandSandBoat
                     CParty::ReloadTreasurePool, CTreasurePool::addItem), so a character passes only when the
                     lotter is in its party / alliance and zone, and the slot holds the same item it has not acted on.
--]]

local imgui    = require('imgui');
local settings = require('settings');
local theme    = require('modules/theme');
local hilite = require('modules/hilite'); -- settings hover preview
local snap = require('modules/snap'); -- windows snap together while dragged
local DL = theme.DL;

local M = {};

local POOL_SECS  = 300;
local ZONE_GRACE = 5;     -- s after a zone packet: 0x0D2s are the pool resync, not new drops
local GONE_READS = 3;     -- reads a slot must be empty before its lots are dropped
local IDLE_READ  = 0.5;   -- s between memory reads while the pool is empty (a pool packet reads at once)
local WIDTH      = 300;

local cfg  = nil;          -- bar.lua settings table (pool_* keys live there)
local hist = {};           -- slot -> { key, item, seen (s or nil), lots = { sid -> {name, lot} }, pass = { sid -> name } }
local fresh = {};          -- slot -> { item, t }: a 0x0D2 for a new drop, waiting for memory to show it
local gone = {};           -- slot -> empty reads in a row
local zoned_at = -100;
local idle_next = 0;       -- empty pool: next memory read
local demo = false;
local sample_on = false; -- goomui's settings page shows sample rows (nothing is sent)
local function fake() return demo or sample_on; end
local placed = false;      -- window position applied since it last appeared (then it is dragged freely)
local moved = false;
local passAllAt = -100;    -- 'Pass all' asks for a second click within 3 s
local p_open = { true };

local COL = {
    title  = { 0.85, 0.75, 0.45, 1.0 },
    item   = { 1.00, 1.00, 1.00, 1.0 },
    timer  = { 0.70, 0.70, 0.75, 1.0 },
    urgent = { 1.00, 0.45, 0.35, 1.0 },
    lead   = { 1.00, 0.82, 0.25, 1.0 },
    lot    = { 0.80, 0.90, 1.00, 1.0 },
    me     = { 0.55, 1.00, 0.55, 1.0 },
    pass   = { 0.55, 0.55, 0.55, 1.0 },
    wait   = { 0.45, 0.45, 0.50, 1.0 },
    cant   = { 1.00, 0.45, 0.35, 1.0 },
};
local PANEL_BG = theme.u32(14, 12, 6, 150);
local ACCENT   = theme.u32(200, 165, 70);
-- the summary chip's outlined text (same hues as COL)
local CHIP_COL = {
    title = theme.u32(217, 191, 115), item = theme.u32(255, 255, 255), me = theme.u32(140, 255, 140),
    timer = theme.u32(190, 190, 200), urgent = theme.u32(255, 115, 89), dim = theme.u32(160, 160, 170),
};

-- Clickable (buttons) and draggable anywhere off the buttons; position saved on release.
local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground);

local function now() return ashita.time.get_tick64() / 1000; end

local function cstr(data, off, n) -- fixed-size, NUL-padded name
    local s = data:sub(off + 1, off + n);
    return s:match('^[^%z]*') or '';
end

local names = {};
local function item_name(id)
    local n = names[id];
    if (n == nil) then
        local r = AshitaCore:GetResourceManager():GetItemById(id);
        n = (r ~= nil and r.Name ~= nil and r.Name[1] ~= nil and r.Name[1] ~= '') and r.Name[1] or ('item ' .. id);
        names[id] = n;
    end
    return n;
end

-- Your boxes' bags (party.lua crew data: goomui on each box): free inventory slots, Rare pool items held. nil: unknown.
local function crew_bag(name)
    local party = package.loaded['modules/party'];
    if (party == nil or party.crew_bag == nil) then return nil; end
    return party.crew_bag(name);
end

local function new_hist(key, item, seen)
    return { key = key, item = item, seen = seen, lots = {}, pass = {} };
end

------------------------------------------------------------
-- lot / pass (outgoing)
------------------------------------------------------------
local function send(id, slot)
    AshitaCore:GetPacketManager():AddOutgoingPacket(id, { id, 0x04, 0x00, 0x00, slot, 0x00, 0x00, 0x00 });
end
local function lot(slot)  if (not fake()) then send(0x41, slot); end end
local function pass(slot) if (not fake()) then send(0x42, slot); end end

------------------------------------------------------------
-- mine: lot here, the other characters pass (header: trigger / send / receive)
------------------------------------------------------------
local WANT_SECS = 10;    -- a /goomui pool mine lot waits this long for the server's 0x0D3
local OUT_WAIT  = 0.2;   -- s to gather a Lot all's confirmations into one /mso
local want = {};         -- slot -> { item, t }: lotted by /goomui pool mine
local outq, outAt = {}, nil; -- slot -> item: our confirmed lots, not sent yet

local function queue_pass(slot, item)
    outq[slot] = item;
    if (outAt == nil) then outAt = now(); end
end

local function flush()
    if (outAt == nil or now() - outAt < OUT_WAIT) then return; end
    outAt = nil;
    local parts = {};
    for slot, item in pairs(outq) do parts[#parts + 1] = slot .. ':' .. item; outq[slot] = nil; end
    table.sort(parts);
    local me = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0);
    if (#parts == 0 or me == nil or me == '') then return; end
    AshitaCore:GetChatManager():QueueCommand(-1, ('/mso /goomui pool passfor %s %s'):fmt(me, table.concat(parts, ' ')));
end

local function pool_item(slot) -- id in that pool slot (0: none)
    local it = AshitaCore:GetMemoryManager():GetInventory():GetTreasurePoolItem(slot);
    local id = (it ~= nil) and it.ItemId or 0;
    if (id == nil or id == 65535) then id = 0; end
    return id, it;
end

-- /goomui pool mine [item]: every item (or those whose name contains it) not passed here: lot it, then the others pass
local function mine(filter)
    if (demo) then return 'Treasure pool demo is on (/goomui pool demo): nothing sent.'; end
    local got = {};
    for slot = 0, 9 do
        local id, it = pool_item(slot);
        local nm = (id > 0) and item_name(id) or nil;
        if (nm ~= nil and (filter == nil or nm:lower():find(filter, 1, true) ~= nil)) then
            local my = it.Lot or 0;
            if (my == 0) then
                want[slot] = { item = id, t = now() };
                send(0x41, slot);
                got[#got + 1] = nm;
            elseif (my ~= 65535) then -- lotted already: only the others' pass
                queue_pass(slot, id);
                got[#got + 1] = nm;
            end
        end
    end
    if (#got == 0) then
        return (filter ~= nil) and ('Treasure pool: nothing to lot matching "%s".'):fmt(filter) or 'Treasure pool: nothing to lot.';
    end
    return 'Mine: ' .. table.concat(got, ', ') .. ' (your other characters pass once the lot lands).';
end

-- /goomui pool passfor <lotter> <slot>:<item> ...: run here by the lotter's /mso
local function pass_for(args)
    local who = args[4];
    if (who == nil) then return nil; end
    local party = AshitaCore:GetMemoryManager():GetParty();
    local zone, lw, ok = party:GetMemberZone(0), who:lower(), false;
    for i = 1, 17 do
        local nm = party:GetMemberName(i);
        if (party:GetMemberIsActive(i) ~= 0 and nm ~= nil and nm:lower() == lw and party:GetMemberZone(i) == zone) then
            ok = true;
            break;
        end
    end
    if (not ok) then return nil; end -- another party or zone: another pool, its slot numbers are not ours
    local done = {};
    for i = 5, #args do
        local s, n = args[i]:match('^(%d+):(%d+)$');
        local slot, item = tonumber(s), tonumber(n);
        if (slot ~= nil and slot < 10) then
            local id, it = pool_item(slot);
            if (id > 0 and id == item and (it.Lot or 0) == 0) then
                send(0x42, slot);
                done[#done + 1] = item_name(id);
            end
        end
    end
    if (#done == 0) then return nil; end
    return ('Passed for %s: %s.'):fmt(who, table.concat(done, ', '));
end

------------------------------------------------------------
-- packets
------------------------------------------------------------
function M.packet_in(e)
    if (e.id == 0x000A or e.id == 0x00D2 or e.id == 0x00D3) then idle_next = 0; end
    if (e.id == 0x000A) then
        zoned_at = now();
        want, outq, outAt = {}, {}, nil; -- a new zone, a new pool
    elseif (e.id == 0x00D2) then
        local d = e.data;   -- each e.data read copies the packet: once
        local item = struct.unpack('H', d, 0x10 + 1);
        local slot = struct.unpack('B', d, 0x14 + 1);
        if (item ~= 0 and slot < 10 and now() - zoned_at > ZONE_GRACE) then
            fresh[slot] = { item = item, t = now() };
        end
    elseif (e.id == 0x00D3) then
        local d = e.data;
        local slot = struct.unpack('B', d, 0x14 + 1);
        if (slot >= 10) then return; end
        if (struct.unpack('B', d, 0x15 + 1) >= 1) then -- judged: won, lost or cleared
            hist[slot], fresh[slot], want[slot], outq[slot] = nil, nil, nil, nil;
            return;
        end
        local sid  = struct.unpack('I4', d, 0x08 + 1);
        local pt   = struct.unpack('h', d, 0x12 + 1);
        local name = cstr(d, 0x26, 16);
        if (sid == 0 or name == '') then return; end
        if (pt >= 0 and sid == AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0)) then -- our lot landed
            local w = want[slot];
            want[slot] = nil;
            if ((cfg ~= nil and cfg.pool_mine) or (w ~= nil and now() - w.t < WANT_SECS)) then
                local id = pool_item(slot);
                if (id == 0 and w ~= nil) then id = w.item; end
                if (id > 0) then queue_pass(slot, id); end
            end
        end
        local h = hist[slot];
        if (h == nil) then h = new_hist(nil, 0, nil); h.made = now(); hist[slot] = h; end -- memory catches up next frame
        if (pt < 0) then
            h.lots[sid], h.pass[sid] = nil, name;
        else
            h.lots[sid], h.pass[sid] = { name = name, lot = pt }, nil;
        end
    end
end

------------------------------------------------------------
-- memory read (once per frame)
------------------------------------------------------------
local rows = {};  -- reused: { slot, h, my, lead, leadLot }

local function read_pool()
    local inv = AshitaCore:GetMemoryManager():GetInventory();
    local n = 0;
    for slot = 0, 9 do
        local it = inv:GetTreasurePoolItem(slot);
        local id = (it ~= nil) and it.ItemId or 0;
        if (id ~= nil and id > 0 and id ~= 65535) then
            gone[slot] = 0;
            local key = id .. ':' .. tostring(it.DropTime);
            local h = hist[slot];
            -- (a key-less one older than 5 s is stale: lots for an item that already left, not this new one's)
            if (h ~= nil and h.key == nil and (h.item == id or (h.item == 0 and now() - (h.made or 0) < 5))) then
                h.key, h.item = key, id; -- lots arrived before memory showed the item
            end
            if (h == nil or h.key ~= key) then
                local f = fresh[slot];
                local seen = (f ~= nil and f.item == id) and f.t or nil;
                h = new_hist(key, id, seen);
                hist[slot] = h;
            end
            local f = fresh[slot];
            if (h.seen == nil and f ~= nil and f.item == id) then h.seen = f.t; end
            fresh[slot] = nil;
            n = n + 1;
            local r = rows[n] or {};
            rows[n] = r;
            r.slot, r.h, r.my = slot, h, it.Lot or 0; -- one item per slot: three crystals are three slots (XiPackets 0x0D2 TrophyItemNum)
            r.lead = (it.WinningEntityName ~= nil) and tostring(it.WinningEntityName):match('^[^%z]*') or '';
            r.leadLot = it.WinningLot or 0;
        else
            gone[slot] = (gone[slot] or 0) + 1;
            if (gone[slot] >= GONE_READS and hist[slot] ~= nil and hist[slot].key ~= nil) then hist[slot] = nil; end
        end
    end
    for i = n + 1, #rows do rows[i] = nil; end
    return n;
end

------------------------------------------------------------
-- demo rows (/goomui pool demo)
------------------------------------------------------------
local function demo_rows()
    local t = now();
    local function H(id, seen, lots, passes, n)
        local h = new_hist('demo' .. id .. ':' .. (n or 1), id, seen);
        for i, l in ipairs(lots) do h.lots[i] = { name = l[1], lot = l[2] }; end
        for i, p in ipairs(passes) do h.pass[100 + i] = p; end
        return h;
    end
    -- Member1 = you (same placeholder names as the party list setup)
    rows[1] = { slot = 0, my = 0, lead = 'Member3', leadLot = 912,
        h = H(16555, t - 40, { { 'Member3', 912 }, { 'Member4', 455 } }, { 'Member6' }) };
    rows[2] = { slot = 1, my = 65535, lead = '', leadLot = 0,
        h = H(13014, t - 250, {}, { 'Member2', 'Member5' }) };
    -- three of the same drop: three slots, one item each (the pool never stacks them)
    for i = 0, 2 do
        rows[3 + i] = { slot = 2 + i, my = 0, lead = '', leadLot = 0, h = H(844, t - 15, {}, {}, i + 1) };
    end
    for i = 6, #rows do rows[i] = nil; end
    return 5;
end

------------------------------------------------------------
-- draw
------------------------------------------------------------
local list = {};
local function sorted_lots(h)
    for i = #list, 1, -1 do list[i] = nil; end
    for _, l in pairs(h.lots) do list[#list + 1] = l; end
    table.sort(list, function (a, b) return a.lot > b.lot; end);
    return list;
end

-- A row's lots, passes and waiting count flow left to right and start a new line when the next piece does not fit
-- (always on the same line, a piece near the edge wrapped one letter per line). A piece wider than the row wraps
-- from a line start (the window's wrap position), and the next one starts below it.
local ROW_W = WIDTH - 24; -- inside the window padding and the row indent (rescaled in M.render)
local lineX = 0;          -- px used on the current line
local function inline(col, s, first)
    local w = imgui.CalcTextSize(s);
    local gap = theme.px(6);
    if (not first) and (lineX + gap + w <= ROW_W) then
        imgui.SameLine(0, gap);
        lineX = lineX + gap + w;
    else
        lineX = (w > ROW_W) and ROW_W or w;
    end
    imgui.TextColored(col, s);
end

local function draw_row(r, party, myName, myZone)
    local h = r.h;
    local name = item_name(h.item);
    -- [Lot] while you have not acted, [Pass] until you passed; then the name; time left at the right edge
    local sid = tostring(r.slot);
    if (r.my == 0) then
        if (imgui.SmallButton('Lot##goomui_pool_lot' .. sid)) then lot(r.slot); end
        imgui.SameLine(0, 4);
    end
    if (r.my ~= 65535) then
        if (imgui.SmallButton('Pass##goomui_pool_pass' .. sid)) then pass(r.slot); end
        imgui.SameLine(0, 6);
    end
    imgui.TextColored(COL.item, name);
    if (h.seen ~= nil) then
        local left = math.max(0, POOL_SECS - (now() - h.seen));
        local t = ('%d:%02d'):fmt(math.floor(left / 60), math.floor(left % 60));
        imgui.SameLine(WIDTH - theme.px(12) - imgui.CalcTextSize(t));
        imgui.PushTextWrapPos(-1); -- never wrap the timer
        imgui.TextColored(left < 60 and COL.urgent or COL.timer, t);
        imgui.PopTextWrapPos();
    end

    -- who acted: lots high to low (leader gold, you green), then passes, then members still to act
    local acted, first = {}, true;
    imgui.Indent(8);
    local lots = sorted_lots(h);
    local mineShown = false;
    for i = 1, #lots do
        local l = lots[i];
        acted[l.name] = true;
        local col = (l.name == myName) and COL.me or ((l.name == r.lead or (i == 1 and r.lead == '')) and COL.lead or COL.lot);
        if (l.name == myName) then mineShown = true; end
        inline(col, ('%s %d'):fmt(l.name, l.lot), first); first = false;
    end
    if (not mineShown and r.my > 0 and r.my < 65535) then -- own lot from memory (e.g. made before goomui saw it)
        inline(COL.me, ('%s %d'):fmt(myName, r.my), first); first = false; acted[myName] = true;
    end
    if (#lots == 0 and r.lead ~= '' and r.leadLot > 0 and not acted[r.lead]) then
        inline(COL.lead, ('%s %d'):fmt(r.lead, r.leadLot), first); first = false; acted[r.lead] = true;
    end
    local ps = {};
    for _, nm in pairs(h.pass) do acted[nm] = true; ps[#ps + 1] = nm; end
    if (r.my == 65535 and not acted[myName]) then acted[myName] = true; ps[#ps + 1] = myName; end -- own pass (memory)
    if (#ps > 0) then
        table.sort(ps);
        inline(COL.pass, 'pass: ' .. table.concat(ps, ', '), first); first = false;
    end
    if (party ~= nil and not fake()) then
        -- members in this zone still to act; trusts (entity index 1792+, XiPackets 0x00E: spawnables) never lot.
        -- Of those, your boxes that can't lot it: a full inventory, or a Rare item they already hold.
        local w, cant = {}, {};
        for i = 0, 17 do
            if (party:GetMemberIsActive(i) ~= 0 and party:GetMemberZone(i) == myZone
                and party:GetMemberTargetIndex(i) < 1792) then
                local nm = party:GetMemberName(i);
                if (nm ~= nil and nm ~= '' and not acted[nm]) then
                    w[#w + 1] = nm;
                    local free, rare = crew_bag(nm);
                    if (free == 0) then cant[#cant + 1] = nm .. ' (full)';
                    elseif (rare ~= nil and rare[h.item]) then cant[#cant + 1] = nm .. ' (has one)'; end
                end
            end
        end
        if (#w > 0) then -- a count; the names on hover (an alliance's 17 names were most of the window)
            inline(COL.wait, ('waiting %d'):fmt(#w), first); first = false;
            if (imgui.IsItemHovered()) then imgui.SetTooltip(table.concat(w, ', ')); end
        end
        if (#cant > 0) then inline(COL.cant, "can't: " .. table.concat(cant, ', '), first); first = false; end
    end
    if (first) then imgui.TextColored(COL.wait, 'no lots yet'); end
    imgui.Unindent(8);
end

local function draw_rows(n, party, myName, myZone)
    for i = 1, n do
        imgui.Separator();
        draw_row(rows[i], party, myName, myZone);
    end
end

-- Free inventory slots of your boxes in this zone, when two or more report them (goomui crew data).
local function draw_free(party, myZone)
    if (party == nil or fake()) then return; end
    local names, free = {}, {};
    for i = 0, 17 do
        if (party:GetMemberIsActive(i) ~= 0 and party:GetMemberZone(i) == myZone) then
            local nm = party:GetMemberName(i);
            local f = crew_bag(nm);
            if (f ~= nil) then names[#names + 1], free[#names + 1] = nm, f; end
        end
    end
    if (#names < 2) then return; end
    imgui.Separator();
    inline(COL.wait, 'Free slots', true);
    for i = 1, #names do inline((free[i] == 0) and COL.cant or COL.lot, ('%s %d'):fmt(names[i], free[i]), false); end
end

-- Your boxes in this zone with a full inventory, for the summary: their name (one) or how many.
local function full_boxes(party, myZone)
    if (party == nil or fake()) then return nil; end
    local first, n = nil, 0;
    for i = 0, 17 do
        if (party:GetMemberIsActive(i) ~= 0 and party:GetMemberZone(i) == myZone) then
            local nm = party:GetMemberName(i);
            if (crew_bag(nm) == 0) then n = n + 1; first = first or nm; end
        end
    end
    if (n == 0) then return nil; end
    return (n == 1) and (first .. ' full') or (n .. ' full');
end

-- title row: Lot all (items you have not acted on) / Pass all (needs a second click within 3 s)
local function draw_title(n)
    local mineOn = (cfg.pool_mine == true);
    imgui.TextColored(COL.title, fake() and 'Treasure pool (demo)' or (mineOn and 'Pool - others pass' or 'Treasure pool'));
    if (mineOn and imgui.IsItemHovered()) then
        imgui.SetTooltip('A lot here makes your other characters pass that item (MultiSend). /goomui pool mine off');
    end
    imgui.SameLine(0, 10);
    if (imgui.SmallButton('Lot all##goomui_pool_lotall')) then
        for i = 1, n do if (rows[i].my == 0) then lot(rows[i].slot); end end
    end
    imgui.SameLine(0, 4);
    local confirm = (now() - passAllAt) < 3;
    if (imgui.SmallButton((confirm and 'Pass all? again' or 'Pass all') .. '##goomui_pool_passall')) then
        if (confirm) then
            passAllAt = -100;
            for i = 1, n do if (rows[i].my ~= 65535) then pass(rows[i].slot); end end
        else
            passAllAt = now();
        end
    end
end

------------------------------------------------------------
-- summary (docked between the party list and alliance 1)
------------------------------------------------------------
local CHIP_FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground, ImGuiWindowFlags_NoMove);
local chipW, chipH = 150, 16; -- its size last frame (placement uses it)
local CHIP_PAD = { 6, 1 };     -- one text line high: fits the low-fi gap under an alliance (one empty 12 px row + 6)
local CHIP_V = { 0, 0 };   -- the chip's place / size, reused each frame
local CHIP_GAP = 10;           -- px between its pieces
local chip_open = { true };
local chip_t, chip_c, chip_n = {}, {}, 0;
local function piece(t, c) chip_n = chip_n + 1; chip_t[chip_n], chip_c[chip_n] = t, c; end

local function dock()
    local party = package.loaded['modules/party'];
    if (party == nil or party.dock == nil) then return nil; end
    return party.dock();
end

local function summary(n) -- items you have not acted on, soonest time left (nil: none timed), newest drop seen
    local act, soon, newest = 0, nil, nil;
    for i = 1, n do
        local r = rows[i];
        if (r.my == 0) then act = act + 1; end
        local seen = r.h.seen;
        if (seen ~= nil) then
            local left = math.max(0, POOL_SECS - (now() - seen));
            if (soon == nil or left < soon) then soon = left; end
            if (newest == nil or seen > newest) then newest = seen; end
        end
    end
    return act, soon, newest;
end

-- Right-aligned to the party list: centred in the gap under the alliance's last member row; no room there (a full
-- alliance), above the alliance lists, never over a member; no alliance, just above the party list. With the lists
-- hidden, just above the window's saved spot.
local function draw_chip(n)
    local right, top, above, stack = dock();
    local x, y = cfg.pool_x, cfg.pool_y - chipH - 4;
    if (right ~= nil) then
        x = math.floor(right - chipW);
        if (above == nil) then
            y = math.floor(top - chipH - 4);
        elseif ((top - above) >= chipH + 4) then
            y = math.floor(above + ((top - above) - chipH) / 2);
        else
            y = math.floor(stack - chipH - 4);
        end
    end
    CHIP_V[1], CHIP_V[2] = x, y;
    imgui.SetNextWindowPos(CHIP_V, ImGuiCond_Always);
    chip_open[1] = true;
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, CHIP_PAD);
    if (imgui.Begin('##goomui_pool_chip', chip_open, CHIP_FLAGS)) then
        local wx, wy = imgui.GetWindowPos();
        local ww, wh = imgui.GetWindowSize();
        chipW, chipH = ww, wh;
        local act, soon, newest = summary(n);
        local dl = imgui.GetWindowDrawList();
        theme.plate(dl, wx, wy, wx + ww, wy + wh, PANEL_BG, 'pool');
        if (theme.panel_stripe) then DL.AddRectFilled(dl, { wx, wy + 2 }, { wx + 3, wy + wh - 2 }, ACCENT); end
        if (newest ~= nil and now() - newest < 4) then -- a new drop: outlined for a few seconds
            DL.AddRect(dl, { wx, wy }, { wx + ww, wy + wh }, ACCENT, 4.0, 0, 1.5);
        end
        -- Pool  5 items  4 to lot  0:50 left  [+]   (outlined like the party list text)
        chip_n = 0;
        piece(fake() and 'Pool (demo)' or 'Pool', CHIP_COL.title);
        piece((n == 1) and '1 item' or (n .. ' items'), CHIP_COL.item);
        if (act > 0) then piece(act .. ' to lot', CHIP_COL.me); end
        if (soon ~= nil) then
            piece(('%d:%02d left'):fmt(math.floor(soon / 60), math.floor(soon % 60)),
                (soon < 60) and CHIP_COL.urgent or CHIP_COL.timer);
        end
        local p = AshitaCore:GetMemoryManager():GetParty();
        local full = full_boxes(p, p:GetMemberZone(0));
        if (full ~= nil) then piece(full, CHIP_COL.urgent); end
        piece(cfg.pool_open and '[-]' or '[+]', CHIP_COL.dim);
        local tw = 0;
        for i = 1, chip_n do tw = tw + imgui.CalcTextSize(chip_t[i]) + ((i > 1) and CHIP_GAP or 0); end
        local _, th = imgui.CalcTextSize('Hg');
        local tx, ty = imgui.GetCursorScreenPos();
        CHIP_V[1], CHIP_V[2] = tw + 2, th;
        imgui.Dummy(CHIP_V);
        tx = tx + 1;
        for i = 1, chip_n do
            theme.text_outlined(dl, tx, ty, chip_c[i], chip_t[i]);
            tx = tx + imgui.CalcTextSize(chip_t[i]) + CHIP_GAP;
        end
        if (imgui.IsWindowHovered()) then
            imgui.SetTooltip(cfg.pool_open and 'Click: hide the pool window' or 'Click: show the pool window');
            if (imgui.IsMouseClicked(0)) then
                cfg.pool_open = not cfg.pool_open;
                placed = false;
                pcall(settings.save, 'bar');
            end
        end
    end
    imgui.End();
    imgui.PopStyleVar();
end

-- Content > Treasure pool > Text: item names (and the summary's) and the time left under 60 s (Theme / Own,
-- theme.opt_rgb on bar.lua's pool_tcol / pool_wcol), and the text size pushed (goomui.lua pops it)
COL.base = { item = { 1.00, 1.00, 1.00 }, urgent = { 1.00, 0.45, 0.35 } };
COL.keys = { item = 'pool_tcol', urgent = 'pool_wcol' };
function M.text_begin()
    if (cfg == nil) then return false; end
    for k, key in pairs(COL.keys) do
        local t, d = COL[k], COL.base[k];
        local r, g, b = theme.opt_rgb(cfg, key);
        if (r ~= nil) then t[1], t[2], t[3] = r / 255, g / 255, b / 255; else t[1], t[2], t[3] = d[1], d[2], d[3]; end
    end
    CHIP_COL.item = theme.u32(math.floor(COL.item[1] * 255 + 0.5), math.floor(COL.item[2] * 255 + 0.5),
        math.floor(COL.item[3] * 255 + 0.5));
    return theme.font_push((tonumber(cfg.pool_fs) or 100) / 100);
end
function M.render(preview)
    sample_on = (preview == true) and (cfg ~= nil) and (cfg.show_pool ~= false);
    -- Pixel sizes follow the global UI scale (theme.ui_scale).
    WIDTH, ROW_W, CHIP_GAP = theme.px(300), theme.px(276), theme.px(10);
    CHIP_PAD[1], CHIP_PAD[2] = theme.px(6), theme.px(1);
    flush(); -- confirmed lots -> the other characters' pass (also with the window off)
    if (cfg == nil or cfg.show_pool == false) then return; end
    local n = 0;
    if (demo) then
        n = demo_rows();
    else
        if (sample_on or now() >= idle_next) then
            n = read_pool();
            if (n == 0) then idle_next = now() + IDLE_READ; end
        end
        -- the settings page's sample: only while the real pool is empty
        if (n == 0 and sample_on) then n = demo_rows(); else sample_on = false; end
    end
    if (n == 0) then placed = false; return; end
    if (cfg.pool_dock ~= false) then
        draw_chip(n);
        if (not cfg.pool_open and not sample_on) then placed = false; return; end
    end

    local party = AshitaCore:GetMemoryManager():GetParty();
    local myName = fake() and 'Member1' or (party:GetMemberName(0) or '');
    local myZone = party:GetMemberZone(0);

    if (not placed) then -- saved spot once when it appears; dragged freely after that
        imgui.SetNextWindowPos({ cfg.pool_x, cfg.pool_y }, ImGuiCond_Always);
        placed = true;
    end
    snap.pre('pool', true);   -- while dragged: where it snaps; attached: on that edge
    p_open[1] = true;
    -- Lock all (Home): it stays put
    if (imgui.Begin('##goomui_pool', p_open, snap.held() and bit.bor(FLAGS, ImGuiWindowFlags_NoMove) or FLAGS)) then
        if (hilite.want('content')) then hilite.add_window(); end
        snap.post('pool', true);
        local wx, wy = imgui.GetWindowPos();
        local ww, wh = imgui.GetWindowSize();
        local dl = imgui.GetWindowDrawList();
        theme.plate(dl, wx, wy, wx + ww, wy + wh, PANEL_BG, 'pool');
        if (theme.panel_stripe) then DL.AddRectFilled(dl, { wx, wy + 2 }, { wx + 5, wy + wh - 2 }, ACCENT); end
        imgui.PushTextWrapPos(WIDTH - theme.px(8));
        imgui.Dummy({ WIDTH - theme.px(16), 0 }); -- fixed width (the window auto-sizes to its content)
        local ok, err = pcall(draw_title, n);
        if (ok) then ok, err = pcall(draw_rows, n, party, myName, myZone); end
        if (ok) then ok, err = pcall(draw_free, party, myZone); end
        imgui.PopTextWrapPos();
        if (not ok) then imgui.End(); error(err, 0); end -- keep Begin / End and the wrap stack paired
        local nx, ny = math.floor(wx + 0.5), math.floor(wy + 0.5);
        if (nx ~= cfg.pool_x or ny ~= cfg.pool_y) then
            cfg.pool_x, cfg.pool_y, moved = nx, ny, true;
        end
        if (moved and imgui.IsMouseReleased(0)) then moved = false; pcall(settings.save, 'bar'); end
    end
    imgui.End();
end

function M.set_cfg(t) cfg = t; placed = false; end

-- /goomui pool [demo|open|dock|mine [item|on|off]|passfor ...]; args = the whole command line, split
function M.command(arg, args)
    if (arg == 'demo') then demo = not demo; return demo and 'Treasure pool demo on.' or 'Treasure pool demo off.'; end
    if (arg == 'passfor') then return pass_for(args or {}); end
    if (cfg == nil) then return nil; end
    if (arg == 'mine') then
        local f = (args ~= nil and #args >= 4) and table.concat(args, ' ', 4):lower() or nil;
        if (f ~= 'on' and f ~= 'off') then return mine(f); end
        cfg.pool_mine = (f == 'on');
        pcall(settings.save, 'bar');
        return cfg.pool_mine and 'Treasure pool: a lot here makes your other characters pass it (MultiSend).'
            or 'Treasure pool: lots here are plain lots.';
    end
    if (arg == 'open') then
        cfg.pool_open, placed = not cfg.pool_open, false;
        pcall(settings.save, 'bar');
        return 'Treasure pool window ' .. (cfg.pool_open and 'shown.' or 'hidden (summary only).');
    elseif (arg == 'dock') then
        cfg.pool_dock = (cfg.pool_dock == false);
        pcall(settings.save, 'bar');
        return cfg.pool_dock and 'Treasure pool: summary by the party list (click it for the window).'
            or 'Treasure pool: window only.';
    end
    cfg.show_pool = (cfg.show_pool == false);
    pcall(settings.save, 'bar');
    return 'Treasure pool window ' .. (cfg.show_pool and 'on.' or 'off.');
end

return M;
