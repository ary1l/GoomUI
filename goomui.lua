addon.name     = 'goomui';
addon.author   = 'aryl';
-- (must match meebui.lua's addon.version: the GoomSuite app from before MeebUI checks this file's version. dev.yml sets
-- both in dev / alpha builds; release.yml and check.yml stop a release where they differ.)
addon.version  = '0.99.1';
addon.desc     = 'goomui is MeebUI now: /addon load meebui';
addon.link     = 'https://github.com/ary1l/goomui';

-- goomui is MeebUI now (addons\meebui\meebui.lua). This file is only for the GoomSuite app from before MeebUI: it
-- puts an update in only when the zip has goomui.lua, so it puts MeebUI's files in addons\goomui\ with this one; then it
-- updates itself, and the new app (MeebSuite) puts MeebUI in addons\meebui\ and loads it. Loaded meanwhile, this
-- only says so.
ashita.events.register('load', 'goomui_is_meebui', function ()
    print('[goomui] goomui is MeebUI now. The MeebSuite app puts it in addons\\meebui and loads it; or in game: '
        .. '/addon unload goomui, then /addon load meebui.');
end);
