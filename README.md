<img src="dev/logo-400.png" alt="" width="96" align="right">

# AuctionKing

A new auction house for World of Warcraft: one modern window for buying, selling, prices, crafting and your balance. It opens by itself at every auctioneer. From the developer of [GifStrike](https://github.com/juckthaltnicht/GifStrike), [LootLaw](https://github.com/juckthaltnicht/LootLaw) and [XP Atelier](https://github.com/juckthaltnicht/XPAtelier).

![The overview with deals, balance and rising prices](docs/overview.png)

**[Download the latest version](https://github.com/juckthaltnicht/AuctionKing/releases/latest)** · [Deutsch](README.de.md)

## What it does

- **Buy:** all offers with the usual price, the price history and the total before you click
- **Sell:** tick several items and post them one after the other, with a suggested price for each. It warns you when a merchant or disenchanting would bring more.
- **Alarm:** set a price for an item, and you are told as soon as it costs that much or less. It can also look for offers far below their usual price.
- **Market:** deals, items worth more to a merchant or for disenchanting, rising and falling prices
- **Crafting:** cost, profit and missing materials of your recipes
- **Shopping lists and a ledger** of everything you earned and spent
- **Categories** on the left, as in the standard auction house
- **Works with Mastercraft:** if you also use that add-on, its item tracker appears here with live prices, and its scan starts from this window
- **Eight themes** with their own pictures and colors
- **Works with Forever Leveling BiS:** if you also use that add-on, the page Upgrades lists gear for sale that makes you better
- **Live prices:** players with this add-on in the same auction house share every scan with each other, wherever they are in the world. Friends and groups connect players on different servers. You can limit this to your guild or switch it off.
- **The newest prices always win:** your own scan, the scan of another player, or the hourly list of [Forever AH](https://forever-ah.com). That list needs the optional [companion program](#hourly-prices-anywhere).
- **Prices in tooltips**, everywhere in the game
- **Settings** for almost everything, including every warning
- **10 languages**: English, German, French, Spanish, Italian, Portuguese, Russian, Korean, Simplified Chinese and Traditional Chinese

| | |
| --- | --- |
| ![Buying with categories on the left](docs/categories.png) | ![The bargain alarm](docs/alarm.png) |
| ![Offers and price history of an item](docs/buy.png) | ![Selling several items](docs/sell.png) |
| ![The market with deals](docs/market.png) | ![Crafting costs and profit](docs/crafting.png) |
| ![The Mastercraft page](docs/mastercraft.png) | ![Upgrades for sale](docs/upgrades.png) |

![All eight themes](docs/themes.png)

![How AuctionKing gets its prices](docs/how-it-works.png)

The pictures on this page are rendered previews with made-up data, not in-game screenshots.

**Nothing is bought, sold or taken back without your click.** The add-on only uses the functions the game offers to add-ons.

## Install

AuctionKing is made for **WoW Forever**.

1. Download `AuctionKing-<version>.zip` from the **Releases** page.
2. Unpack it into `World of Warcraft\_forever_\Interface\AddOns`.
3. Switch off other auction house add-ons, otherwise several windows open.
4. Start the game and talk to an auctioneer.

| Command | What it does |
| --- | --- |
| `/ak` | Opens or closes the window, also away from the auctioneer |
| `/ak scan` | Scans the auction house |
| `/ak <item>` | Searches for an item |
| `/ak news` | Shows what is new |
| `/ak sync` | Shows who is connected and how |
| `/ak data` | Shows whether the hourly prices arrive |

A button in the window takes you back to the standard auction house at any time.

## Hourly prices, anywhere

Add-ons cannot reach the internet. A small optional program for Windows gets the prices of your auction house from [Forever AH](https://forever-ah.com) once an hour and puts them where AuctionKing can load them while you play, also far away from the auction house. There is no account and no key. AuctionKing asks you once whether you want this, and the settings show whether it works.

1. Log in once with AuctionKing and log out again, so that the program knows your auction house.
2. Download `AuctionKing-Companion-<version>.zip` from the [latest release](https://github.com/juckthaltnicht/AuctionKing/releases/latest) and unpack it anywhere.
3. Double-click `AuctionKing-Companion.cmd`.
4. The first time only: close the game completely. As soon as the window says **Ready**, start the game again.

![The window of the companion](docs/companion.png)

The window can hide next to the clock. **Start with Windows** is off until you switch it on, and you can switch it off at the same place at any time. Windows may warn you at the first start, because the program is free and not signed.

One player running it is enough: AuctionKing passes the prices on to all connected players as long as that player is online. If nobody runs it, prices come from scans, as before. Blizzard publishes a new list about once an hour, so the prices are usually not much older than that.

The program is a readable script: [window](Companion/AuctionKing-Window.ps1) and [download](Companion/AuctionKing-Companion.ps1). It only reads from forever-ah.com and sends nothing about you or your characters. It writes into the folders `AuctionKing_Live1` to `12` next to the add-on and keeps its settings in `%LOCALAPPDATA%\AuctionKing`. The [readme of the program](Companion/README.txt) explains how to remove it.

**Source of the hourly prices:** [Forever AH](https://forever-ah.com), data: Blizzard Battle.net API. AuctionKing is not affiliated with Forever AH.

## Build it yourself

You need [Node.js](https://nodejs.org) 22.2 or newer. There is nothing else to install.

```
npm run build
npm test
```

`npm run build` writes the add-on to `dist/AuctionKing-<version>.zip` and the companion program to its own ZIP next to it.

| Path | Content |
| --- | --- |
| `AuctionKing/` | The add-on: Lua code, translations and textures |
| `Companion/` | The optional program for the hourly prices |
| `dev/art.js` | Draws all textures, icons and the logo (`npm run art`) |
| `dev/build.js` | Builds the package |
| `dev/data.js` | Builds an optional add-on with 30 days of history from Forever AH. The prices are not part of this repository. |
| `dev/release.js`, `.github/workflows/` | Release every new version |
| `dev/test/` | Tests in a stand-in for the game client. `shots.js` and `promo.js` draw the pictures of this page and need Microsoft Edge. |

**New version:** raise it in `AuctionKing/AuctionKing.toc`, in the first line of `AuctionKing/README.txt`, at the top of `AuctionKing/CHANGELOG.txt` and in `AuctionKing/Core/News.lua` and in `Companion/AuctionKing-Window.ps1`. The build and the tests stop if they differ.

## License

[PolyForm Noncommercial 1.0.0](LICENSE). In short: you may use, change and share AuctionKing for noncommercial purposes, and you pass on the license and its "Required Notice" line. The license text is what counts, not this summary.

AuctionKing is a fan project. It is not affiliated with or endorsed by Blizzard Entertainment. World of Warcraft is a trademark of Blizzard Entertainment, Inc.
