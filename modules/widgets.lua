--[[
* goomui: settings window look + small widgets shared by gui.lua, party.lua and aaev.lua.
* Colours follow the colour preset: accent = the preset's MP colour (theme.P.mp).
* Only calls that exist in both Ashita ImGui builds (main and 4.3): constants are looked up by name and skipped
* when missing, BeginChild is called without flags (its 3rd argument differs between the builds).
--]]

require('common');
local imgui = require('imgui');
local theme = require('modules/theme');

local W = { };

local function mix(a, b, t, alpha)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, alpha or 1.0 };
end

local WHITE = { 1.0, 1.0, 1.0 };
local BTN   = { 0.17, 0.19, 0.23 };
local FRAME = { 0.13, 0.14, 0.17 };
local DARK  = { 0.08, 0.09, 0.11 };

local cache_key, C = nil, nil;

-- Window colours for the current preset (rebuilt when the preset changes).
local function colours()
    local key = theme.current or theme.DEFAULT;
    if (key == cache_key and C ~= nil) then return C; end
    local p = theme.P.mp;
    local a = { p[1] / 255, p[2] / 255, p[3] / 255 };
    C = {
        accent      = { a[1], a[2], a[3], 1.0 },
        head        = mix(a, WHITE, 0.45),
        choice      = mix(BTN, a, 0.75),
        choice_hov  = mix(BTN, a, 0.90),
        nav_bg      = { 0.05, 0.06, 0.07, 0.55 },
        list = {
            { 'ImGuiCol_WindowBg',             { 0.07, 0.08, 0.10, 0.97 } },
            { 'ImGuiCol_PopupBg',              { 0.09, 0.10, 0.12, 0.98 } },
            { 'ImGuiCol_Border',               { 0.24, 0.26, 0.30, 0.60 } },
            { 'ImGuiCol_FrameBg',              { FRAME[1], FRAME[2], FRAME[3], 1.0 } },
            { 'ImGuiCol_FrameBgHovered',       mix(FRAME, a, 0.25) },
            { 'ImGuiCol_FrameBgActive',        mix(FRAME, a, 0.40) },
            { 'ImGuiCol_TitleBg',              { DARK[1], DARK[2], DARK[3], 1.0 } },
            { 'ImGuiCol_TitleBgActive',        mix(DARK, a, 0.45) },
            { 'ImGuiCol_TitleBgCollapsed',     { DARK[1], DARK[2], DARK[3], 1.0 } },
            { 'ImGuiCol_ScrollbarBg',          { 0.0, 0.0, 0.0, 0.20 } },
            { 'ImGuiCol_ScrollbarGrab',        { 0.25, 0.27, 0.31, 1.0 } },
            { 'ImGuiCol_ScrollbarGrabHovered', mix(BTN, a, 0.50) },
            { 'ImGuiCol_ScrollbarGrabActive',  { a[1], a[2], a[3], 1.0 } },
            { 'ImGuiCol_CheckMark',            mix(a, WHITE, 0.25) },
            { 'ImGuiCol_SliderGrab',           { a[1], a[2], a[3], 1.0 } },
            { 'ImGuiCol_SliderGrabActive',     mix(a, WHITE, 0.30) },
            { 'ImGuiCol_Button',               { BTN[1], BTN[2], BTN[3], 1.0 } },
            { 'ImGuiCol_ButtonHovered',        mix(BTN, a, 0.45) },
            { 'ImGuiCol_ButtonActive',         mix(BTN, a, 0.70) },
            { 'ImGuiCol_Header',               mix(BTN, a, 0.60) },
            { 'ImGuiCol_HeaderHovered',        mix(BTN, a, 0.35) },
            { 'ImGuiCol_HeaderActive',         mix(BTN, a, 0.75) },
            { 'ImGuiCol_Separator',            { 0.24, 0.26, 0.30, 1.0 } },
            { 'ImGuiCol_ResizeGrip',           mix(BTN, a, 0.30, 0.50) },
            { 'ImGuiCol_ResizeGripHovered',    mix(BTN, a, 0.60, 0.80) },
            { 'ImGuiCol_ResizeGripActive',     { a[1], a[2], a[3], 1.0 } },
            { 'ImGuiCol_TextDisabled',         { 0.56, 0.59, 0.65, 1.0 } },
        },
    };
    cache_key = key;
    return C;
end

local WBG, WBD = { 0, 0, 0, 0.94 }, { 0, 0, 0, 1 };   -- Settings windows' own colour / border (reused)
local VARS = { { 'ImGuiStyleVar_WindowRounding', 5.0 }, { 'ImGuiStyleVar_FrameRounding', 3.0 },
    { 'ImGuiStyleVar_GrabRounding', 3.0 } };

