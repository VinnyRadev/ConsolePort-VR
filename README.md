# ConsolePort VR 1.3.1 — The Adventurer Update

**Play World of Warcraft Retail and WoW Forever with a controller.** ConsolePort VR brings action bars, radial menus, targeting, a controller cursor and an on-screen keyboard together. Keep your personal layout, build one through the Guide or start with the reversible Blizzard Gamepad Preset.

[Install or upgrade](#install-or-upgrade) · [Changelog](CHANGELOG.md) · [Limitations](KNOWN-LIMITATIONS.md)

## Browse saved auctions

Open **Menu Ring → AH Browser** outside combat with ConsolePort World enabled. Visit an auctioneer first to collect prices. Check the market and scan age before using a price. The browser uses saved data and cannot buy, bid or post.

Move through categories and results with the directional controls. Move beyond a page edge to change pages. Use **Cross** to toggle a favorite. Use the special action (**Triangle** by default) or right-click a listing for **Price History**. Choose **24 hours** or **7 days**, then use **Older** and **Newer** to inspect scans. **Back** returns to the list. Only seven days of samples are retained.

Hold **Shift** on equipment in the browser or Armory to compare. Release Shift to hide the comparison. Item Intelligence uses available saved prices, bank records and profession information. Open the relevant profession if recipe data is missing.

## Find an upgrade and plan the trip

Open **Character → Adventure → Armory**. Pick a dungeon, boss or progression group, then focus an item to see its native tooltip and a short summary. You can collapse larger sections. A single item shows its own icon. Recipes follow your current professions even when they drop from bosses.

| Default controller action | What it does |
|---|---|
| D-pad | Move between items and available actions. |
| Cross | Choose the focused action or toggle an eligible item goal. Check the prompt before pressing again. |
| Triangle | Open options for an eligible item. Choose **Plan adventure** for a new eligible goal, or **Review preparation** for a saved goal. |
| Circle | Return to your previous item from its options. |
| L1 / R1 | Move between tabs when the tab strip owns navigation. |

These are the default PlayStation labels. Remapped controls follow your configured Select, Special and Back actions. Open **Item Intelligence** for additional sources, ownership and travel information. **Plan** brings together goals, preparation, equipment, relevant services, travel and dungeon progress. Use **Resume** when an unfinished goal is available. You still control travel, item use and protected actions.

**On Retail**, open the native Encounter Journal and profession windows to expose more data. Native waypoints remain subject to the map’s rules. **On Forever**, the catalogue also includes dungeon and raid records, recipes and reputation rewards. The world buff display uses known spell icons even between buffs. You can review shared encounters in **Plan → Companion History** and revisit recorded places in the Chronicle. Existing character macros remain yours to manage.

See the [known limitations](KNOWN-LIMITATIONS.md) for missing data, estimated journey times and client differences.

## Controller shortcuts

Use the **Command Modifier** shown in your controller setup. Its default is Shift. If your left trigger provides Shift, hold L2 for the combinations below. These shortcuts appear only while the ConsolePort cursor owns a supported control. Existing pointer clicks, typing, protected actions and native menus take priority.

| Where | Controller action |
|---|---|
| Map and quest log | Hold the command modifier and press D-pad Left or Right to switch between visible sections. A newly focused map can start on a quest if there is no previous selection. Back returns from supported quest details to the list. |
| Map with a marker focused | Use L1 or R1 to cycle drawn markers, including overlapping ones. Use the command modifier and D-pad Up or Down to zoom where available. At a navigation edge the D-pad can pan a zoomed map. |
| Professions and trainers | Use the command modifier and D-pad Left or Right to reach lists, details and available action controls. On a quantity control the same combination changes the amount. |
| Bags, merchant and trade | Use the same horizontal combination to travel between visible panels, step a split quantity or reach trade money and the final button. Review trades before confirming. |
| Stable, spellbook, friends, appearance services and Forever Legacy | Move between available sections with the same horizontal combination. Select the intended action yourself. Legacy points are never spent by navigation. |
| Focused sliders | Use the same horizontal combination to adjust a supported value, including exposed settings and color or opacity sliders. |

On **WoW Forever**, open **Smart Ring → Addon Ring → LayerSwap** with a compatible LayerSwap enabled. Select the submenu with Cross. Back returns to Addons, then Smart. In LayerSwap, use Circle for Back or Triangle when Circle is assigned to accept. No standalone LayerSwap entry is added.

Find **Auto-Sell Junk** under **Quality of Life → Inventory & Loot**. When enabled, opening a supported merchant requests Blizzard’s sell-all operation if the whole batch passes your protections. ConsolePort only accepts the matching native confirmation. It checks the sold stacks and the money received before checking for remaining eligible items. With no safe bulk option, protected individual checks still apply. If the result is uncertain, check buyback. A different confirmation always needs your attention.

### Shoulder targeting

Press L1/LB for the nearest eligible friend or R1/RB for the nearest eligible enemy. Hold and steer to choose a different unit. Release keeps your pick. Cancelling can leave the initial target selected. This is the default in and out of combat. It also applies on upgrade. Existing matching shoulder assignments work without reapplying a preset.

Turn off **Settings → Controller & Input → Targeting → Select Nearest on Press** to request nearest on release only when you have no directional pick. This optional fallback is unavailable in combat. A cancelled hold, conflicting press or uncertain selection suppresses that request. Blizzard’s active native gamepad interface on Forever retains its own targeting options. The ConsolePort preference applies when ConsolePort owns the controls. See [known limitations](KNOWN-LIMITATIONS.md).

## Set up a controller

Connect a controller the game recognizes. Open **Settings → Guide** to inspect the active controls. The examples below use PlayStation labels. Xbox A, B, X and Y correspond to Cross, Circle, Square and Triangle. Binding names are the best reference for a custom layout.

### Try the Blizzard Gamepad Preset

Open **Settings → System & Maintenance → Blizzard Settings** outside combat. Finish any cast, targeting or vehicle session first. Installation never applies the preset.

| Choice | What happens |
|---|---|
| Backup Current Settings & Bindings | Saves the applicable settings and controller keys to a dated manual slot. A new manual backup replaces that slot. |
| Apply Complete Blizzard Gamepad Preset | After confirmation, replaces conflicts to establish the supported layout. Use this when moving from native Forever controls. |
| Apply Preset — Preserve Existing Bindings | Keeps occupied keys. Some commands can move to another key or remain unassigned. Settings still change. |
| Restore Previous Settings & Bindings | Choose the pre-preset recovery or manual snapshot, check its date and confirm. Later edits to the restored keys and settings are replaced. |

The first application that reaches the write stage saves a separate recovery copy. Repeated applications keep it. A failed write or failed verification triggers a rollback attempt. If the addon reports incomplete recovery, keep your backups. Use the same character, client, settings scope and active binding set to restore. A successful recovery restore retires that recovery copy. A manual restore leaves it in place. **Recommended Blizzard Settings** has separate storage. If you used both presets, restore them in reverse order. A normal logout or UI reload saves local changes. Restore controls before downgrading the addon.

With Complete, the D-pad uses the first four positions on the main layer. Hold L2, R2 or both for the next three layers. The D-pad and face buttons then address positions 1–8 on the corresponding bar. Retail and Forever store these actions differently. The preset points controls at existing slots, including empty ones. It does not rearrange spells or items.

- In menus, Cross selects, Circle goes back, Square performs the secondary action and Triangle uses Special where available.
- In the world, Cross jumps, Square interacts and Triangle opens the target menu. Use L1 and R1 for friendly and hostile targeting. Hold and steer to refine your choice. In menus, follow the displayed navigation hints.
- To inspect a waiting invitation, use **UI Cursor Toggle**. For fishing, enable **Quality of Life → Gameplay Assistance → Cast and reel with the fishing binding**, then assign **Cast fishing**. Cast once, wait for the splash and press again while the bobber is eligible for interaction.

## Read your Adventure Chronicle

Open **Character → Champion Stats → Adventure → Chronicle**. Inside a chapter, turn pages with L1 and R1 or the page arrows. Open Contents with the secondary action and Book Options with Special. Use the D-pad and Select to follow links. Back returns to the previous view. On the tab strip, shoulders switch tabs again.

Recording and PvP tracking start enabled. The Chronicle saves each character’s story locally, including some player names and encounters. You can stop recording and continue reading. A confirmed reset clears that character's record. Detailed PvP history is limited and daily summaries can grow over time. Interrupted sessions or restricted data can leave gaps.

## Optional settings

| Where | What to try |
|---|---|
| HUD & Action Bars → Action Bars | On Forever, turn on **Automatically Upgrade Spell Ranks** before training. It starts off. Only an observed higher learned rank with a reliable earlier highest rank can replace exact spell assignments, including shared ring entries. Reload establishes a fresh baseline. Combat or a busy cursor can defer placement. |
| Controller & Input → Interaction | **Skip Service NPC Gossip** lets you choose which clear, eligible services open directly. |
| Quality of Life → Gameplay Assistance | **Transportation Timers** uses available native clocks and can learn flight times from completed journeys. |
| Quality of Life → World Map | **Zone Transition Signposts** links selected crossings. **Square Minimap** and **Show Dungeon Routes (Beta)** start off. |
| Quality of Life → Inventory & Loot | **Short Green Stats** and **Disable Automatic Item Comparison** start on. Hold Shift to compare. With **Auto-Sell Junk**, check buyback if sale feedback is incomplete. |

On Forever, a compatible LayerSwap can add a submenu to the Addon Ring inside the Smart Ring. Review the selected command before accepting. LayerSwap controls its own group and layer actions. Questie and Spoken supply optional information or controls where installed. None of these addons is included or required.

## Immersive Character Identity

Open **Settings → Immersive Emotes** and choose **Enable Immersive Emotes**. The switch is off on a fresh install. If you previously enabled automatic thanks, that choice can enable an unset master switch during migration. An explicit off setting is preserved. Manual emotes remain available.

Choose one of ten personalities, from Balanced to Devout, then select any combination of ten habits. A Musical traveller may whistle on the road. A Sleepy character resting at night may yawn. Familiarity, class, mood, activity, the time of day and recent experiences can influence a choice. Arriving somewhere cold may matter more than staying there.

| Control | What it changes |
|---|---|
| Expression Categories | Choose among 12 groups. Social Interactions includes thank-you reactions to an identifiable player who buffs you while solo. Repeat buff thanks to that player have a five-minute minimum. |
| Timing | Set the minimum and maximum spontaneous intervals, the social cooldown and mood duration. Defaults are 3–8 minutes, 60 seconds per player and 5 minutes for a new mood. |
| Character Memory | Stores up to 96 place and encounter records per character. Confirm reset to clear those memories while keeping habits, personality, daily rhythm and Journal history. |
| Daily Rhythm and Environmental Adaptation | Use activity, rest, realm time and changes in supported surroundings to vary the character’s reactions. |
| Immersive Intoxication | Responds to localized messages about the character. With default timing, opportunities are 60–180 seconds when tipsy, 40–120 when drunk and 20–90 when smashed. After reload the level may be unknown until a new message. |

One shared scheduler weighs the available contexts and avoids recent repeats. Timing describes opportunities. A character can stay quiet while busy, AFK, in combat or when no safe expression fits. Stationary characters can qualify without moving. On a taxi, the first opportunity is usually 8–22 seconds after boarding. The selection is limited to responses with no animation reference in the verified client data.

Native expressions may be visible to nearby players. All choices are local rules for a fictional character. No external AI or network service drives them. Client capabilities differ and WoW can decline a request without reporting whether the expression appeared.

## Switch equipment sets with the controller

Save a set in Blizzard’s Equipment Manager. Open **Smart Ring → Equipment Set Ring** or assign the ring its own binding. Browse eight sets per page. Press **Cross** to equip the highlighted set outside combat. The ring remembers your selection. Check the equipped indicator after a swap, especially if gear is missing.

To remove a set, select its row in **Equipment Manager** and press **Triangle / Special**. Check the name in the native confirmation window. Cancel to keep it. After deletion the list and both rings refresh.

## Find your next objective on WoW Forever

Open **Champion Stats → Adventure** and scroll to **Attunements**. Press Cross to expand a route or collapse its details. The tracker covers Onyxia’s Lair, City of Dalaran, Blackrock Spire, Scholomance and the prison inside The Barrow Deeps. It uses native character information first. Optional Questie support can add missing progress or quest details.

Choose **Bank** for Personal Bank or Guild Bank. Visit a guild tab you can view to update its dated snapshot. You can search and inspect items here. Use the native bank for transactions. On Retail, the Bank page has Personal, Guild and Warband views.

On the World Map, inspect a boat, zeppelin or skyship for its destination. Suggested levels change color as you level. For example, The Deadmines shows a recommended range of 17–26 and a separate minimum of 10. A suggested range is guidance, while entry is controlled by the game.

## While you play

- **Inventory and mail** support collection hints, item protection, optional priority looting and collecting eligible mail. Free space, permissions and native confirmations still apply.
- **Questing and groups** use controller hints, native interaction, panel navigation, targeting, pings and role-aware shortcuts where available. Temporary action pages keep control in vehicles and other encounters.
- **Progress** appears in Adventure. Supported Retail activities include Great Vault progress. Forever players can review access requirements and plan talents.

- **Auction House** reports each tenth of a scan in chat. Wait for validation after 100%. If the client loses the auction data, the last good prices remain available.
- **Gathering** requirements appear in the Interact tooltip when reliable information is available. The addon uses profession skill and the game’s difficulty coloring.
- **Guild Bank** snapshots respect the tab permissions the client reports. Use the native bank to move items.
- **VR Journal** keeps a bounded local history of incidents and recoveries. It records uncertainty when a result cannot be observed.

## Plan your talents on WoW Forever

Open your active talent tree and choose **Talent Planner**. The planner uses the familiar specialization tabs, talent art and prerequisite arrows. Use the controller to select a talent and add a planned rank. **Remove** takes away a future point. Select a numbered future step twice to edit the sequence from that point onward.

**Save** stores the plan for this character and active talent group. **Cancel** discards your draft. Editing does not spend points. Turn on **Auto** and save only when you want the planner to spend available points and continue as you level. It checks each learned rank before moving to the next step.

## Browse the Forever World Map

Select one of **53 entrance markers across 29 geographic maps** to browse the interior before you travel. Open the map inside a supported instance for automatic selection. The same World Map covers **31 playable instances and 80 floors or sections**.

**295 icons mark 298 encounters**. Select or hover over a portrait or skull to see the boss name. Three shared sites list two encounters each. A confirmed defeat replaces the portrait with a distinct skull. Unknown status has no label.

| Default control | On the interior map |
|---|---|
| D-pad Left, Right or Down at full view | Browse boss markers and their tooltips |
| D-pad Up from a marker | Return focus to the map |
| Cross / Square | Zoom in / out |
| D-pad while zoomed | Pan |
| Triangle / Special | Open the floor selector |
| Circle / Back | Return to the geographic map |

Your configured equivalents still apply. Mouse hover, wheel zoom and dragging are also available. The interior maps use fixed locations. They do not show a live player position.

## Install or upgrade

1. Close the game and back up your Interface/AddOns and WTF folders.
2. Extract **ConsolePort-VR-1.3.1-Retail-Forever.zip** directly into the target client's Interface/AddOns folder. Replace the nine existing ConsolePort module folders when upgrading. The main manifest should be at `Interface/AddOns/ConsolePort/ConsolePort.toc`.
3. Enable ConsolePort VR at character selection. Open **Settings → Guide** to review your layout. Use the same ZIP for both clients.

Upgrading from 1.2.0, 1.2.1 or 1.2.2 keeps your compatible settings, bindings, profiles, custom rings and VR Journal history. Leave your WTF folder in place. The original ConsolePort and ConsolePort VR share folder names. Install one edition per client.

A fresh install supplies the built-in Universal Guide layout. Reset restores those defaults. **Empty** clears regular gameplay assignments and applies the Guide defaults. You do not need to reset anything to upgrade.

## Everyday controls

- **Universal Guide** keeps 128 controller assignment slots. The on-screen keyboard, button hints, controller cursor and touchpad support help you move between gameplay and menus.
- **Smart Ring and Menu Ring** remember their selections independently. Reach professions, mounts, pets, travel, consumables, emotes and Smart Communication from the Smart Ring. The Wardrobe and Toy rings page through supported collections. Toys assigned to other rings stay there.
- **Hybrid Input Mode** switches between controller and native action bars while keeping keyboard and gamepad bindings independent. Changes that require leaving combat wait until the game permits them.
- **Dynamic HUD and Dynamic Camera** respond to your activities. Dynamic Controller Lighting depends on compatible hardware. The minimap can display the battery level reported by the game.
- **VR Companion** lets a second controller move a cosmetic companion independently while the primary controller plays the character.
- **Adventure and Bank** show supported progression and the last bank contents the addon observed. Stored bank information can be older than the live inventory.
- **Retail Midnight** keeps Blizzard's native dungeon maps. Show Missing Portals adds supported portal locations independently of Reveal Maps, with waypoints where allowed.
- **Character Synchronization, Export and Import** help move compatible settings between characters or clients. Recommended Blizzard Settings is optional and includes a restore option. VR Journal stores diagnostic history locally.

## Compatibility

The offline test profiles are Retail 12.1.7 (71586) and WoW Forever 1.60.1 (71542). The package targets Retail interfaces 120107, 120105 and 120100 and Forever interface 16001. Controller support depends on what the game detects. DualSense button names appear in examples. Hardware-specific features require support from the game and device. Optional Questie integration requires a compatible Questie installation.

### What to expect

Some boss locations remain unverified, and new encounter records may lack pins. Some alternative entrances are also unmarked. Forever interiors have no reliable live player position. Portraits can fall back to a skull, and unknown encounter status stays neutral. Some artwork and lockout transitions still need live confirmation. Low Mana lighting depends on Blizzard exposing enough mana information, even when the screen warning is visible.

See [known limitations](KNOWN-LIMITATIONS.md) for affected locations and [the changelog](CHANGELOG.md) for Auction House, controller and compatibility improvements.

## Feedback

For a bug report, include the client build, addon version, control used and the difference between expected and observed behavior. Share only redacted relevant observations. Keep account files, private messages, character histories and full diagnostic saves private.

## Credits and development

ConsolePort VR is an independently maintained fork of [ConsolePort](https://www.curseforge.com/wow/addons/console-port), based on [version 3.3.16](https://github.com/seblindfors/ConsolePort/tree/3.3.16) and published with permission from Sebastian Lindfors (MunkDev). Special thanks to Munk and the original ConsolePort developers and contributors.

Development, testing and documentation for ConsolePort VR include AI assistance. The upstream project and third-party components retain their original authorship and notices.

The project is hosted on [GitHub](https://github.com/VinnyRadev/ConsolePort-VR). ConsolePort is listed as a **Tool** relation on CurseForge. ConsolePort VR imposes no additional restrictions on its changes. Improvements can be shared with the wider ConsolePort community under the applicable licenses.

See the [Artistic License 2.0](LICENSE.md) and [third-party credits](CREDITS.md) for the applicable terms. Thank you to the Forever map and data contributors, including Checkov23, OpenMap contributors and perweum.
