AuctionKing Companion

Brings the hourly prices of your auction house into WoW Forever while you play, also far away from the auction house.
Add-ons cannot reach the internet, so this small program does it. No account, no password, no key.
AuctionKing works without it, too. One player running it also supplies everybody connected to them.

Start
1. Install the add-on AuctionKing, log in once and log out again, so the program knows your auction house.
2. Unpack this ZIP file into any folder.
3. Double-click AuctionKing-Companion.cmd.
4. Close the game completely. As soon as the window says "Ready", start the game again. Only needed the first time.

Windows may warn you at the first start, because the program is free and not signed. Choose "More info" and "Run anyway"
if you trust it. All of it is readable text: open the .ps1 files with any editor.

The window
"Hide, keep running" puts it next to the clock. Double-click the picture there to open it again.
"Start with Windows" is off until you switch it on. You can switch it off at the same place at any time.
"Quit" ends the program until you start it again.
"Change..." helps if the game was not found.

What it does on your PC
- It reads prices from forever-ah.com and nothing else. It sends nothing about you, your characters or your account.
- It reads the saved data of AuctionKing to learn which auction houses you use.
- It writes into the folders AuctionKing_Live1 to AuctionKing_Live12 next to the add-on.
- Its settings are in %LOCALAPPDATA%\AuctionKing. With "Start with Windows" a copy of the program is kept there, too,
  and a shortcut in your Startup folder.

Update: click "Quit" in the old one, then start the new one.
Remove: switch off "Start with Windows", click "Quit", delete this folder, the folders AuctionKing_Live1 to 12 and
%LOCALAPPDATA%\AuctionKing.

Check in the game: /ak data

Without the window, in a console:
powershell -ExecutionPolicy Bypass -File AuctionKing-Companion.ps1 -Game "D:\World of Warcraft\_forever_"

Source of the prices: Forever AH (https://forever-ah.com), data: Blizzard Battle.net API.
AuctionKing is a fan project, not affiliated with Forever AH or Blizzard Entertainment.