-- Push the window style; returns the counts for W.style_pop.
function W.style_push()
    local nc, nv = 0, 0;
    for _, e in ipairs(colours().list) do
        local idx = rawget(_G, e[1]);
        if (idx ~= nil) then imgui.PushStyleColor(idx, e[2]); nc = nc + 1; end
    end
    for _, e in ipairs(VARS) do
        local idx = rawget(_G, e[1]);
        if (idx ~= nil) then imgui.PushStyleVar(idx, e[2]); nv = nv + 1; end
    end
    -- Look > Panels > Apply to > Settings windows: the panels' own colour, border and rounding on these windows too
    -- (the colour nearly solid, as ImGui's own window: text stays readable)
    if (theme.panel_fx.gui) then
        local bg, bd = theme.panel_bg_f, theme.panel_border_f;
        if (bg ~= nil) then
            WBG[1], WBG[2], WBG[3] = bg[1], bg[2], bg[3];
            imgui.PushStyleColor(ImGuiCol_WindowBg, WBG); imgui.PushStyleColor(ImGuiCol_PopupBg, WBG); nc = nc + 2;
        end
        if (bd ~= nil) then
            WBD[1], WBD[2], WBD[3] = bd[1], bd[2], bd[3];
            imgui.PushStyleColor(ImGuiCol_Border, WBD); nc = nc + 1;
            imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, theme.panel_border_w); nv = nv + 1;
        end
        imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, theme.panel_round); nv = nv + 1;
    end
    return nc, nv;
end

function W.style_pop(nc, nv)
    if (nv > 0) then imgui.PopStyleVar(nv); end
    if (nc > 0) then imgui.PopStyleColor(nc); end
end

function W.accent() return colours().accent; end
function W.nav_bg() return colours().nav_bg; end

-- Section title: accent text (optional '(?)' tip) over a separator, a little space above.
-- settings search: the section to scroll to on its page (once) and to light up for 1.5 s
local jump = { title = nil, till = 0 };
function W.jump(title) jump.title, jump.till = title, os.clock() + 1.5; end

function W.section(title, tip)
    imgui.Dummy({ 0, imgui.GetFontSize() * 0.35 });
    local lit = (jump.title == title) and (os.clock() < jump.till);
    imgui.TextColored(lit and colours().accent or colours().head, title);
    if (lit and jump.till - os.clock() > 1.4) then imgui.SetScrollHereY(0.1); end
    if (tip ~= nil) then W.tip(tip); end
    imgui.Separator();
end

-- 'Advanced' fold for options rarely changed: if (W.advanced(id)) then ... W.advanced_end(); end.
-- Opens on its own while a search jump is live (the option looked for may be inside).
function W.advanced(id)
    if (os.clock() < jump.till and imgui.SetNextItemOpen ~= nil) then imgui.SetNextItemOpen(true); end
    return imgui.TreeNode('Advanced##adv_' .. id);
end
function W.advanced_end() imgui.TreePop(); end

-- Wrapped tooltip while the last item is hovered (no marker).
function W.hover(text)
    if (imgui.IsItemHovered()) then
        imgui.BeginTooltip();
        imgui.PushTextWrapPos(imgui.GetFontSize() * 28);
        imgui.Text(text);
        imgui.PopTextWrapPos();
        imgui.EndTooltip();
    end
end

-- '(?)' after the last item, text in a wrapped tooltip.
function W.tip(text)
    imgui.SameLine();
    imgui.TextDisabled('(?)');
    W.hover(text);
end

-- Commit an edit on release where the binding has IsItemDeactivatedAfterEdit, else on every change.
function W.released(changed)
    if (imgui.IsItemDeactivatedAfterEdit ~= nil) then return imgui.IsItemDeactivatedAfterEdit(); end
    return changed;
end

