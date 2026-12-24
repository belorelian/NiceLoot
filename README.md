# Nice Loot!

A chime and a small popup when you loot something good in World of Warcraft: Forever. The popup glows in the item's colour and shows what it's worth.

## What gets a popup

- **Green, blue, epic and better.** Pick where it starts, or turn it off.
- **Anything valuable**, whatever its quality. By default the bar rises with your level, from 1 silver at the start to 1 gold at level 60. You can also set a fixed amount.

It works for loot you pick up yourself and for loot you win with Need or Greed. Up to four popups stack, and looting more of the same raises the count.

Click a popup to close it, shift-click to link the item in chat, or hover to keep it on screen.

## Install

1. On this page, click **Code > Download ZIP** and unzip it.
2. Rename the folder from `NiceLoot-main` to `NiceLoot`. The game won't find the addon otherwise.
3. Move it to `World of Warcraft\_forever_\Interface\AddOns\`, so that you have `AddOns\NiceLoot\NiceLoot.toc`.
4. Restart the game completely and tick **Nice Loot!** in the AddOns list on the character screen.

Auctionator is optional. With it, items are valued at the last scanned auction price instead of the vendor price.

## Commands

| Command | What it does |
| --- | --- |
| `/niceloot` or `/nl` | Open the settings |
| `/niceloot test` | Preview the popups |
| `/niceloot move` | Move the popups; type it again to lock them |
| `/niceloot reset` | Put them back at the top of the screen |
| `/niceloot help` | List the commands in game |

The settings are also under Options > AddOns.

## Using PlunderLog too?

Nice Loot! started as a part of PlunderLog, my farming addon. They work together: you won't get two popups for the same drop, and items you're tracking in PlunderLog keep its own celebration.

## Bugs and ideas

I made this for myself and use it in my own game, so there may be rough edges. If something breaks or you have an idea, open an issue and tell me what you were doing, plus any error text.

## Licence

[MIT](LICENSE). Version history: [CHANGELOG.txt](CHANGELOG.txt).
