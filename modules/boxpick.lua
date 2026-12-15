--[[
* MeebUI: which other characters a copy goes to (Settings > All characters, Hotbars > Copy hotbar layout).
* The character folders in config/addons/meebui/ (<Name>_<id>) but this one's, each ticked unless unticked this
* session; one pick shared by both copies.
--]]

local imgui    = require('imgui');
local settings = require('settings');

local M = {};

local list, read_at = {}, -100;
local tick = {};   -- folder -> { bool } (imgui checkbox buffer); new folders start ticked
local lbl = {};    -- id -> folder -> { checkbox label, width }: made once

-- this character's folder and the folder that holds them all ('...\meebui\'), nil when logged out
function M.where()
    local root, src = settings.settings_path():match('^(.*\\)([^\\]+)\\$');
    if (root == nil or src == nil or not src:match('^%a+_%d+$')) then return nil, nil; end
    return root, src;
end

-- the other characters' folders, sorted (read again after 5 s)
function M.list()
    local now = os.clock();
    if (now - read_at > 5) then
        read_at = now;
        list = {};
        local root, src = M.where();
        if (root ~= nil) then
            for _, dir in ipairs(ashita.fs.get_directory(root) or {}) do
                if (dir ~= src and dir:match('^%a+_%d+$')) then list[#list + 1] = dir; end
            end
            table.sort(list);
        end
    end
    return list;
end

local function buf(dir)
    local b = tick[dir];
    if (b == nil) then b = { true }; tick[dir] = b; end
    return b;
end

-- set of ticked folders (folder -> true) and how many
function M.targets()
    local t, n = {}, 0;
    for _, dir in ipairs(M.list()) do
        if (buf(dir)[1]) then t[dir] = true; n = n + 1; end
    end
    return t, n;
end

-- checkboxes, one per character (name only), wrapped to the width; All / None. Returns the ticked count.
function M.draw(id)
    local l = M.list();
    if (#l == 0) then
        imgui.PushTextWrapPos(0);
        imgui.TextDisabled('No other characters yet (each gets a folder when it loads MeebUI).');
        imgui.PopTextWrapPos();
        return 0;
    end
    if (imgui.SmallButton('All##bp_all_' .. id)) then for _, d in ipairs(l) do buf(d)[1] = true; end end
    imgui.SameLine();
    if (imgui.SmallButton('None##bp_none_' .. id)) then for _, d in ipairs(l) do buf(d)[1] = false; end end
    local avail = imgui.GetContentRegionAvail();
    local used, n = 0, 0;
    local sp = imgui.GetFontSize() * 2.2;   -- box and gaps
    local L = lbl[id];
    if (L == nil) then L = {}; lbl[id] = L; end
    for k, dir in ipairs(l) do
        local c = L[dir];
        if (c == nil) then
            local name = dir:match('^(%a+)_') or dir;
            c = { name .. '##bp_' .. id .. dir, imgui.CalcTextSize(name) or 0 };
            L[dir] = c;
        end
        local w = c[2] + sp;
        if (k > 1 and used + w <= avail) then imgui.SameLine(); else used = 0; end
        used = used + w;
        local b = buf(dir);
        imgui.Checkbox(c[1], b);
        if (imgui.IsItemHovered()) then imgui.SetTooltip(dir); end
        if (b[1]) then n = n + 1; end
    end
    return n;
end

return M;
