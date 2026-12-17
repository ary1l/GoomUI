--[[
* MeebUI: meeb Items and meeb shop list, in place of the game's item list windows (Game UI page, /meebui items).
*
* While the game's Items window or a shop's buy list is open (opened as always), it is hidden and this list is drawn
* where it was: the same rows, lit by the game's own cursor, with the lit item's description under it. The game keeps
* the keys and the pad, so Enter / confirm, using, sorting, buying and Escape all happen in the game as always. A
* click on an Items row picks it in the game as Enter would (rows on the game's page showing; modules/ui.lua
* game_pick); a click on a shop row does nothing. Nothing is sent.
*
* It only takes over when its rows match the game's: the game's own row count must equal the items it would list.
* When they differ, the game's window stays and the two counts are named once in chat, so the next build can follow.
*
* Sources:
*   window ids .... 'inventor' (Inventory), 'shop    ' (Merchant Items): Team-XIUI/XIUIplus
*                   src/shared/native_menu_windows.hpp. 'shopbuy ' / 'shopsell' are the buy / sell Yes/No prompts
*                   (genoxd/ffxi_hide_ui engine/core.h kPrompts), drawn by modules/yesnowin.lua.
*   picked row .... modules/ui.lua game_window_row: the cursor counts from the page's top, plus the list's scroll
*                   (sruon/Ashita4-MenuManager raw/yk_wnd_list.h, MIT).
*   bag rows ...... the bag's items in slot order, empty slots left out (IInventory:GetContainerItem, Ashita v4 SDK);
*                   the bag is the carried one whose item count is the game's row count, Inventory first.
*   shop rows ..... atom0s XiPackets server 0x003C GP_SERV_SHOP_LIST: 0x04 ShopItemOffsetIndex (u16), items from
*                   0x08, 12 bytes each: ItemPrice u32, ItemNo u16 (ShopIndex unused by the client); a list starts
*                   again when the offset is 0.
*   descriptions .. modules/equipwin.lua (the item's text, decoded).
--]]

require('common');
local imgui = require('imgui');
local bit   = require('bit');
local settings = require('settings');
local theme = require('modules/theme');
local ML    = require('modules/menulook');   -- the meeb menus' shared look: panel opacity, title, row icons
local U     = require('modules/ui');
local snap  = require('modules/snap');

local M = {};

local BAGS = { 0, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16 };
local BAG_NAME = { [0] = 'Inventory', [5] = 'Mog Satchel', [6] = 'Mog Sack', [7] = 'Mog Case', [8] = 'Wardrobe',
    [10] = 'Wardrobe 2', [11] = 'Wardrobe 3', [12] = 'Wardrobe 4', [13] = 'Wardrobe 5', [14] = 'Wardrobe 6',
    [15] = 'Wardrobe 7', [16] = 'Wardrobe 8' };
local IDS = { 'bank    ', 'inventor', 'shop    ' };
-- 'bank    ': a Moogle bag's list ('storage2' picks the bag; ids from the dev's probe 12-15). Bag row -> container
-- (Ashita v4 container ids: 1 Mog Safe, 9 Mog Safe 2, 4 Mog Locker, 5-7 Satchel / Sack / Case, 8 and 10-16 Wardrobes).
local BANK = { [1] = 1, [2] = 9, [3] = 4, [4] = 5, [5] = 6, [6] = 7, [7] = 8, [8] = 10, [9] = 11, [10] = 12, [11] = 13,
    [12] = 14, [13] = 15, [14] = 16 };
local BANK_NAME = { 'Mog Safe', 'Mog Safe 2', 'Mog Locker', 'Mog Satchel', 'Mog Sack', 'Mog Case', 'Mog Wardrobe',
    'Mog Wardrobe 2', 'Mog Wardrobe 3', 'Mog Wardrobe 4', 'Mog Wardrobe 5', 'Mog Wardrobe 6', 'Mog Wardrobe 7',
    'Mog Wardrobe 8' };