-- After a slider (call it right after): right-click it for a box to type the exact value (Enter or Set) and, when
-- def is given, Default. Ctrl+click types in place (imgui's own). A short hover says so. Returns the value to set
-- (clamped, whole when is_int), or nil.
local SM = { open = nil, focus = false, buf = { '' }, hov = nil, hov_t = 0 };
local function num_s(n, is_int)
    if (is_int) then return tostring(math.floor(n + 0.5)); end
    return (('%.2f'):format(n):gsub('0+$', ''):gsub('%.$', ''));
end
function W.slider_menu(id, cur, lo, hi, def, is_int)
    local pid = '##slm_' .. id;
    if (imgui.IsItemHovered()) then
        if (imgui.IsMouseClicked(1)) then
            SM.open, SM.focus, SM.buf[1] = id, true, num_s(tonumber(cur) or lo, is_int);
            imgui.OpenPopup(pid);
        elseif (not imgui.IsItemActive()) then
            if (SM.hov ~= id) then SM.hov, SM.hov_t = id, os.clock(); end
            if (os.clock() - SM.hov_t >= 0.8) then
                imgui.SetTooltip('Right-click: type a value' .. ((def ~= nil) and ' or go back to the default' or '')
                    .. '. Ctrl+click: type it here.');
            end
        end
    elseif (SM.hov == id) then
        SM.hov = nil;
    end
    if (SM.open ~= id) then return nil; end
    local out = nil;
    if (imgui.BeginPopup(pid)) then
        imgui.TextDisabled(('%s to %s'):format(num_s(lo, is_int), num_s(hi, is_int)));
        if (SM.focus and imgui.SetKeyboardFocusHere ~= nil) then imgui.SetKeyboardFocusHere(); end
        SM.focus = false;
        imgui.PushItemWidth(imgui.GetFontSize() * 6);
        local enter = imgui.InputText('##slm_v', SM.buf, 16, ImGuiInputTextFlags_EnterReturnsTrue or 0);
        imgui.PopItemWidth();
        imgui.SameLine();
        local set = imgui.Button('Set##slm_set');
        local n = tonumber(SM.buf[1]);
        if ((set or (enter and ImGuiInputTextFlags_EnterReturnsTrue ~= nil)) and n ~= nil) then out = n; end
        if (def ~= nil and imgui.Button(('Default (%s)##slm_def'):format(num_s(def, is_int)))) then out = def; end
        if (out ~= nil) then
            if (is_int) then out = math.floor(out + 0.5); end
            out = (out < lo) and lo or ((out > hi) and hi or out);
            if (imgui.CloseCurrentPopup ~= nil) then imgui.CloseCurrentPopup(); end
            SM.open = nil;
        end
        imgui.EndPopup();
    else
        SM.open = nil;
    end
    return out;
end

-- Width of a button that fits text (plus its frame padding).
function W.button_w(text)
    return (imgui.CalcTextSize(text) or 0) + imgui.GetFontSize();
end

-- Button that shows whether it is the current choice (filled with the accent colour). size optional.
function W.choice(label, on, id, size)
    if (on) then
        local c = colours();
        imgui.PushStyleColor(ImGuiCol_Button, c.choice);
        imgui.PushStyleColor(ImGuiCol_ButtonHovered, c.choice_hov);
    end
    local hit = imgui.Button(label .. '##' .. id, size or { W.button_w(label), 0 });
    if (on) then imgui.PopStyleColor(2); end
    return hit;
end

-- Row label at the frame's text height, then the cursor moves to column x (window-local) on the same line.
function W.row_label(text, x)
    imgui.AlignTextToFramePadding();
    imgui.Text(text);
    imgui.SameLine(x);
end

-- A button that asks twice (resets): the first click arms it for 3 s ('Click again to ...'), the second returns true.
local armed = {};
function W.confirm(label, id)
    local live = armed[id] ~= nil and os.clock() < armed[id];
    if (live) then
        local c = colours();
        imgui.PushStyleColor(ImGuiCol_Button, c.choice);
        imgui.PushStyleColor(ImGuiCol_ButtonHovered, c.choice_hov);
    end
    local hit = imgui.Button((live and ('Click again to ' .. label:lower()) or label) .. '##' .. id);
    if (live) then imgui.PopStyleColor(2); end
    if (not hit) then return false; end
    if (live) then armed[id] = nil; return true; end
    armed[id] = os.clock() + 3;
    return false;
end

-- "Label  [a] [b] [c]": one choice per item ({ key, text }); wraps under the first button when the row is full.
-- Returns the picked key or nil.
function W.choice_row(label, items, cur, id, x)
    W.row_label(label, x);
    local avail = imgui.GetContentRegionAvail();
    local sp = imgui.GetFontSize() * 0.35;
    local used, picked = 0, nil;
    for i, it in ipairs(items) do
        local w = W.button_w(it[2]);
        if (i > 1) then
            if (used + sp + w > avail) then
                imgui.SetCursorPosX(x);
                used = 0;
            else
                imgui.SameLine(0, sp);
                used = used + sp;
            end
        end
        if (W.choice(it[2], it[1] == cur, id .. '_' .. it[1], { w, 0 })) then picked = it[1]; end
        used = used + w;
    end
    return picked;
end

return W;
