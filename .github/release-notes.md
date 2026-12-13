## goomui 0.98.2

Adds a Shorthand page for Thorny's Shorthand addon. Nothing else changes.

**New**
- Settings > Shorthand: view and edit Shorthand's names, commands and settings without opening the XML.
- Search matches every word, in any case or punctuation; each type shows its count, A to Z.
- Warns when a name or command is used twice. An action's own name always works, even with no name added.
- Each save backs up the file first (the newest 20 are kept in `config\addons\goomui\shorthand_backups\`), then runs `/shh reload`.