local SHOP = { ['shop    '] = true };
-- While meeb Shop is drawn: the game's item box and gil box under it are hidden (meeb Shop shows the description and
-- the gil), and the help bar (dev's shop probe 12-17: iteminfo 130,240 and money 16,240 overlapped meeb Shop; the help
-- bar read "Shop | Purchase merchandise."; the other agent's R24). Given back when meeb Shop goes.
local SHOP_HIDE = { ['iteminfo'] = true, ['money   '] = true };
local shop_extra = false;
-- The game's Buy / Sell box ('shopmain', 2 rows, at 16,818 over the chat in the probe): drawn meeb at meeb Shop's
-- spot while its list isn't up; the lit row follows the game's cursor; keys stay the game's (a click does nothing).
local SHOPMAIN = { ['shopmain'] = true };
local main_hidden = false;
local EQUIP = { ['equip   '] = true };
local shop = {};          -- [row from 1] = { id, price }, from 0x03C
local cache = { count = -1, t = -10 };   -- the bag rows last found
local cfg = nil;
local hidden = {};        -- ids hidden now
local told = {};          -- 'id:game:ours' named in chat this session
local out = {};
local moved = false;
local last_row, P_OPEN = {}, { true };

local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground,
    ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoSavedSettings);
local PANEL_BG = theme.u32(14, 12, 6, 200);
local GOLD = { 0.85, 0.75, 0.45, 1 };
local BORDER = ((ashita.interface_version or 0) >= 4.3) and ImGuiChildFlags_Borders or true;

local function rm() return AshitaCore:GetResourceManager(); end
local function iname(id)
    local r = rm():GetItemById(id);
    return (r and r.Name and r.Name[1]) or ('#' .. tostring(id)), r;
end

