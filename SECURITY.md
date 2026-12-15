# Security

## What goes over the network

- **Bug reports** (`/meebui report`, or the bug in Settings) go only when you press Send: to MeebSuite's relay
  (`goomsuite-report.aryllcycle.workers.dev`, by Windows' own curl.exe), which posts them as a **public** issue on
  ary1l/goomswap. A report holds what you wrote and what the report window shows (MeebUI's version, what's on, zone,
  job, recent errors). Names of people in your party (yours too), the Ashita folder and your Windows user name are
  replaced before it is sent. No account or email.
- **Your boxes** share recasts with each other over `127.0.0.1` and Windows shared memory: your own PC only.

MeebUI makes no other connections. Updates come through MeebSwap's app (see its SECURITY.md).

## Files

MeebUI keeps its settings and files in `config/addons/meebui/`. Its hotbars, tHotBar imports and map indexes
are loaded as plain Lua tables only.

## Reporting a problem

Found a security problem? Report it privately: **Security** tab > **Report a vulnerability**. Please keep details out
of public issues.
