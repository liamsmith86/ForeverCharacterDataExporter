# Forever Character Data Exporter

<img src="media/logo.png" alt="Forever Character Data Exporter logo" width="128">

A lightweight addon for WoW Forever that exports your character as plain text.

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

Press Ctrl+C to copy the export to your clipboard. The **Gear**, **Recipes** and **Inventory** buttons at the top of the window switch between exports.

## Install

Put the `ForeverCharacterDataExporter` folder in `World of Warcraft/_forever_/Interface/AddOns/` and restart the game.

## Notes

Every export is also saved to `WTF/Account/<account>/SavedVariables/ForeverCharacterDataExporter.lua` when you log out or `/reload`.

## Compatibility

Made for and tested on the WoW Forever client. It isn't made for other versions of WoW.

## License

MIT, see [LICENSE](LICENSE).