-- a bag's items in slot order, empties left out
local function bag_rows(inv, b)
    local rows = {};
    local max = inv:GetContainerCountMax(b) or 0;
    for i = 1, max do
        local it = inv:GetContainerItem(b, i);
        if (it ~= nil and it.Id ~= 0 and it.Id ~= 65535) then rows[#rows + 1] = { id = it.Id, n = it.Count or 1 }; end
    end
    return rows;
end

-- The rows for an open window when they match the game's count: rows, title; else nil and the counts.
-- Bazaar > Set Prices fills the shop window with your own items, no 0x03C (dev 12-17 on 1497; view asked 02:56Z, the
-- other agent's R18b). Which of your items it lists isn't known yet (the shot had 30, then 78 rows), so three sets are
-- tried, each in Inventory slot order: all carried; not Ex (item flag 0x4000, LSB ITEM_FLAG_EX: can't be sold to
-- players); not Ex and not worn. Only a set whose count is the game's is drawn; the counts are said once in chat to
-- settle which. Right column: the price already set (Ashita sdk item_t Price: "if being sold in bazaar").
local baz_told = {};
local function bazaar_rows(count)
    local inv = AshitaCore:GetMemoryManager():GetInventory();
    local res = AshitaCore:GetResourceManager();
    if (inv == nil) then return nil; end
    local worn = {};
    for slot = 0, 15 do
        local eq = inv:GetEquippedItem(slot);
        local ix = eq and eq.Index or 0;
        if (ix ~= 0 and bit.rshift(ix, 8) == 0) then worn[bit.band(ix, 0xFF)] = true; end
    end
    local all, noex, sell = {}, {}, {};
    for i = 1, (inv:GetContainerCountMax(0) or 0) do
        local it = inv:GetContainerItem(0, i);
        if (it ~= nil and it.Id ~= 0 and it.Id ~= 65535) then
            local r = { id = it.Id, n = it.Count or 1, price = it.Price or 0, bz = true };
            all[#all + 1] = r;
            local ri = res:GetItemById(it.Id);
            if (ri ~= nil and bit.band(ri.Flags or 0, 0x4000) == 0) then
                noex[#noex + 1] = r;
                if (not worn[i]) then sell[#sell + 1] = r; end
            end
        end
    end
    local k = ('%d:%d:%d:%d'):format(count, #all, #noex, #sell);
    if (not baz_told[k]) then
        baz_told[k] = true;
        print(('[MeebUI] meeb Bazaar check: game %d rows; carried %d, not Ex %d, not Ex and not worn %d.')
            :format(count, #all, #noex, #sell));
    end
    if (#sell == count) then return sell; end
    if (#noex == count) then return noex; end
    if (#all == count) then return all; end
    return nil;
end

local function rows_for(id, count)
    if (SHOP[id]) then
        if (#shop == count) then return shop, 'Shop'; end
        local okb, b = pcall(bazaar_rows, count);
        if (okb and b ~= nil) then return b, 'Bazaar'; end
        return nil, #shop;
    end
    if (id == 'bank    ') then
        local okb, b = pcall(U.game_window_row, 'storage2');
        local c = okb and b and BANK[b] or nil;
        local inv = AshitaCore:GetMemoryManager():GetInventory();
        if (c == nil or inv == nil) then return nil, 0; end
        local r = bag_rows(inv, c);
        if (#r == count) then return r, BANK_NAME[b]; end
        return nil, #r;
    end
    local now = os.clock();
    if (cache.count == count and now - cache.t < 0.25) then return cache.rows, cache.title; end   -- (bags: 4 reads a second)
    local inv = AshitaCore:GetMemoryManager():GetInventory();
    if (inv == nil) then return nil, 0; end
    local first, rows, title, bag = nil, nil, nil, nil;
    for _, b in ipairs(BAGS) do
        local r = bag_rows(inv, b);
        if (first == nil) then first = #r; end
        if (#r == count) then rows, title, bag = r, BAG_NAME[b], b; break; end
    end
    cache.count, cache.t, cache.rows, cache.title, cache.bag = count, now, rows, rows and title or first or 0, bag;
    return cache.rows, cache.title;
end

local function give_back(id)
    if (hidden[id]) then
        pcall(U.game_windows_vis, { [id] = true }, 1);
        pcall(U.game_windows_cursor, { [id] = true }, 1);
        hidden[id] = nil;
    end
end

local function gil()
    local g = 0;
    pcall(function () g = AshitaCore:GetMemoryManager():GetInventory():GetContainerItem(0, 0).Count or 0; end);   -- slot 0 holds gil
    local t = tostring(g);
    while true do local n; t, n = t:gsub('^(%d+)(%d%d%d)', '%1,%2'); if (n == 0) then break; end end
    return t;
end

-- The game's item description box, while meeb Inventory shows the lit item's own (dev 12-17 shot: "Flask of
-- panacea" above the chat log). Its id is taken from the shop probe (iteminfo: the item's description there); not
-- probed in Items.
local INV_HIDE = { ['iteminfo'] = true };
local inv_extra = false;
local function inv_extras(on)
    if (on) then pcall(U.game_windows_vis, INV_HIDE, 0);
    elseif (inv_extra) then pcall(U.game_windows_vis, INV_HIDE, 1); end
    inv_extra = on;
end

-- The game's own row order for the item list. Dev 12-17: meeb's rows (bag slot order) weren't the game's (meeb lit
-- Lustreless Hide, slot 1, while the game's row was Flask of panacea), so the game shows the bag in an order of its
-- own. Where it keeps that order isn't documented (sruon/Ashita4-MenuManager YkWndList covers only the scroll fields),
-- so it is looked for: a run of exactly the list's count of distinct values, each an occupied slot of the bag, as
-- 1-, 2- or 4-byte numbers, in the list's class instance (+0x2C to +0x400) or behind a pointer in its first 0x100
-- bytes. Only readable memory is read (kernel32 VirtualQuery: committed, not guard / no-access). Found or not is said
-- once in chat; when found, meeb's rows follow it, and the lit-row check below still guards it.
local ffi = require('ffi');
pcall(ffi.cdef, [[
typedef struct { void* BaseAddress; void* AllocationBase; uint32_t AllocationProtect; size_t RegionSize;
    uint32_t State; uint32_t Protect; uint32_t Type; } meebui_mbi_t;
size_t VirtualQuery(const void* lpAddress, meebui_mbi_t* lpBuffer, size_t dwLength);
]]);
local MBI = nil;
local function readable(a, n)
    if (a == nil or a < 0x10000 or a > 0x7FFF0000) then return false; end
    local ok, r = pcall(function ()
        MBI = MBI or ffi.new('meebui_mbi_t[1]');
        if (ffi.C.VirtualQuery(ffi.cast('const void*', a), MBI, ffi.sizeof('meebui_mbi_t')) == 0) then return false; end
        local m = MBI[0];
        local base, size = tonumber(ffi.cast('uint32_t', m.BaseAddress)), tonumber(m.RegionSize);
        return m.State == 0x1000 and bit.band(m.Protect, 0x101) == 0 and bit.band(m.Protect, 0xEE) ~= 0
            and a + n <= base + size;
    end);
    return ok and r == true;
end
local function run_at(a, stride, n, occ)
    local seen, order = {}, {};
    local p8 = ffi.cast('uint8_t*', a);
    for k = 0, n - 1 do
        local o, v = k * stride, 0;
        if (stride == 1) then v = p8[o];
        elseif (stride == 2) then v = p8[o] + p8[o + 1] * 256;
        else v = p8[o] + p8[o + 1] * 256 + p8[o + 2] * 65536 + p8[o + 3] * 16777216; end
        if (not occ[v] or seen[v]) then return nil; end
        seen[v] = true;
        order[k + 1] = v;
    end
    return order;
end
local function scan(a, len, n, occ)
    if (len < n or not readable(a, len)) then return nil; end
    for _, st in ipairs({ 1, 2, 4 }) do
        for off = 0, len - n * st, st do
            local o = run_at(a + off, st, n, occ);
            if (o ~= nil) then return o, a + off, st; end
        end
    end
    return nil;
end
local ord = { at = nil, st = nil, t = -10, said = {} };
local function game_order(id, bag, n)
    local inv = AshitaCore:GetMemoryManager():GetInventory();
    local occ = {};
    for i = 1, (inv:GetContainerCountMax(bag) or 0) do
        local it = inv:GetContainerItem(bag, i);
        if (it ~= nil and it.Id ~= 0 and it.Id ~= 65535) then occ[i] = true; end
    end
    if (ord.at ~= nil and readable(ord.at, n * ord.st)) then   -- where it was last time
        local o = run_at(ord.at, ord.st, n, occ);
        if (o ~= nil) then return o; end
    end
    local now = os.clock();
    if (now - ord.t < 1 or ord.miss == n) then return nil; end   -- a search at most once a second; not again for a count that missed
    ord.t = now;
    local win = U.game_window_addr(id);
    local mp = (win ~= nil and readable(win + 0x0C, 4)) and ashita.memory.read_uint32(win + 0x0C) or nil;
    if (mp == nil) then return nil; end
    local o, at, st = scan(mp + 0x2C, 0x400 - 0x2C, n, occ);
    local where = o and ('+0x%X'):format(at - mp) or nil;
    if (o == nil and readable(mp, 0x100)) then
        for q = 0, 0xFC, 4 do
            local p = ashita.memory.read_uint32(mp + q);
            if (p ~= mp and p ~= win) then
                o, at, st = scan(p, math.max(n * 4, 0x200), n, occ);
                if (o ~= nil) then where = ('[+0x%X]+0x%X'):format(q, at - p); break; end
            end
        end
    end
    ord.at, ord.st, ord.miss = at, st, (o == nil) and n or nil;
    local k = o and ('y' .. where .. ':' .. st) or 'n';
    if (not ord.said[k]) then
        ord.said[k] = true;
        print(o and ('[MeebUI] meeb Items: found the game\'s row order (%s, %d-byte); meeb\'s rows follow it.'):format(where, st)
            or '[MeebUI] meeb Items: the game\'s row order wasn\'t found; meeb\'s rows stay in bag slot order.');
    end
    return o;
end
local function ordered_rows(id, bag, rows)
    local ok, o = pcall(game_order, id, bag, #rows);
    if (not ok or o == nil) then return rows; end
    local inv = AshitaCore:GetMemoryManager():GetInventory();
    local r = {};
    for i, slot in ipairs(o) do
        local it = inv:GetContainerItem(bag, slot);
        r[i] = { id = it.Id, n = it.Count or 1 };
    end
    return r;
end

-- Is meeb Inventory's lit row the game's own item? The game's selected item (Ashita IInventory GetSelectedItemId,
-- "the selected item id") against the item on meeb's lit row. Dev 12-17: meeb lit Kindred's Seal / Lustreless Hide
-- while the game's box showed Piece of void torsowear: COR / Flask of panacea. On a mismatch held 0.3 s the game's
-- window stays for the rest of that open, and both are named once in chat (Enter acts on the game's item, so meeb must
-- not show another). An id of 0 or 65535 (nothing selected) is no mismatch.
local inv_bad, inv_t, inv_told = false, nil, {};
local function item_name(i)
    local r = AshitaCore:GetResourceManager():GetItemById(i or 0);
    return (r ~= nil and r.Name ~= nil and r.Name[1]) or tostring(i);
end
local function inv_matches(rows, row)
    if (inv_bad) then return false; end
    local sel = AshitaCore:GetMemoryManager():GetInventory():GetSelectedItemId();
    if (sel == nil or sel == 0 or sel == 65535 or row == nil or rows[row] == nil or rows[row].id == sel) then
        inv_t = nil;
        return true;
    end
    local now = os.clock();
    if (inv_t == nil) then inv_t = now; end
    if (now - inv_t < 0.3) then return true; end
    inv_bad = true;
    local k = ('%d:%d'):format(sel, rows[row].id);
    if (not inv_told[k]) then
        inv_told[k] = true;
        local okx, sx = pcall(function () return AshitaCore:GetMemoryManager():GetInventory():GetSelectedItemIndex(); end);
        print(('[MeebUI] meeb Items: the game\'s item is %s (slot %s), MeebUI\'s lit row %d is %s; the game\'s window stays.')
            :format(item_name(sel), okx and tostring(sx) or '?', row, item_name(rows[row].id)));
    end
    return false;
end

local function shop_extras(on)
    if (on) then
        pcall(U.game_windows_vis, SHOP_HIDE, 0);   -- each frame: they may open after the list
        pcall(U.help_bar, 'shop', true);
    elseif (shop_extra) then
        pcall(U.game_windows_vis, SHOP_HIDE, 1);
        pcall(U.help_bar, 'shop', false);
    end
    shop_extra = on;
end

-- meeb's Buy / Sell box at meeb Shop's spot (its saved place, else the game's shop list spot, 16,48 of the frame)
local function draw_buysell(row)
    local d = imgui.GetIO().DisplaySize;
    local ex, ey = tonumber(cfg.shopl_x), tonumber(cfg.shopl_y);
    if (ex == nil or ey == nil) then
        local rw, rh = U.game_ref();
        if (rw == nil or rw <= 0 or rh == nil or rh <= 0) then rw, rh = d.x, d.y; end
        ex, ey = math.floor(16 * d.x / rw), math.floor(48 * d.y / rh);
    end
    imgui.SetNextWindowPos({ ex, ey }, ImGuiCond_Always);
    local fp = theme.font_push((tonumber(cfg.items_fs) or 100) / 100);
    if (imgui.Begin('##meebui_shopmain', P_OPEN, FLAGS)) then
        local wx, wy = imgui.GetWindowPos();
        local ww, wh = imgui.GetWindowSize();
        theme.plate(imgui.GetWindowDrawList(), wx, wy, wx + ww, wy + wh, ML.bg(), 'cmd');
        ML.title(('Shop   %s gil'):format(gil()));
        local w = theme.px(160);
        for n, nm in ipairs({ 'Buy', 'Sell' }) do
            imgui.Selectable(((row == n) and '> ' or '') .. nm .. '##shopmain' .. n, row == n, 0, { w, 0 });
        end
    end
    imgui.End();
    theme.font_pop(fp);
end

local function draw(id, rows, title, row, rect)
    local d = imgui.GetIO().DisplaySize;
    local key = SHOP[id] and 'shopl' or ((id == 'bank    ') and 'bankl' or 'items');
    local ex, ey = tonumber(cfg[key .. '_x']), tonumber(cfg[key .. '_y']);
    if (ex == nil or ey == nil) then ex, ey = math.floor(rect[1] * d.x), math.floor(rect[2] * d.y); end
    local w = theme.px(280);
    imgui.SetNextWindowPos({ ex, ey }, ImGuiCond_Always);
    snap.raise(key);
    snap.pre(key, true);
    local fp = theme.font_push((tonumber(cfg.items_fs) or 100) / 100);
    if (imgui.Begin('##meebui_' .. key, P_OPEN, FLAGS)) then
        snap.post(key, snap.all);
        snap.grab(key);
        local wx, wy = imgui.GetWindowPos();
        if (snap.dragging(key)) then
            if (wx ~= cfg[key .. '_x'] or wy ~= cfg[key .. '_y']) then cfg[key .. '_x'], cfg[key .. '_y'], moved = wx, wy, true; end
        elseif (moved) then
            moved = false;
            pcall(settings.save, 'bar');
        end
        local ww, wh = imgui.GetWindowSize();
        theme.plate(imgui.GetWindowDrawList(), wx, wy, wx + ww, wy + wh, ML.bg(), 'cmd');   -- meeb Commands' look
        if (SHOP[id] and title == 'Shop') then ML.title(('%s  (%d)   %s gil'):format(title, #rows, gil()));
        else ML.title(('%s  (%d)'):format(title, #rows)); end
        imgui.BeginChild('##gitems_list_' .. key, { w, theme.px(260) }, BORDER);
        local lit = nil;
        for n, e in ipairs(rows) do
            local nm, res = iname(e.id);
            local right = (e.bz and ((e.price or 0) > 0 and (tostring(e.price) .. 'g') or ''))
                or SHOP[id] and (tostring(e.price) .. 'g') or ((e.n or 1) > 1 and ('x' .. e.n) or '');
            local on = (row == n);
            if (on) then lit = res; end
            -- a click picks the row in the game's Items window, as Enter on it (ui.lua game_pick: rows on the page
            -- showing only); a shop's rows don't: buying stays on the game's own keys
            local iw = ML.icon(nil, res);
            if (imgui.Selectable(((on) and '> ' or '') .. nm .. '##gitem_' .. n, on, 0, { w - theme.px(60) - iw, 0 })
                and not snap.all and not SHOP[id]) then
                pcall(U.game_pick, id, n);
            end
            -- right click: the same menu as meeb Commands' items (use on me / target, description, meeb Bags)
            if (not SHOP[id] and id ~= 'bank    ' and res ~= nil) then
                local cm = package.loaded['modules/cmdmenu'];
                if (cm ~= nil and cm.item_menu ~= nil) then
                    pcall(cm.item_menu, { name = nm, n = e.n, res = res }, 'it' .. n);
                end
            end
            if (on and row ~= last_row[key]) then imgui.SetScrollHereY(0.5); end
            if (right ~= '') then imgui.SameLine(w - theme.px(56)); imgui.TextDisabled(right); end
        end
        last_row[key] = row;
        imgui.EndChild();
        if (lit ~= nil) then
            local okd, ew = pcall(require, 'modules/equipwin');
            local t = (okd and type(ew.desc) == 'function') and ew.desc(lit) or '';
            imgui.PushTextWrapPos(imgui.GetCursorPosX() + w);
            imgui.TextColored(GOLD, (lit.Name and lit.Name[1]) or '');
            if (t ~= '') then imgui.Text(t); end
            imgui.PopTextWrapPos();
        end
    end
    imgui.End();
    theme.font_pop(fp);
end

local function main_back()
    if (main_hidden) then
        pcall(U.game_windows_vis, SHOPMAIN, 1);
        pcall(U.game_windows_cursor, SHOPMAIN, 1);
        main_hidden = false;
    end
end

local render_lists;
function M.render()
    if (cfg == nil) then return; end
    if (cfg.items_replace ~= true) then
        for id in pairs(hidden) do give_back(id); end
        shop_extras(false);
        inv_extras(false);
        main_back();
        return;
    end
    render_lists();
    shop_extras(hidden['shop    '] == true);
    inv_extras(hidden['inventor'] == true);
    -- the Buy / Sell box: meeb while the game's is open; hidden, not drawn, while meeb Shop's list is up
    local okm, nm = pcall(U.game_windows, SHOPMAIN, out, false, true);
    if (okm and (nm or 0) > 0) then
        pcall(U.game_windows_vis, SHOPMAIN, 0);
        pcall(U.game_windows_cursor, SHOPMAIN, 0);
        main_hidden = true;
        if (not hidden['shop    ']) then
            local okr, row = pcall(U.game_window_row, 'shopmain');
            draw_buysell(okr and row or nil);
        end
    else
        main_back();
    end
end

render_lists = function ()
    -- the Equipment menu opens the item list too (modules/equipwin.lua hides it): not ours then
    local oke, ne = pcall(U.game_windows, EQUIP, out, false, true);
    local equip = oke and ne > 0;
    for _, id in ipairs(IDS) do
        local ok, n = false, 0;
        if (not (equip and id == 'inventor')) then ok, n = pcall(U.game_windows, { [id] = true }, out, false, true); end   -- true: still open while hidden
        local okl, page, top, count = pcall(U.game_window_list, id);
        if (ok and n > 0 and okl and page ~= nil) then
            local rows, title = nil, 0;
            -- an empty list is no bag of ours: Synthesis' crystal list with no crystals matched an empty Wardrobe 8
            -- and hid the game's list (dev 12-17 on 1477)
            if ((count or 0) > 0) then rows, title = rows_for(id, count); end
            if (rows == nil and (count or 0) == 0) then
                give_back(id);
            elseif (rows == nil) then
                give_back(id);
                local k = ('%s:%d:%d'):format(id, count, title or 0);
                -- the shop window with no matching merchant list is Bazaar > Set Prices (the game fills it with your
                -- own items, no 0x03C; dev 12-17 on 1497 "... 30 rows, MeebUI found 0"): left to the game, no chat line
                if (SHOP[id]) then told[k] = true; end
                if (not told[k]) then
                    told[k] = true;
                    print(('[MeebUI] meeb Items: the game\'s %s list has %d rows, MeebUI found %d; the game\'s window stays.')
                        :format(id:gsub('%s+$', ''), count, title or 0));
                end
            else
                local okr, row = pcall(U.game_window_row, id);
                row = okr and row or nil;
                local okm, same = true, true;
                if (id == 'inventor' and cache.bag ~= nil and rows == cache.rows) then rows = ordered_rows(id, cache.bag, rows); end
                if (id == 'inventor') then okm, same = pcall(inv_matches, rows, row); end
                if (okm and not same) then
                    give_back(id);
                else
                    pcall(U.game_windows_vis, { [id] = true }, 0);
                    pcall(U.game_windows_cursor, { [id] = true }, 0);
                    hidden[id] = true;
                    draw(id, rows, title, row, { out[2], out[3] });   -- (a bag's list and Inventory both show)
                end
            end
        else
            give_back(id);
            if (id == 'inventor') then inv_bad, inv_t = false, nil; end   -- closed: the next open checks again
        end
    end
end

-- 0x03C: a shop's items (XiPackets GP_SERV_SHOP_LIST); a new list when its offset is 0
function M.packet_in(e)
    if (e.id ~= 0x03C) then return; end
    local d = e.data;   -- each e.data read copies the packet: once
    if (d == nil or #d < 8) then return; end
    local base = struct.unpack('H', d, 0x04 + 1);
    if (base == 0) then for k in pairs(shop) do shop[k] = nil; end end
    local n = 0;
    while (0x08 + (n + 1) * 12 <= #d) do
        local o = 0x08 + n * 12;
        local price, item = struct.unpack('I', d, o + 1), struct.unpack('H', d, o + 4 + 1);
        if (item ~= 0) then shop[base + n + 1] = { id = item, price = price }; end
        n = n + 1;
    end
end

-- Unload or switched off: the game's windows show again.
function M.restore() for id in pairs(hidden) do give_back(id); end shop_extras(false); inv_extras(false); main_back(); end

function M.set_cfg(t) cfg = t; end

function M.command(arg)
    if (cfg == nil) then return nil; end
    if (arg == 'reset') then
        cfg.items_x, cfg.items_y, cfg.shopl_x, cfg.shopl_y, cfg.bankl_x, cfg.bankl_y = nil, nil, nil, nil, nil, nil;
        pcall(snap.detach, 'items'); pcall(snap.detach, 'shopl');
        pcall(settings.save, 'bar');
        return 'meeb Items: back where the game\'s windows open.';
    end
    cfg.items_replace = (cfg.items_replace ~= true);
    pcall(settings.save, 'bar');
    return 'meeb Items ' .. (cfg.items_replace and 'on: it takes the place of the game\'s item and shop lists.' or 'off.');
end

return M;
