# Forever Character Data Exporter

<img src="media/logo.png" alt="Forever Character Data Exporter logo" width="128">

A World of Warcraft addon for the **WoW Forever** client. It copies your character out of the game as plain text, so you can paste it into an AI chat and ask things like "what should I upgrade?" or "which enchants suit my gear?"

## Commands

- `/chardata` shows your character, talents, character sheet stats, equipped gear (with stats and enchants) and skills.
- `/chardata recipes` shows the recipes you know for each profession, grouped the same way as in the profession window, with what each one does.
- `/chardata inventory` (or `/chardata bags`, `/chardata bank`) shows what's in your bags and bank, grouped by item type, with what each item does and the stats of any gear.

The text opens already selected, so you just press Ctrl+C to copy it. The **Gear**, **Recipes** and **Inventory** buttons switch between the exports.

## Recipes

The game only gives addons your recipe list while that profession's window is open. So the addon saves your recipes each time you open a profession window, and `/chardata recipes` shows what it saved. Open the window again after you learn new recipes.

Professions without a recipe window, such as Skinning and Herbalism, aren't included. Their skill levels are in the `/chardata` export.

## Bank

The game only gives addons your bank while it's open. So the addon saves your bank each time you visit it, and `/chardata inventory` shows the last visit along with when it was. Your bags are always read live. If the game has a warband bank shared between characters, that's saved and shown too.

## Disenchant breakdown

If you use Auctionator and turn on its "Show estimated disenchant value of items in tooltips" option, hold Shift over an item to see what it disenchants into, for example "75% 1-2 Dream Dust", one line per material. Auctionator has this built in but doesn't show it on Forever, so this addon adds it. Without Auctionator, this does nothing.

## Install

Put the `ForeverCharacterDataExporter` folder in `World of Warcraft/_forever_/Interface/AddOns/`, either by cloning this repository there or by downloading and unzipping it. Then restart the game.

## Saved data

Every export is also saved to `WTF/Account/<account>/SavedVariables/ForeverCharacterDataExporter.lua` when you log out or `/reload`. If copying from the window doesn't work, you can copy it from that file instead.

## Compatibility

It is built for and tested on the WoW Forever client (interface 16001). It isn't made for other WoW versions.

## License

MIT, see [LICENSE](LICENSE).
