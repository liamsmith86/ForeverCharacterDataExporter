# Forever Character Data Exporter

<img src="media/logo.png" alt="Forever Character Data Exporter logo" width="128">

Exports your WoW Forever character as plain text.

![The export window](media/screenshot.jpg)

## What it exports

- **Character:** name, level, race, class, talents and character sheet stats
- **Gear:** equipped items with stats and enchants
- **Skills:** weapon, armor, profession and secondary skills
- **Recipes:** your recipes for each profession
- **Inventory:** everything in your bags and bank

## Commands

- `/chardata` shows your character, talents, stats, gear and skills
- `/chardata recipes` shows your known recipes
- `/chardata inventory` shows your bags and bank

Press Ctrl+C (Cmd+C on a Mac) to copy the export. The **Gear**, **Recipes** and **Inventory** buttons at the bottom of the window switch between exports.

## Install

Put the `ForeverCharacterDataExporter` folder in `World of Warcraft/_forever_/Interface/AddOns/` and restart the game.

## Notes

Every export is also saved to `WTF/Account/<account>/SavedVariables/ForeverCharacterDataExporter.lua` when you log out or `/reload`.

## Compatibility

Made for and tested on the WoW Forever client.

## License

MIT, see [LICENSE](LICENSE).
