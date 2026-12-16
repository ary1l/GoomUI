--[[
* MeebUI: meeb Bags, a read-only list of what is in each bag (/meebui bag). Its own window, opened and closed by
* command; the game's item window is left alone (its id isn't read in game yet). Pick a bag, or All to find which bag
* holds something; a click on an item shows its description. Nothing is sent.
*
* Sources:
*   bags .......... container indexes 0 - 17 and names: atom0s XiPackets world/server/0x001C (GP_SERV_COMMAND_ITEM_MAX).
*   items ......... Ashita IInventory:GetContainerCountMax / GetContainerItem (Id, Count), as modules/hbui.lua reads
*                   them (slots from 1; slot 0 is hidden and holds gil: XiPackets 0x001C; the space shown is the
*                   raw max, because the game's own window read 78/80 where max - 1 read 78/79, 12-14/12-15); names and descriptions from
*                   IResourceManager:GetItemById (Name[1], Description[1]); icons: modules/hotbar.lua action_icon
*                   'item' (the item's own bitmap from the resource, as the hotbar and meeb equipment draw it).
--]]

require('common');
local imgui = require('imgui');
local bit   = require('bit');
local settings = require('settings');
local theme = require('modules/theme');
local snap  = require('modules/snap');

local M = { open = false };

local BAGS = { 0, 3, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 1, 9, 2, 4, 17 };
local BAG_NAME = { [0] = 'Inventory', [1] = 'Mog Safe', [2] = 'Storage', [3] = 'Temporary', [4] = 'Locker',
    [5] = 'Satchel', [6] = 'Sack', [7] = 'Case', [8] = 'Wardrobe', [9] = 'Mog Safe 2', [10] = 'Wardrobe 2',
    [11] = 'Wardrobe 3', [12] = 'Wardrobe 4', [13] = 'Wardrobe 5', [14] = 'Wardrobe 6', [15] = 'Wardrobe 7',
    [16] = 'Wardrobe 8', [17] = 'Recycle Bin' };

local cfg = nil;
local moved = false;
local filter = { '' };
local bag = 0;               -- the bag shown, or -1 for All
local by_slot = false;      -- sort: false = by name, true = as the bag holds them
local pick = nil;            -- the item clicked (its id): its description shows
local data = { t = -10, items = {}, max = {} };   -- items[bag] = { { id, name, low, count }, ... }
local P_OPEN = { true };

local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground,
    ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoSavedSettings);
local PANEL_BG = theme.u32(14, 12, 6, 200);
local DL = theme.DL;
local V1, V2, UV0, UV1 = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 1, 1 };
local ALIGN = ImGuiStyleVar_SelectableTextAlign;   -- name beside the icon, middle of the row (nil: binding lacks it)

local function need(name) local ok, m = pcall(require, name); return ok and m or nil; end
local BORDER = ((ashita.interface_version or 0) >= 4.3) and ImGuiChildFlags_Borders or true;

local mm = AshitaCore:GetMemoryManager();
local rm = AshitaCore:GetResourceManager();

-- every bag, read again each second while shown (items come and go)
local function read()
    local now = os.clock();
    if (now - data.t < 1) then return; end
    data.t = now;
    local inv = mm:GetInventory();
    for _, b in ipairs(BAGS) do
        local list = data.items[b] or {};
        for i = #list, 1, -1 do list[i] = nil; end
        local max = inv and inv:GetContainerCountMax(b) or 0;
        data.max[b] = max;
        for s = 1, max do
            local it = inv:GetContainerItem(b, s);
            if (it ~= nil and it.Id ~= 0 and it.Id ~= 65535) then
                local res = rm:GetItemById(it.Id);
                local nm = res and res.Name and res.Name[1];
                if (nm == nil or nm == '' or nm == '.') then nm = ('item %d'):format(it.Id); end
                list[#list + 1] = { id = it.Id, name = nm, low = nm:lower(), count = it.Count or 1, bag = b, res = res,
                    slot = s };
            end
        end
        if (by_slot) then table.sort(list, function (a, c) return a.slot < c.slot; end);
        else table.sort(list, function (a, c) return a.low < c.low; end); end
        data.items[b] = list;
    end
end

