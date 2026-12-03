# ConsolePort VR

ConsolePort VR is an independently maintained edition of ConsolePort for World of Warcraft Retail and WoW Forever. It builds on the controller layouts, action bars, radial menus, interface cursor and on-screen keyboard created by Munk and the ConsolePort contributors. [Original ConsolePort source](https://github.com/seblindfors/ConsolePort/tree/3.3.16) · [Original addon on CurseForge](https://www.curseforge.com/wow/addons/console-port)

## Install or upgrade

1. Exit the game. If you already use ConsolePort, back up its addon folders and the client’s WTF folder.
2. Extract the release ZIP into the desired client’s Interface/AddOns folder. ConsolePort/ConsolePort.toc should sit directly below AddOns. Install all nine module folders together. VR and upstream share folder names, so choose one edition per client.
3. Enable ConsolePort VR at character selection. Open Settings → Guide to review the active controller layout. Existing players can keep their bindings. For a second client, repeat the installation using the same ZIP.

On a fresh profile the addon supplies its built-in defaults. Resetting Universal Guide bindings restores the supplied mapping. Selecting Empty clears regular gameplay assignments and applies the Universal Guide defaults. Existing profiles keep their saved choices during upgrades.

## What this edition adds

- The Smart Ring brings contextual shortcuts together, including professions, mounts, battle pets and consumables. Managed rings update as eligible actions change.
- Dynamic HUD and camera settings adapt presentation to gameplay. Lighting, vibration and battery indicators use the capabilities exposed by the client and controller.
- Controller navigation includes shoulder shortcuts on eligible tabbed panels, native pointer interaction and inventory context actions. Protected actions remain subject to the game’s rules.
- Optional Companion Mode lets a second controller move and animate a cosmetic companion independently.
- Character Synchronization shares enrolled settings. Export and Import support backups and migration of compatible settings between clients.
- VR Journal records local errors and feature observations during play. Saved journal entries live in the player’s own game configuration.

Retail interface declarations are 120107, 120105 and 120100. The Forever declaration is 16001. Available controls, professions and feedback depend on the client and hardware. Blizzard can deny specific battleground submissions and outfit purchases.

## License and credits

The fork’s modifications are available under the Artistic License 2.0, including for incorporation into upstream ConsolePort. Bundled components retain their own terms. See [LICENSE.md](LICENSE.md), [CREDITS.md](CREDITS.md) and [CHANGELOG.md](CHANGELOG.md).
