--[[
* goomui ZoneLines: zone exits, portals, NPC warps, ship times and conquest crests drawn in the world and on /map. The
* ZoneLines addon v1.4.2 by SQLCommit (MIT, github.com/SQLCommit/zonelines; notice in modules/zl/LICENSE), folded
* into goomui: its files are in modules/zl/ as they were, but for the paths to them, its settings name and the
* labels' font library (Thorny's gdifonts, MIT, as ZoneLines rebuilt it: modules/zl/gdifonts/gdifonttexture_zl.dll,
* renamed so it never stands in for goomui's own libs/gdifonts). Off until turned on (Settings > ZoneLines; key
* zonelines_on in bar.lua). Its options: goomui's ZoneLines page (also /zl); its own window is not used.
*
*   settings ..... config/addons/goomui/<Name>_<id>/zonelines.lua (alias 'zonelines'). The first time, the
*                  character's config/addons/zonelines/<Name>_<id>/settings.lua is brought over.
*   fonts ........ the label fonts ZoneLines lists, plus any .ttf / .otf put in modules/zl/fonts/.
*   addon ........ while the standalone zonelines addon is loaded, this does nothing (/addon unload zonelines).
*   log .......... logs/zonelines.log, as the addon.
]]--

require('common');
local chat     = require('chat');
local d3d8     = require('d3d8');
local imgui    = require('imgui');
local settings = require('settings');
local W        = require('modules/widgets');

local data     = require('modules/zl/data');
local renderer = require('modules/zl/renderer');
local ui       = require('modules/zl/ui');
local textures = require('modules/zl/textures');
local ground   = require('modules/zl/ground');
local conquest = require('modules/zl/conquest');
local crests   = require('modules/zl/crests');
local mapoverlay = require('modules/zl/mapoverlay');
local late     = require('modules/zl/late');
local client   = require('modules/zl/client');
local transport = require('modules/zl/transport');
local teleporters = require('modules/zl/teleporters');
local docks    = require('modules/zl/docks');

local Z = { };
local page_err = nil;   -- the settings page failed once: it stays off (the rest of goomui and ZoneLines go on)
local NAME = 'zonelines';

local default_settings = T{
    visible          = true,
    render_distance  = 90.0,
    dot_size         = 1.4,
    dot_spacing      = 0.3,
    dot_glow         = 1.0,
    hover_height     = 0.5,
    rise_distance    = 0.9,
    dot_color        = T{ 0.0, 1.0, 0.94 },
    use_dist_colors  = false,
    color_far        = T{ 0.0, 1.0, 0.0 },   -- 20y or more.
    color_mid        = T{ 1.0, 1.0, 0.0 },   -- Under 20y.
    color_close      = T{ 1.0, 0.0, 0.0 },   -- Under 10y.
    d3d_text_scale       = 0.9,
    d3d_label_offset     = 0.5,
    d3d_text_min_scale   = 0.7,
    d3d_text_max_scale   = 2.3,
    d3d_labels_fixed     = false,      -- Labels fixed in world.
    d3d_font_family      = 'Arial',    -- Label font family.
    d3d_outline_width    = 2,          -- label outline thickness
    d3d_bold             = true,       -- bold labels
    d3d_show_labels      = true,
    d3d_show_distance    = true,
    d3d_dist_position    = 'bottom',  -- 'bottom', 'top', 'left', 'right'
    d3d_label_spacing    = 8,         -- Name to distance gap.
    dot_glow_enabled     = true,      -- pulsating dots
    dot_glow_speed       = 4.0,       -- Pulse radians per second.
    dot_glow_intensity   = 2.0,       -- glow brightness multiplier
    dot_glow_min         = 0.69,      -- pulse minimum (0-1)
    dot_glow_max         = 1.0,       -- pulse maximum (0-1)
    distance_fade        = true,      -- Shrink dots near edge.
    distance_fade_zone   = 0.6,       -- Fade fraction, 0-1.
    zoneline_overrides   = T{},   -- User line overrides.
    show_dots            = true,      -- the dot line itself
    portal_markers       = true,      -- Portal circle and pole.
    npc_markers          = true,      -- NPC gem.
    fx_wave              = true,
    fx_reveal            = true,
    fx_motes             = true,
    fx_wave_speed        = 1.0,       -- Effect controls.
    fx_wave_depth        = 25,
    fx_reveal_time       = 0.6,
    fx_motes_range       = 35,
    fx_motes_amount      = 100,
    fx_motes_rise        = 3.2,
    fx_motes_start       = 0.3,       -- yalms above the ground
    show_zone_lines      = true,      -- Zone exits.
    show_travel          = true,      -- docks, signs and NPC times
    show_keepers         = true,      -- ship times over schedule NPCs
    keeper_route         = true,
    keeper_status        = true,
    keeper_clock         = true,
    keeper_countdown     = true,
    keeper_distance      = true,
    show_crests          = true,
    show_map_exits       = true,
    map_times            = true,      -- NPC ship times on /map.
    map_zone_lines       = true,      -- Zone lines on /map.
    map_portals          = true,
    map_docks            = true,
    map_npcs             = true,
    map_names            = true,
    map_dot_size         = 5,
    map_dot_color        = T{ 0.0, 1.0, 0.94 },
    map_text_color       = T{ 1.0, 1.0, 1.0 },
    show_signs           = true,      -- Signs in dock arches.
    sign_npcs            = false,     -- Signs over NPCs too.
    sign_style           = 'window',  -- 'window' or 'none'.
    sign_emblem          = true,
    sign_title           = true,
    sign_status          = true,
    sign_clock           = true,
    sign_countdown       = true,
    sign_range           = 90,
    sign_height          = 4.4,
    sign_width           = 4.4,
    sign_text            = 100,
    sign_scale           = 100,       -- whole sign, %
    sign_opacity         = 100,
    sign_back            = true,
    sign_boarding        = true,
    sign_title_color     = T{ 0.949, 0.863, 0.596 },
    sign_line_color      = T{ 1.0, 1.0, 1.0 },
    sign_board_color     = T{ 0.612, 0.941, 0.659 },
    show_teleporters     = true,
    conquest             = T{},       -- Per-character store.
    imported             = false,     -- (goomui) the zonelines addon's settings were looked for
};
Z.defaults = default_settings;