local function bag_label(b)
    if (b == -1) then return 'All bags'; end
    local max = data.max[b] or 0;   -- the game shows the raw max (78/80 in aryl's screenshots), not max - 1
    if (max > 1) then return ('%s  %d/%d'):format(BAG_NAME[b] or tostring(b), #(data.items[b] or {}), max); end
    return ('%s  (%d)'):format(BAG_NAME[b] or tostring(b), #(data.items[b] or {}));
end

local function rows(w)
    local q = filter[1]:lower();
    local n = 0;
    local hb = need('modules/hotbar');
    local sz = theme.px(24);
    local dl = imgui.GetWindowDrawList();
    if (ALIGN ~= nil) then imgui.PushStyleVar(ALIGN, { 0, 0.5 }); end
    local function one(e, show_bag)
        if (q ~= '' and e.low:find(q, 1, true) == nil) then return; end
        n = n + 1;
        local x, y = imgui.GetCursorScreenPos();
        -- only rows in view load their icon (All bags can be hundreds: no stall on opening)
        local vis = (imgui.IsRectVisible == nil) or imgui.IsRectVisible({ sz, sz });
        if (vis and hb ~= nil and hb.action_icon ~= nil and e.res ~= nil) then
            local ok, ic = pcall(hb.action_icon, 'item', e.res);
            if (ok and ic ~= nil and ic.ptr ~= nil) then
                V1[1], V1[2], V2[1], V2[2] = x, y, x + sz, y + sz;
                DL.AddImage(dl, ic.ptr, V1, V2, UV0, UV1, 0xFFFFFFFF);
            end
        end
        imgui.Dummy({ sz, sz });
        imgui.SameLine();
        local label = e.name .. ((e.count or 1) > 1 and (' x' .. e.count) or '')
            .. (show_bag and ('   ' .. (BAG_NAME[e.bag] or '')) or '');
        if (imgui.Selectable(label .. '##gbag_' .. n, pick == e.id, 0, { w - sz - theme.px(24), sz }) and not snap.all) then
            pick = (pick == e.id) and nil or e.id;
        end
    end
    if (bag == -1) then
        for _, b in ipairs(BAGS) do for _, e in ipairs(data.items[b] or {}) do one(e, true); end end
    else
        for _, e in ipairs(data.items[bag] or {}) do one(e, false); end
    end
    if (ALIGN ~= nil) then imgui.PopStyleVar(1); end
    if (n == 0) then imgui.TextDisabled('Nothing here.'); end
end

local function draw()
    read();
    local d = imgui.GetIO().DisplaySize;
    local ex, ey = tonumber(cfg.bag_x), tonumber(cfg.bag_y);
    if (ex == nil or ey == nil) then ex, ey = math.floor(d.x * 0.30), math.floor(d.y * 0.20); end
    local w = theme.px(320);
    imgui.SetNextWindowPos({ ex, ey }, ImGuiCond_Always);
    snap.raise('bag');
    snap.pre('bag', true);
    local fp = theme.font_push((tonumber(cfg.bag_fs) or 100) / 100);
    if (imgui.Begin('##meebui_bag', P_OPEN, FLAGS)) then
        snap.post('bag', snap.all);
        snap.grab('bag');
        local wx, wy = imgui.GetWindowPos();
        if (snap.dragging('bag')) then
            if (wx ~= cfg.bag_x or wy ~= cfg.bag_y) then cfg.bag_x, cfg.bag_y, moved = wx, wy, true; end
        elseif (moved) then
            moved = false;
            pcall(settings.save, 'bar');
        end
        local ww, wh = imgui.GetWindowSize();
        theme.plate(imgui.GetWindowDrawList(), wx, wy, wx + ww, wy + wh, PANEL_BG, 'cmd');   -- meeb Commands' look
        imgui.TextColored({ 0.85, 0.75, 0.45, 1 }, 'Bags');
        imgui.SetNextItemWidth(w);
        if (imgui.BeginCombo('##gbag_pick', bag_label(bag))) then
            if (imgui.Selectable('All bags##gbag_all', bag == -1)) then bag = -1; end
            for _, b in ipairs(BAGS) do
                if ((data.max[b] or 0) > 1 and imgui.Selectable(bag_label(b) .. '##gbag_b' .. b, bag == b)) then bag = b; end
            end
            imgui.EndCombo();
        end
        imgui.SetNextItemWidth(w);
        imgui.InputTextWithHint('##gbag_find', 'Find...', filter, 64);
        if (imgui.SmallButton((by_slot and 'Sort: bag order' or 'Sort: name') .. '##gbag_sort')) then
            by_slot, data.t = not by_slot, -10;
        end
        imgui.BeginChild('##gbag_list', { w, theme.px(300) }, BORDER);
        rows(w);
        imgui.EndChild();
        if (pick ~= nil) then
            local res = rm:GetItemById(pick);
            local s = res and res.Description and res.Description[1];
            imgui.PushTextWrapPos(imgui.GetCursorPosX() + w);
            imgui.Text((s ~= nil and s ~= '') and s or '(no description)');
            imgui.PopTextWrapPos();
        end
        if (imgui.SmallButton('Close##gbag_close')) then M.open = false; end
    end
    imgui.End();
    theme.font_pop(fp);
end

function M.render()
    if (cfg == nil or not M.open) then return; end
    draw();
end

function M.set_cfg(t) cfg = t; end

function M.command(arg)
    if (cfg == nil) then return nil; end
    if (arg == 'reset') then
        cfg.bag_x, cfg.bag_y = nil, nil;
        pcall(snap.detach, 'bag');
        pcall(settings.save, 'bar');
        return 'meeb Bags: back to its first place.';
    end
    M.open = not M.open;
    data.t = -10;
    return nil;
end

return M;
