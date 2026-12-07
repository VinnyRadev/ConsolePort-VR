# ConsolePort VR 1.1.0

ConsolePort VR is an independently maintained edition of [ConsolePort](https://www.curseforge.com/wow/addons/console-port) for World of Warcraft Retail and WoW Forever. It builds on the controller layouts, action bars, radial menus, interface cursor and on-screen keyboard created by Sebastian Lindfors (MunkDev) and the ConsolePort contributors. [Upstream source](https://github.com/seblindfors/ConsolePort/tree/3.3.16)

## Install or upgrade from 1.0.0

1. Close the game and back up your existing addon folders and the client’s WTF folder.
2. Extract all nine module folders from the release ZIP directly into the client’s Interface/AddOns folder. ConsolePort/ConsolePort.toc should be directly under AddOns. Upstream ConsolePort and ConsolePort VR share folder names, so install only one edition in each client.
3. Enable ConsolePort VR at character selection. Open Settings → Guide to review the controller layout. Use the same ZIP for both clients.

Upgrading in place preserves compatible settings, bindings, custom rings and profiles. You do not need to reset them or import a backup. On a fresh installation, the addon supplies its built-in Universal Guide layout. Reset restores those defaults. Selecting Empty clears regular gameplay assignments and applies the Guide defaults. The ZIP contains no player profiles or saved Journal entries.

## Playing with a controller

- Use the **Smart Ring** for contextual actions, professions, pets, mounts, travel and consumables. The Wardrobe and Toy rings page through collections on supported clients. The Toy Ring omits toys already assigned elsewhere. Menu and Smart Ring selections are remembered independently.
- **Smart Communication** provides contextual phrases, favorites and keyboard suggestions. The Emote and Communication rings open from the Smart Ring.
- **Hybrid Input Mode** supports switching between controller and native action bars while keeping keyboard and gamepad bindings independent. Physical typing in Premade Groups stays with the native form. Controller hints follow the current binding where supported.
- The **Adventure** dashboard presents supported progression and reward information. Its **Bank** tab lets you browse previously observed inventory without opening the bank. Cached contents can be older than the live bank.
- On **Retail Midnight**, **Show Missing Portals** adds verified entrances that lack an individual Blizzard marker. It is independent of Map Reveal. Markers show destinations and support waypoints where Blizzard allows them. Some phased routes remain unverified.
- **Dynamic HUD**, camera, lighting and vibration respond to gameplay. Battery display and feedback depend on the controller and client. Optional Companion Mode gives a second controller independent control of a cosmetic companion.
- Character Synchronization, Export and Import support compatible settings across characters and clients. **VR Journal** keeps diagnostic observations locally. It distinguishes action requests from observable outcomes where the game permits.

## Compatibility and limitations

The package declares Retail interfaces 120107, 120105 and 120100 and Forever interface 16001. Available collections, integrations and protected interactions depend on the client. Questie integrations require a compatible Questie installation. Combat restrictions can block native map-pin updates. Some battleground submissions and outfit purchases still require native confirmation.

See the [1.1.0 changelog](CHANGELOG.md) for changes since the first public release. The fork’s modifications remain available under the [Artistic License 2.0](LICENSE.md) with no additional restrictions. Bundled components retain their original terms. See [credits and third-party notices](CREDITS.md).