local s = nil;           -- settings reference
local current_zone = 0;
local zone_name = '';
local zoning = false;    -- True while zoning.

local function msg(text)
    print(chat.header(NAME):append(chat.message(text)));
end

local function msg_success(text)
    print(chat.header(NAME):append(chat.success(text)));
end

local function msg_error(text)
    print(chat.header(NAME):append(chat.error(text)));
end

local function get_zone_id()
    local mm = AshitaCore:GetMemoryManager();
    if (mm == nil) then return 0; end
    local party = mm:GetParty();
    if (party == nil) then return 0; end
    return party:GetMemberZone(0) or 0;
end

local function get_zone_name(zid)
    if (zid == nil or zid <= 0) then return '???'; end
    local rm = AshitaCore:GetResourceManager();
    if (rm == nil) then return string.format('Zone %d', zid); end
    return rm:GetString('zones.names', zid) or string.format('Zone %d', zid);
end

local function get_player_pos()
    local entity = GetPlayerEntity();
    if (entity == nil) then return nil; end
    -- DAT order (X, Z, Y).
    return entity.Movement.LocalPosition.X,
           entity.Movement.LocalPosition.Z,
           entity.Movement.LocalPosition.Y;
end

local function print_help()
    print(chat.header(NAME):append(chat.message('Available commands:')));
    local cmds = T{
        { '/zl',                    'Open goomui\'s ZoneLines page.' },
        { '/zl show / hide',        'Show or hide zone line markers.' },
        { '/zl list',               'Print zone lines for current zone.' },
        { '/zl help',               'Show this help message.' },
    };
    cmds:ieach(function (v)
        print(chat.header(NAME):append(chat.success(v[1])):append(chat.message(' - ' .. v[2])));
    end);
end

