--[[
* MeebUI bug report: /meebui report, or the bug in Settings' header. The moment is captured on the press (MeebUI's
* version, what's on, zone and job, the last errors), then a small window asks a category and a line; Send posts it to
* MeebSuite's report relay (a Cloudflare Worker that opens an issue on GitHub: no account, no email). Character names,
* the Windows user name and the Ashita folder are left out. Sent by Windows' own curl.exe (no window), checked each
* frame; nothing waits on it.
* Crash files: each new error (where + its first line) is also written, as the report would send it, to
* config\addons\meebui\crash\meebui-<date>-<time>.txt (the newest 10 kept), for when /meebui bug can't be used;
* MeebSwap's app offers to send new ones.
]]--

require('common');
local imgui = require('imgui');
local ffi   = require('ffi');
local chat  = require('chat');
local theme = require('modules/theme');
local W     = require('modules/widgets');
local DL    = theme.DL;

local R = { };
local URL  = 'https://goomsuite-report.aryllcycle.workers.dev/report';
local CATS = { 'Interface', 'Combat', 'Targeting', 'Movement / map', 'Hotbars', 'Not responding', 'Freeze / crash',
    'Other' };

-- the last errors MeebUI printed (meebui.lua's guarded handlers), newest first
local errors = { };

local state_fn = nil;   -- meebui.lua: what's on, as lines
function R.set_state(fn) state_fn = fn; end

local ui = { open = { false }, cat = 1, text = { '' }, show = false, snap = nil, at = nil, said = nil, bad = false };
local job = nil;        -- the running send: { pi, dir }

----------------------------------------------------------------------------------------------------
-- the moment: names, the user folder and the Ashita folder out
----------------------------------------------------------------------------------------------------
local function scrub(s)
    s = tostring(s);
    local ok, party = pcall(function () return AshitaCore:GetMemoryManager():GetParty(); end);
    if (ok and party ~= nil) then
        for i = 0, 17 do
            local n = party:GetMemberName(i);
            if (n ~= nil and #n >= 3) then s = s:gsub(n:gsub('%p', '%%%0'), (i == 0) and '<you>' or '<member>'); end
        end
    end
    local root = AshitaCore:GetInstallPath();
    if (root ~= nil and root ~= '') then s = s:gsub(root:gsub('[\\/]+$', ''):gsub('%p', '%%%0'), '<ashita>'); end
    s = s:gsub('([Uu]sers[\\/])[^\\/]+', '%1<you>');
    return s;
end

local function capture()
    local out = { ('MeebUI %s (Ashita v4)'):fmt(tostring(addon.version)) };
    local ok, party = pcall(function () return AshitaCore:GetMemoryManager():GetParty(); end);
    local okp, player = pcall(function () return AshitaCore:GetMemoryManager():GetPlayer(); end);
    if (ok and okp and party ~= nil and player ~= nil) then
        local jobs = AshitaCore:GetResourceManager();
        local function jn(id) return (jobs and jobs:GetString('jobs.names_abbr', id)) or tostring(id); end
        out[#out + 1] = ('Zone %s, %s%s'):fmt(tostring(party:GetMemberZone(0)), jn(player:GetMainJob()),
            tostring(player:GetMainJobLevel()));
    end
    if (state_fn ~= nil) then
        local okS, lines = pcall(state_fn);
        if (okS and type(lines) == 'table') then for _, l in ipairs(lines) do out[#out + 1] = l; end end
    end
    if (#errors == 0) then out[#out + 1] = 'Errors since load: none';
    else
        out[#out + 1] = 'Errors since load:';
        for _, e in ipairs(errors) do
            out[#out + 1] = ('  %s %s:'):fmt(e.at, e.where);
            local n = 0;
            for line in e.text:gmatch('[^\n]+') do
                n = n + 1;
                if (n > 10) then break; end
                out[#out + 1] = '    ' .. line:gsub('^%s+', '');
            end
        end
    end
    return scrub(table.concat(out, '\n'));
end

-- each new error: in the list the report sends, and as a crash file (once per where + first line)
local CRASH = AshitaCore:GetInstallPath() .. 'config\\addons\\meebui\\crash\\';
local saved = { };
local function save_crash()
    ashita.fs.create_directory(CRASH);
    local name = os.date('meebui-%Y%m%d-%H%M%S');
    local n = 1;
    while (ashita.fs.exists(CRASH .. name .. '.txt')) do n = n + 1; name = os.date('meebui-%Y%m%d-%H%M%S-') .. n; end
    local f = io.open(CRASH .. name .. '.txt', 'w');
    if (f == nil) then return nil; end
    f:write(capture(), '\n');
    f:close();
    local list = ashita.fs.get_directory(CRASH, '^meebui-.*\\.txt$') or { };
    table.sort(list);
    for i = 1, #list - 10 do os.remove(CRASH .. list[i]); end
    local idx = io.open(CRASH .. 'list.txt', 'w');   -- the kept names, for MeebSuite's app
    if (idx ~= nil) then idx:write(table.concat(list, '\n', math.max(1, #list - 9)), '\n'); idx:close(); end
    return name .. '.txt';
end
function R.error(where, text)
    where, text = tostring(where), tostring(text);
    table.insert(errors, 1, { at = os.date('%H:%M:%S'), where = where, text = text });
    if (#errors > 8) then errors[#errors] = nil; end
    local key = where .. '\n' .. text:match('[^\n]*');
    if (saved[key]) then return; end
    saved[key] = true;
    local ok, name = pcall(save_crash);
    if (ok and name ~= nil) then
        print(chat.header(addon.name):append(chat.message(('Saved for the developer: config\\addons\\meebui\\crash\\%s '
            .. '(/meebui bug or the MeebSuite app sends it).'):fmt(name))));
    end
end

-- an event callback that keeps running after an error: each new error printed once and kept (R.error). again:
-- the error is raised again after that, as before (for load: a half-done load should still fail)
local function trace(err) return debug.traceback(tostring(err), 1); end
function R.wrap(label, fn, again)
    local said = { };
    local function after(ok, ...)
        if (ok) then return ...; end
        local err = tostring((...));
        if (again) then R.error(label, err); error(err, 0); end
        local first = err:match('[^\n]*');
        if (said[first]) then return; end
        said[first] = true;
        print(chat.header(addon.name):append(chat.error(('%s: %s'):fmt(label, (first:gsub('^.-[\\/]addons[\\/]', ''))))));
        R.error(label, err);
    end
    return function (...) return after(xpcall(fn, trace, ...)); end
end

-- A module's event handler, registered once when the module is required (MeebUI's own load) and run only while
-- running() is true. A module turned on from its page is inside d3d_present, and registering a d3d_present
-- handler there can make Ashita call a nil handler and unload MeebUI. A d3d_present handler that fails is
-- reported once and stops until MeebUI is reloaded, so one module's error never takes the rest down.
function R.hook(event, alias, label, fn, running)
    local broken, done = false, false;
    local w = R.wrap(label, function (...) done = false; fn(...); done = true; end);
    local every = (event == 'd3d_present');
    ashita.events.register(event, alias, function (...)
        if (broken or not running()) then return; end
        w(...);
        if (every and not done) then broken = true; end
    end);
end

-- the press: the moment now, the window open
function R.open()
    ui.snap, ui.at = capture(), os.date('%H:%M:%S');
    ui.open[1], ui.said, ui.bad = true, nil, false;
end

----------------------------------------------------------------------------------------------------
-- sending: curl.exe (Windows 10 and 11 have it), hidden, polled
----------------------------------------------------------------------------------------------------
pcall(ffi.cdef, [[
typedef struct { uint32_t cb; void* r1; void* desk; void* title; uint32_t x, y, w, h, cx, cy, attr, flags;
    uint16_t show, r2; void* r3; void* in; void* out; void* err; } GR_SI;
typedef struct { void* process; void* thread; uint32_t pid, tid; } GR_PI;
int CreateProcessA(const char* app, char* cmd, void* pa, void* ta, int inherit, uint32_t flags, void* env,
    const char* dir, GR_SI* si, GR_PI* pi);
uint32_t WaitForSingleObject(void* h, uint32_t ms);
int CloseHandle(void* h);
]]);

local function json_str(v)
    return '"' .. tostring(v):gsub('[%c"\\]', function (c)
        local m = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' };
        return m[c] or ('\\u%04x'):fmt(c:byte());
    end) .. '"';
end

local function write(path, s)
    local f = io.open(path, 'wb');
    if (f == nil) then return false; end
    f:write(s);
    f:close();
    return true;
end

local function read(path)
    local f = io.open(path, 'rb');
    if (f == nil) then return nil; end
    local s = f:read('*a');
    f:close();
    return s;
end

local function send(text)
    local dir = ('%s\\config\\addons\\meebui\\report\\'):fmt((AshitaCore:GetInstallPath():gsub('[\\/]+$', '')));
    ashita.fs.create_directory(dir);
    local body = ('{"part":"goomui","category":%s,"version":%s,"text":%s,"info":%s}'):fmt(json_str(CATS[ui.cat]),
        json_str(addon.version), json_str(text), json_str(ui.snap or ''));
    os.remove(dir .. 'answer.json');
    if (not write(dir .. 'report.json', body)) then return 'could not write the report file'; end
    if (not write(dir .. 'curl.cfg', 'request = "POST"\nheader = "Content-Type: application/json"\n'
        .. 'header = "X-GoomSuite: report-1"\ndata-binary = "@' .. (dir .. 'report.json'):gsub('\\', '\\\\') .. '"\n')) then
        return 'could not write the report file';
    end
    local exe = (os.getenv('SystemRoot') or 'C:\\Windows') .. '\\System32\\curl.exe';
    local cmd = ('curl -sSL --max-time 60 -K "%scurl.cfg" -o "%sanswer.json" "%s"'):fmt(dir, dir, URL);
    local si, pi = ffi.new('GR_SI'), ffi.new('GR_PI');
    si.cb = ffi.sizeof('GR_SI');
    local buf = ffi.new('char[?]', #cmd + 1, cmd);
    if (ffi.C.CreateProcessA(exe, buf, nil, nil, 0, 0x08000000, nil, nil, si, pi) == 0) then
        return 'curl.exe did not start (Windows 10 or newer has it)';
    end
    job = { pi = pi, dir = dir };
    return nil;
end

local function poll()
    if (job == nil or ffi.C.WaitForSingleObject(job.pi.process, 0) ~= 0) then return; end
    ffi.C.CloseHandle(job.pi.thread);
    ffi.C.CloseHandle(job.pi.process);
    local a = read(job.dir .. 'answer.json') or '';
    os.remove(job.dir .. 'report.json');
    os.remove(job.dir .. 'curl.cfg');
    os.remove(job.dir .. 'answer.json');
    job = nil;
    local n = tonumber(a:match('"number"%s*:%s*(%d+)'));
    if (n ~= nil) then
        ui.said, ui.bad = ('Got it, thank you! It is report #%d.'):fmt(n), false;
        ui.text[1] = '';
        print(chat.header(addon.name):append(chat.message(('Bug report sent (#%d).'):fmt(n))));
    else
        ui.said, ui.bad = 'Not sent: ' .. (a:match('"error"%s*:%s*"([^"]+)"') or 'no answer from the relay') .. '.', true;
    end
end

----------------------------------------------------------------------------------------------------
-- the bug: a small drawn icon button (Settings' header); true when pressed
----------------------------------------------------------------------------------------------------
function R.bug_button(id)
    local s = imgui.GetFrameHeight();
    local x, y = imgui.GetCursorScreenPos();
    local hit = imgui.InvisibleButton(id, { s, s });
    local hov = imgui.IsItemHovered();
    local dl = imgui.GetWindowDrawList();
    if (dl ~= nil) then
        local c = hov and theme.u32(255, 255, 255, 255) or theme.u32(200, 205, 215, 220);
        local cx, cy = x + s * 0.5, y + s * 0.55;
        DL.AddCircleFilled(dl, { cx, cy - s * 0.25 }, s * 0.11, c, 10);                 -- head
        DL.AddCircleFilled(dl, { cx, cy + s * 0.02 }, s * 0.19, c, 14);                 -- body
        for _, k in ipairs({ -1, 1 }) do                                                 -- legs and feelers
            DL.AddLine(dl, { cx + k * s * 0.15, cy - s * 0.08 }, { cx + k * s * 0.32, cy - s * 0.16 }, c, 1.5);
            DL.AddLine(dl, { cx + k * s * 0.18, cy + s * 0.04 }, { cx + k * s * 0.34, cy + s * 0.04 }, c, 1.5);
            DL.AddLine(dl, { cx + k * s * 0.15, cy + s * 0.15 }, { cx + k * s * 0.30, cy + s * 0.28 }, c, 1.5);
            DL.AddLine(dl, { cx + k * s * 0.05, cy - s * 0.33 }, { cx + k * s * 0.14, cy - s * 0.44 }, c, 1.5);
        end
    end
    W.hover('Something wrong? Press to send a report to the dev. Data is collected the moment you press it. No GitHub account or email needed.');
    return hit;
end

----------------------------------------------------------------------------------------------------
-- the window (meebui.lua draws it each frame, guarded)
----------------------------------------------------------------------------------------------------
function R.render()
    poll();
    if (not ui.open[1]) then return; end
    local fs = imgui.GetFontSize();
    imgui.SetNextWindowSize({ fs * 24, 0 }, ImGuiCond_Always);
    local nc, nv = W.style_push();
    if (imgui.Begin('Report a bug##meebui_report', ui.open, bit.bor(ImGuiWindowFlags_NoCollapse,
        ImGuiWindowFlags_NoSavedSettings))) then
        imgui.Text('Something went wrong?');
        imgui.TextColored({ 0.45, 0.85, 0.55, 1.0 }, ('Data was collected (%s).'):fmt(ui.at or '?'));
        imgui.Spacing();
        imgui.TextDisabled('What is it about?');
        imgui.SetNextItemWidth(-1);
        if (imgui.BeginCombo('##rep_cat', CATS[ui.cat])) then
            for i, c in ipairs(CATS) do
                if (imgui.Selectable(c .. '##rep_c' .. i, i == ui.cat)) then ui.cat = i; end
            end
            imgui.EndCombo();
        end
        local x0, y0 = imgui.GetCursorScreenPos();
        imgui.InputTextMultiline('##rep_text', ui.text, 4000, { -1, fs * 6 });
        if ((ui.text[1] or '') == '' and not imgui.IsItemActive()) then   -- the hint, inside the empty box
            local dl = imgui.GetWindowDrawList();
            if (dl ~= nil) then
                DL.AddText(dl, { x0 + fs * 0.35, y0 + fs * 0.25 }, theme.u32(150, 155, 165, 200),
                    'like: my hotbar vanished after I zoned');
            end
        end
        local text = (ui.text[1] or ''):gsub('^%s+', ''):gsub('%s+$', '');
        local can = (#text >= 10) and job == nil;
        local go = imgui.Button((job ~= nil and 'Sending...' or 'Send report to dev') .. '##rep_send', { -fs * 5.5, fs * 1.8 });
        if (#text < 10 and job == nil) then W.hover('Write a little about what happened first.'); end
        imgui.SameLine(0, fs * 0.4);
        if (imgui.Button('Cancel##rep_cancel', { -1, fs * 1.8 })) then ui.open[1] = false; end
        W.hover('Close without sending. What you wrote stays for next time.');
        if (go and not can and job == nil) then
            ui.said, ui.bad = ('Not sent yet: write at least 10 characters about what happened (%d so far).'):fmt(#text), true;
        end
        if (go and can) then
            local err = send(text);
            if (err ~= nil) then ui.said, ui.bad = 'Not sent: ' .. err .. '.', true; else ui.said = nil; end
        end
        if (ui.said ~= nil) then
            imgui.PushTextWrapPos(0);
            imgui.TextColored(ui.bad and { 1.0, 0.45, 0.40, 1.0 } or { 0.45, 0.85, 0.55, 1.0 }, ui.said);
            imgui.PopTextWrapPos();
        end
        if (imgui.SmallButton((ui.show and 'Hide what gets sent' or 'What gets sent') .. '##rep_show')) then
            ui.show = not ui.show;
        end
        W.hover('Goes to MeebSuite\'s private bug list, without your name or email.');
        if (ui.show) then
            imgui.BeginChild('##rep_prev', { 0, fs * 9 }, ((ashita.interface_version or 0) >= 4.3) and ImGuiChildFlags_Borders or true);
            imgui.PushTextWrapPos(0);
            imgui.TextUnformatted('About: ' .. CATS[ui.cat] .. '\n\n' .. ((text ~= '') and text or '(what you write)')
                .. '\n\n' .. (ui.snap or ''));
            imgui.PopTextWrapPos();
            imgui.EndChild();
        end
    end
    imgui.End();
    W.style_pop(nc, nv);
end

return R;