-- Drop stale saved keys.
local function clean_saved(t)
    -- Old height overrides.
    local old = rawget(t, 'height_overrides');
    if (type(old) == 'table') then
        if (rawget(t, 'zoneline_overrides') == nil) then t.zoneline_overrides = T{}; end
        local ovr = t.zoneline_overrides;
        for key, val in pairs(old) do
            if (type(val) == 'number' and val ~= 0) then
                if (ovr[key] == nil) then ovr[key] = T{}; end
                if (rawget(ovr[key], 'height') == nil) then ovr[key].height = val; end
            end
        end
    end
    local dead = {};
    for k in pairs(t) do
        if (rawget(default_settings, k) == nil) then dead[#dead + 1] = k; end
    end
    for _, k in ipairs(dead) do t[k] = nil; end
    local moved = data.migrate_overrides(rawget(t, 'zoneline_overrides'));
    return #dead > 0 or moved;
end

local bar_cfg = nil;
local on, inited = false, false;
local addon_on, addon_at = false, -10;

-- the standalone zonelines addon is loaded (checked once a second)
local function standalone()
    local now = os.clock();
    if (now - addon_at >= 1) then
        addon_at = now;
        local ok, r = pcall(function () return AddonManager:IsLoaded('zonelines'); end);
        addon_on = ok and r == true;
    end
    return addon_on;
end
function Z.addon_loaded() return addon_on; end

-- the first start: as the addon's load
local function init()
    if (inited or s == nil) then return; end
    inited = true;
    textures.log('---- loaded v1.4.2 in goomui ----');
    if (clean_saved(s)) then pcall(settings.save, 'zonelines'); end
    pcall(renderer.scan_fonts);   -- Scan and load fonts.
    renderer.sync(s, default_settings);
    data.init(addon.path .. '\\modules\\zl');
    data.set_features(s);
    ui.init(data, s, default_settings);
    pcall(client.init);
    conquest.init(s);
end
local function command(e)
    local args = e.command:args();
    if (#args == 0 or not args[1]:lower():any('/zl', '/zonelines', '/zoneline')) then
        return;
    end

    e.blocked = true;

    local cmd = (#args >= 2) and args[2]:lower() or 'toggle';

    if (cmd == 'toggle') then
        if (Z.on_open ~= nil) then Z.on_open(); end
        return;
    end

    if (cmd == 'show') then
        s.visible = true;
        ui.apply_settings(s);
        pcall(settings.save, 'zonelines');
        msg_success('All ZoneLines markers visible.');
        return;
    end

    if (cmd == 'hide') then
        s.visible = false;
        ui.apply_settings(s);
        pcall(settings.save, 'zonelines');
        msg('All ZoneLines markers hidden. /zl show brings them back.');
        return;
    end

    if (cmd == 'help') then
        print_help();
        return;
    end

    if (cmd:any('resetui', 'reset_ui')) then
        if (Z.on_open ~= nil) then Z.on_open(); end
        return;
    end

    if (cmd == 'list') then
        local zid = get_zone_id();
        if (zid == nil or zid <= 0) then
            msg_error('Not in a zone.');
            return;
        end

        local zone_lines = data.get_zone_lines(zid);
        local zn = get_zone_name(zid);
        msg(string.format('Zone lines for %s (%d):', zn, zid));

        if (#zone_lines == 0) then
            msg('  (none recorded)');
        else
            for _, zl in ipairs(zone_lines) do
                local dest = zl.display_name or '';
                if (dest ~= '') then
                    dest = '-> ' .. dest;
                end
                print(chat.header(NAME):append(chat.message(
                    string.format('  #%d: (%.1f, %.1f, %.1f) [%s] %s',
                        zl.id, zl.x, zl.y, zl.z,
                        zl.source or '?',
                        dest)
                )));
            end
        end
        return;
    end

    msg_error('Unknown command. Use /zl help for usage.');
end

-- Guarded conquest calls.
local conquest_err = false;
local function conquest_call(fn, a, b)
    local ok, err = pcall(fn, a, b);
    if (not ok and not conquest_err) then
        conquest_err = true;
        textures.log('conquest: ' .. tostring(err));
        print(chat.header(NAME):append(chat.warning('Conquest crests hit an error and may be missing (logs\\zonelines.log).')));
    end
end

-- Hide markers while zoning.
local function packet_in(e)
    if (e.id == 0x00B) then
        ground.hold();
        zoning = true;
        current_zone = 0;
        data.invalidate_cache();
        renderer.invalidate_curtain_cache();
    elseif (e.id == 0x00A) then
        ground.hold();
        if (pcall(client.on_00a, e.data, os.time())) then
            pcall(teleporters.refresh); pcall(docks.refresh); data.invalidate_cache();
        end
        zoning = false;
        conquest_call(conquest.on_zone_in, os.time());
    elseif (e.id == 0x05E) then
        conquest_call(conquest.on_05e, e.data, os.time());
    end
end

-- Retry failures, then stop.
local RETRY_S, MAX_FAILS, CLEAR_S = 5, 3, 30;
local parts = {
    markers = { fails = 0, retry_at = 0, off = false, last = 0 },
    window  = { fails = 0, retry_at = 0, off = false, last = 0 },
};

local function part_ready(part)
    local p = parts[part];
    return not p.off and os.clock() >= p.retry_at;
end

local function part_ok(part)
    local p = parts[part];
    if (p.fails > 0 and os.clock() - p.last > CLEAR_S) then p.fails = 0; end
end

local function part_failed(part, what, err)
    local p = parts[part];
    local now = os.clock();
    p.fails = p.fails + 1;
    p.last = now;
    pcall(textures.log, what .. ' error: ' .. tostring(err));
    err = tostring(err):match('^[^\n]*');   -- First line in chat.
    if (p.fails >= MAX_FAILS) then
        p.off = true;
        print(chat.header(NAME):append(chat.error(what .. ' stopped after repeated errors (' .. tostring(err) .. ').'))
            :append(chat.message(' Turn it off and on again in goomui (Settings > ZoneLines) to restart it.')));
    else
        p.retry_at = now + RETRY_S;
        if (p.fails == 1) then
            print(chat.header(NAME):append(chat.error(what .. ' hit an error (' .. tostring(err) .. ').'))
                :append(chat.message(' Retrying in ' .. RETRY_S .. ' seconds.')));
        end
    end
end

-- Zone id shared per frame.
local frame_no, zone_stamp, zone_cached = 0, -1, 0;

local function draw_markers()
    if (s == nil or not s.visible) then return; end
    if (zoning or client.in_mog()) then return; end

    local zid = get_zone_id();
    zone_cached, zone_stamp = zid, frame_no;
    if (zid == nil or zid <= 0) then return; end

    local px, py, pz = get_player_pos();
    if (px == nil) then return; end

    local zone_lines = data.get_world_lines(zid);
    renderer.draw_d3d(zone_lines, px, py, pz, s);
    local dev = d3d8.get_device();
    if (dev ~= nil) then pcall(late.arm, dev); end
end

local function beginscene()
    renderer.d3d_pass = renderer.d3d_pass + 1;
    if (renderer.d3d_pass ~= 2 or not part_ready('markers')) then return; end
    local ok, err = pcall(draw_markers);
    if (ok) then part_ok('markers'); else part_failed('markers', 'Zone line markers', err); end
end

-- Camera matrices and viewport.
local function cache_view()
    if (s == nil or not s.visible) then return; end
    renderer.cache_camera();
end

-- Zone tracking and settings.
local function update_window(fno)
    local zid = (zone_stamp == fno) and zone_cached or get_zone_id();
    if (zid == nil or zid <= 0) then return; end

    if (zid ~= current_zone) then
        current_zone = zid;
        zone_name = get_zone_name(zid);
        data.invalidate_cache();
        renderer.invalidate_curtain_cache();
    end

    if (ui.settings_dirty) then
        ui.settings_dirty = false;
        ui.sync_settings();
        data.set_features(s);
        renderer.mark_settings_dirty(ui.overrides_changed);
        ui.overrides_changed = false;
        ui.note_change();
    end

    if (not zoning) then pcall(transport.observe, current_zone, os.time()); end
    ui.render(current_zone, zone_name);
    if (s.visible and s.show_map_exits and not zoning and not client.in_mog()) then
        mapoverlay.draw(current_zone, data.get_map_lines(current_zone), s);
    end
    if (ui.save_due()) then pcall(settings.save, 'zonelines'); end
end

local function present()
    local fno = frame_no;
    frame_no = fno + 1;
    renderer.d3d_pass = 0;
    pcall(late.cancel);
    conquest_call(conquest.tick, os.time(), zoning);
    if (part_ready('markers')) then
        local ok, err = pcall(cache_view);
        if (not ok) then part_failed('markers', 'Zone line markers', err); end
    end
    if (not part_ready('window')) then return; end
    local ok, err = pcall(update_window, fno);
    if (ok) then part_ok('window'); else part_failed('window', 'The Zone Lines window', err); end
end

-- the first time per character: the zonelines addon's settings (each key it shares with these)
local function import()
    if (s == nil or s.imported) then return; end
    local folder = settings.settings_path():match('([^\\]+)\\+$');
    if (folder == nil or folder == 'defaults') then return; end
    s.imported = true;
    local path = ('%sconfig\\addons\\zonelines\\%s\\settings.lua'):fmt(AshitaCore:GetInstallPath(), folder);
    local fn = ashita.fs.exists(path) and loadfile(path) or nil;
    local ok, old = false, nil;
    if (fn ~= nil) then ok, old = pcall(fn); end
    if (ok and type(old) == 'table') then
        local n = 0;
        for k, v in pairs(old) do
            local d = rawget(default_settings, k);
            if (k ~= 'imported' and d ~= nil and type(v) == type(d)) then s[k] = v; n = n + 1; end
        end
        clean_saved(s);
        conquest.bind(s);
        renderer.sync(s, default_settings);
        data.set_features(s);
        renderer.mark_settings_dirty(true);
        ui.apply_settings(s);
        msg(('%d setting(s) brought over from the zonelines addon.'):fmt(n));
    end
    pcall(settings.save, 'zonelines');
end

----------------------------------------------------------------------------------------------------
-- on / off, settings (goomui)
----------------------------------------------------------------------------------------------------
function Z.start()
    if (on or s == nil) then return; end
    init();
    for _, p in pairs(parts) do p.fails, p.retry_at, p.off = 0, 0, false; end
    on, addon_at = true, -10;
    import();
    if (standalone()) then msg('The zonelines addon is loaded: /addon unload zonelines, and this takes over.'); end
end
function Z.stop()
    if (not on) then return; end
    pcall(late.release);
    ui.is_open[1] = false;
    if (inited) then pcall(ui.sync_settings); pcall(settings.save, 'zonelines'); end
    on = false;
end
function Z.running() return on; end

-- registered once at load and run only while on (see report.hook), and not while the standalone addon is loaded
local report = require('modules/report');
report.hook('command', 'goomui_zl_cmd', 'ZoneLines command', function (e) if (not standalone()) then command(e); end end, Z.running);
report.hook('packet_in', 'goomui_zl_in', 'ZoneLines packets', function (e) if (not standalone()) then packet_in(e); end end, Z.running);
report.hook('d3d_beginscene', 'goomui_zl_scene', 'ZoneLines', function () if (not standalone()) then beginscene(); end end, Z.running);
report.hook('d3d_present', 'goomui_zl_present', 'ZoneLines', function () if (not standalone()) then present(); end end, Z.running);
-- goomui unloads: as the addon's unload
function Z.unload()
    Z.stop();
    if (not inited) then return; end
    pcall(renderer.shutdown_gdi);   -- Destroy native FontManager.
    pcall(textures.release_all);
    pcall(crests.release);
    pcall(function() require('modules/zl/signs').release(); end);
end

-- the zonelines settings table (load and character switch); bar: goomui's bar table (zonelines_on)
function Z.set_cfg(new_s)
    if (new_s == nil) then return; end
    local first = (s == nil);
    s = new_s;
    if (first or not inited) then return; end
    if (clean_saved(s)) then pcall(settings.save, 'zonelines'); end
    conquest.bind(s);
    renderer.sync(s, default_settings);
    data.set_features(s);
    renderer.mark_settings_dirty(true);
    ui.apply_settings(s);
    if (on) then import(); end
end
function Z.set_bar(b)
    bar_cfg = b;
    if (b ~= nil and b.zonelines_on) then Z.start(); else Z.stop(); end
end

----------------------------------------------------------------------------------------------------
-- Settings > ZoneLines
----------------------------------------------------------------------------------------------------
-- The page's tabs (goomui's top strip, as on the Timers page), while the page draws them; else nil.
function Z.tabs()
    if (not on or page_err ~= nil or Z.addon_loaded()) then return nil; end
    return ui.TABS;
end

function Z.page(tab)
    W.section('ZoneLines', 'Zone exits, portals, NPC warps, ship times and conquest crests drawn in the world and on '
        .. '/map (SQLCommit\'s ZoneLines, MIT). Also /zl; /zl help lists its commands.');
    local v = { bar_cfg ~= nil and bar_cfg.zonelines_on == true };
    if (imgui.Checkbox('Use ZoneLines##zl_on', v) and bar_cfg ~= nil) then
        bar_cfg.zonelines_on = v[1];
        Z.set_bar(bar_cfg);
        settings.save('bar');
    end
    W.hover('This character. The first time, the zonelines addon\'s settings for this character are brought over. '
        .. 'Unload the zonelines addon and take it out of your startup script.');
    if (not on) then return; end
    if (Z.addon_loaded()) then
        W.warn('The zonelines addon is loaded: /addon unload zonelines');
        W.hover('While it is loaded this does nothing, so nothing is drawn twice.');
        return;
    end
    if (page_err ~= nil) then
        W.warn('This page hit an error and is off until goomui is reloaded (/goomui bug to report it).');
        return;
    end
    local ok, err = pcall(ui.page, current_zone, zone_name, tab);
    if (not ok) then
        page_err = tostring(err);
        require('modules/report').error('ZoneLines page', page_err);
    end
end

return Z;
