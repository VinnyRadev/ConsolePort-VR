# Changelog

## 1.3.1 — Auction history and travel estimates

- Browse saved auction listings outside the Auction House. Search, filter, sort and mark favorites. Inspect price history over 24 hours or seven days. The browser keeps up to seven days of samples.
- Review linked market, bank and profession information in Item Intelligence. Retail Armory and Recipes can use additional native sources. Hold Shift to compare Armory equipment and release it to dismiss the comparison.
- Get flight estimates on more routes and see approximate crossing times for supported ships, zeppelins and the Deeprun Tram. Completed personal flights take priority over reference times.
- A damaged price history no longer stops updates to healthy markets. Duplicate scans, conflicting prices at one timestamp and older samples are distinguished.
- The VR Journal preserves unknown incident origins, flags unreliable counts, trims imported vehicle history and records more detail when camera zoom stops short.

## 1.3.0 — The Adventurer Update

**Prepared for review. Gameplay acceptance and reference data clearance pending.**

### Plan your next adventure

- Explore equipment, recipes and reputation in a shared grid. Inspect items, track a goal, review supplies, find services and plan a route. Resume unfinished goals on the same character.
- See detailed item sources in Item Intelligence. Ordinary tooltips keep the native item and a short progression summary. The Armory filters boss patterns by your professions, shows single entries directly and remembers your place when leaving item options.
- Review dungeon progress and companions alongside the Chronicle and Character Legacy. Chronicle chapters combine repeated visits and connect a recorded setback with a return and rematch.

### Use the controller throughout the journey

- Contextual actions share their colors across the HUD, binding editors, Guide and supported ring entries. Mounts are filtered for the current area while preserving manual entries and the random favorite action.
- Recheck banker options when the service becomes available and wait for the bank to be ready before requesting a deposit. Check actual inventory changes when the client provides them.
- Refresh missing auction names for the current row. Release stale tooltips when their unit or panel disappears. Retain the current tooltip if another owner has taken over.
- Keep existing controller assignments, haptics, keyboard and mouse controls. Record more precise Journal evidence for outcomes and unavailable information.

- Verify the current Chronicle when the usual startup event is missing. Journal entries distinguish a verified recovery from a missing owner and separate consecutive camera requests.
- The private preview’s combat macro generator and Exploration Atlas have been removed. Existing macros, recorded locations and Companion History remain available.
### Client differences

- Forever adds reference data, world buff reminders, profession progression and observed transport timing.
- Retail retains Blizzard’s Assisted Combat and native waypoint behavior. Mana expressions depend on accessible power information. Both clients honor protected-action restrictions.

## 1.2.4

### Controller navigation

- Move focus between available panels with the existing command modifier and D-pad. Keep the active field, native menu or controller pointer in control where it owns the input.
- Prefer visible quests on fresh map focus, return from details, cycle visible markers with the shoulders and navigate or zoom the canvas when available.
- Navigate exposed crafting, trainer, spellbook, macro, stable, bag, merchant, trade, social, appearance and customization sections. Forever also supports challenge and tree pane movement in Legacy.
- Step supported sliders, numeric controls and stack splits without confirming a purchase, trade or point allocation. Retain focus where possible and cancel a held shortcut when focus moves.
- On Forever, find LayerSwap inside the Addon Ring. Preserve separate selections, return to the parent with Back and hide the menu if there are no available actions.

### Reliability

- On Retail, stop hidden native bars from continuing Assisted Combat rotation updates in controller presentation. Keep the native binding manager and restore native bar parents on returning to desktop or editing.
- Use Blizzard’s native junk sale first for eligible batches. Check the exact confirmation data, callback, text and button. Reconcile inventory and money before considering remaining items. Stop on closure, combat, refusal or incomplete evidence. Retain individual sales when bulk selling is unavailable or unsafe.
- Press L1/LB for the nearest eligible friend or R1/RB for the nearest eligible enemy. Hold and steer to choose a different unit. Release keeps your pick. Cancelling can leave the initial target selected. This change removes the need to prepare a new action during combat.
- Turn off **Settings → Controller & Input → Targeting → Select Nearest on Press** to request nearest on release only when you have no directional pick. This optional fallback is unavailable in combat.
- VR Journal distinguishes the initial targeting request, a directional pick, cancellation and binding restoration. It also tracks panel focus, native sale confirmation and observed outcomes.
- Reuse active panel shortcuts when changing entries within the same pane, avoid duplicate frame registrations and reduce repeated item price queries.

### Compatibility

Retail Midnight 12.1.7 and WoW Forever 1.60.1 share one package. Keep your saved bindings and profiles.

## 1.2.3

### Adventure Chronicle

- Open **Character → Champion Stats → Adventure → Chronicle** to read each character’s travels as dated chapters. Turn parchment pages, browse the contents, search for people or places, and revisit PvP encounters. Choose whether to keep recording without losing existing chapters.
- Chapters now group related events, vary their opening and describe discoveries, travel, quests, progression and battles using the events the client actually reported. Search also finds recorded intervention spells and removed effects. Text handling preserves international character names.
- A close call can become a survival story after the character lives through the danger. Where the client provides enough evidence, the book distinguishes help from another player, self-healing and revivals. It keeps totals separately from limited encounter details.

### Controller targeting and menus

- With the friendly or hostile hold action bound, tap to request a nearby eligible unit or hold and steer for directional targeting. The client controls availability. A directional pick takes precedence over a tap. The added quick-release action is limited to secure contexts where the button can be prepared.
- Added a ranged weapon command for compatible learned shots. Improved group-frame selection when a frame is reused, temporary friendly casts and returning to the previous selection. Incoming offers can wait for **UI Cursor Toggle** while player-initiated confirmations keep focus.
- Expanded supported camera, facing, backpedal and compass options. Improved placement controls for eligible targeting cursors and combat display feedback for range, ranged attacks and dual wielding.
- **Cast fishing** recognizes compatible learned ranks. With the optional single-binding setting enabled, use the same control to cast and interact with the bobber after a bite.

### Reversible Blizzard Gamepad Preset

- **System & Maintenance → Blizzard Settings** offers a familiar starting layout for players moving from Forever’s native gamepad controls. Choose Complete for a consistent layout across trigger layers or Preserve Existing Bindings to keep occupied controls. Neither mode moves abilities between slots.
- Create a dated manual backup or use the automatic recovery snapshot taken before applying a preset. Reapplying preserves the first recovery point. The addon checks effective bindings, reports conflicts and attempts to restore prior values on failure. Installation leaves the preset unapplied.

### Spells, travel and maps

- **Forever only** — turn on **Automatically Upgrade Spell Ranks** before training to replace eligible previous highest-rank assignments on bars and in rings. Deliberate downranks and macros stay in place.
- **Transportation Timers** shows timing where native data is available. Eligible flights can show elapsed time, an initial estimate and estimates learned from completed routes. Cancelled or interrupted journeys do not become completed flights.
- Zone signposts link selected adjacent maps. Optional **Show Dungeon Routes (Beta)** adds main and side paths on supported floors. Dashed paths are estimates. **Square Minimap** changes the shape of the existing minimap and can be turned off.
- Improved map initialization, timing at transport stops and the fit of Adventure and Bank when the display changes.

### Vendors, inventory and the Auction House

- **Skip Service NPC Gossip** now supports individual services and an **All** control that follows those selections. Scrolling past a service no longer records a false unchecked state as its row is reused. Ambiguous choices, paid options and protected confirmations retain safeguards.
- **Auto-Sell Junk** checks protected items and exclusions before using the native bulk sale. When a bulk sale would be unsafe, it uses eligible individual stacks. Sale feedback checks inventory and money changes. An uncertain sale is never sent again automatically.
- **Short Green Stats** shortens recognized English equipment bonuses. **Disable Automatic Item Comparison** keeps comparison tooltips on demand with Shift. Bank search now releases keyboard focus when leaving the view.
- Eligible recipe uses now follow secure bag-slot handling. Vendor and modifier actions keep their normal routes.
- Create Auction waits for item and deposit data to be ready and retains the selected sale. Use one eligible press, then answer any native confirmation. The addon tracks the result without retrying the submission.

### Integrations, artwork and reliability

- With a compatible **LayerSwap** on Forever, use its buttons and Smart Ring submenu for supported layer commands. Group activity retains its own safeguards.
- Updated 19 binding and HUD icon mappings, including extra actions, player menus, screenshots, emotes, ranged attacks, the Forever Legacy pane and compatible Questie, Spoken and LayerSwap actions. Dynamic icons and custom overrides retain priority.
- Improved delayed ring artwork, controller focus restoration, message backgrounds, tooltip processing and repeated panel use. Refined Chronicle storage and search, Journal evidence retention under pressure and detection of incomplete actions. Some native results remain unobservable.

## 1.2.2

### Immersive Character Identity

A playful traveller might whistle on a quiet road. A devout character might pause to pray at a sacred site. Turn on **Settings → Immersive Emotes** to let your character react to the world with native WoW expressions.

- Choose a personality and combine up to ten Character Habits. Class, recent experiences, mood and familiar social encounters influence which responses fit.
- Character Memory keeps a small local history of places and significant encounters. Familiar inns, past challenges and returning after time away can change the choice of expression. You can clear memories separately for each character.
- Daily Rhythm takes activity, rest and realm time into account. Environmental Adaptation lets a first impression, such as arriving in snowy terrain, fade with familiarity. Day and night can bring different reactions.
- Contextual responses share one clock with spontaneous expressions. Quiet moments after login can qualify without moving first. A nearby self-emote no longer silences the rest of a walk. Native AFK and activity checks still apply.
- Taxi journeys use only expressions with no animation reference in the supported client data. Long flights can bring different reactions. The addon leaves the next-stop control alone.
- Immersive Intoxication uses the game’s localized messages to adjust variety and timing as the character becomes tipsy, drunk, smashed or sober. It never buys or consumes a drink.
- The master switch starts off on fresh installs. Twelve categories and four timing controls let you adjust the experience. Social Interactions includes solo buff thanks. Existing explicit preferences take priority on upgrade.

These are fictional role-playing cues selected locally. They use no external AI service, make no inference about the player and never require selecting a new target. Available expressions depend on the client and the situation. Native emotes may be visible to others.

### Other changes

- **Auction House.** The sell form requests missing item information before enabling creation and rechecks the item and quantity at submission. An item becoming ready never submits an auction. The Journal separates a press, a native request, a rejection and evidence of creation. Retail price scans recognize additional battle-pet links and retain prior prices if a scan cannot be validated.
- **Bank.** Retail adds read-only Guild Bank browsing alongside Personal and Warband storage. Both clients use the guild tabs the game permits you to view. Snapshots can be incomplete or out of date.
- **Controller and keyboard.** A text field with an unavailable cursor accessor no longer causes repeated suggestion errors. Controller navigation can resume after editing. Adventure launcher checks now allow the panel to finish closing.
- **Forever maps.** Improved level guidance, placement of the level panel and handling of cities and related map areas. The Journal tracks a page selection separately from texture loading.
- **VR Journal.** Retains more context for restricted item use, auction listings and provider startup during combat. An emote request that has already returned no longer appears as a stalled operation. Delivery remains unverified when WoW provides no receipt.

## 1.2.1

### New features

- Change saved equipment sets from a controller ring. WoW Forever also gains transport stops, level guidance, a character access tracker and a Guild Bank browser.
- **Automatic Thank You Emote** is off by default. When enabled, it directs the native thank emote to an identifiable player who buffs you while solo. It keeps your target, skips parties and raids, and limits repeats from the same player for five minutes. Late aura details can identify a sender without counting a known failed attempt as a successful thank.

### World Map improvements

- **Forever** adds 25 boarding points for 12 routes across 16 maps. Inspect Alliance and neutral boats, Horde zeppelins and Forever skyships with the controller or mouse. Tooltips show the onward destination. Nearby stops share a tooltip until you zoom in. Quest markers stay above them.
- See suggested levels for 44 outdoor leveling zones, 28 dungeons and three raids. The color changes relative to your level. Check the entrance tooltip or any of the 80 interior pages. Separate minimum entry levels appear for 19 dungeons where an explicit requirement is available.
- Defeated bosses now have a distinct skull. A missing portrait uses different artwork. A shared marker changes only after both defeats are confirmed.
- The existing entrance and transport markers retain their verified artwork on Forever build 71427 when the native atlas lookup returns no information. Existing map reveal, interior browsing, floor navigation and Retail portal behavior remain available.

### Auction House improvements

- Large scans recover delayed item information and check every position before replacing saved prices. A partial response, changed dataset or cancelled scan leaves the previous valid prices available.
- Chat reports progress at each 10% milestone. Several milestones reached together share a line. At 100% the addon still has to validate the results.
- Processing can continue after the window closes while the client keeps the data accessible. If access lapses, the addon can pause and check the dataset before resuming. An expired or unverifiable scan stops safely. Selling, buying and cancelling stay under your control.

### Character progression and attunements

- **Forever** adds **Attunements** under **Champion Stats → Adventure**. Expand a route to see prerequisites, current objectives, remaining steps and available quest giver details. Progress updates as character information changes.
- Follow the faction-specific Onyxia’s Lair attunement, City of Dalaran sewer key, Blackrock Spire seal, Scholomance key and the inner prison in The Barrow Deeps. Completing a key quest and currently carrying the key are separate facts.
- Each route shows **Not Started**, **In Progress**, **Completed** or **Unknown**. Native character records take priority. A compatible, optional Questie installation can fill gaps in history, objectives or location details. A database entry alone never proves completion.

### Equipment management

- Open **Equipment Set Ring** from Smart Ring when you have saved sets, or assign a standalone binding. Browse eight sets per page with native names, icons and equipped status. The ring remembers its own selection. Press Cross to use it immediately outside combat.
- Set changes refresh both rings. A successful request alone cannot mark a set fully equipped. Missing pieces and partial swaps remain distinct.
- In Equipment Manager, select a saved row and press Triangle or your Special action. Check the name in Blizzard’s deletion dialog. Cancelling keeps the set. After deletion, focus returns to a neighboring row or New Set.

### Inventory and banking

- **Forever** offers Personal Bank and Guild Bank. Browse authorized guild tabs after visiting them, with dated snapshots, search, stack counts, rarity borders and item tooltips. The browser is read-only and checks guild identity and access. Retail keeps Warband Bank.
- Auto Loot and Priority Loot handle delayed item details, locked slots and manual visits more consistently. Smart Bag Cleanup respects manual collection. The addon distinguishes item receipt from an item disappearing from the loot window.
- Mail collection handles delayed deliveries between steps, bag limits, interrupted visits and the hidden native Open All button more reliably. An empty inbox alone cannot confirm receipt.
- Fixed the Forever inventory shortcut opening only the backpack. Improved item tooltip restoration and native input handling during inventory and reward interactions.

### Controller accessibility

- The Adventure button appears only on Champion Stats. Switching to Equipment Manager or another panel releases hidden focus and keeps the native controls clear.
- Corrected the oversized cursor animation on Forever attunement rows. Improved focus return, contextual hint cleanup and binding labels, including unmapped controls in the keyboard editor.
- Restored compatible controller paths for native dialog and pointer input, friendly targeting, Camera Back and temporary action pages on older layouts. Group Finder retains the controller listing path on Forever.
- Contextual Interact tooltips keep native Mining, Herbalism and Skinning requirements and difficulty colors where exposed. Forever can supplement missing ranks for 49 mining and 97 herbalism object IDs across 65 resource names, using effective profession skill. Skinning requires a positive skinnable signal. Details clear when the target changes.

### Stability and reliability

- Combat closes eligible windows on both clients while preserving quest transactions. Menu destinations follow the same rules regardless of how they were opened.
- Fixed small camera corrections that could stop short of the desired zoom. Improved camera restoration, stale input release, tooltip cleanup and recovery when panels or item data arrive late.
- Improved handling of character overrides, optional modules, settings restoration and controller ownership across interface changes. Existing bindings and profiles carry forward.

### VR Journal

- VR Journal correlates actions with preceding events, evidence of completion, interruption and recovery. It temporarily collects more context around a failure and can flag silent failures when the game exposes a reliable result.
- Up to 96 incident groups can survive normal saved sessions, compared with 12 samples per session earlier in stabilization. Repeated incidents share a record. Retention considers severity and preserves key context when detail must be shortened.
- Diagnostic health, interrupted operations, loss summaries and field truncation are recorded separately. Counters distinguish normal rotation from eviction and collection failures. A failing observer is isolated from other diagnostics.

### Performance

- Auction scans adjust the work per update to a time budget and reuse item information within the scan. Large offline workloads took fewer processing steps and made fewer game API calls. Server response time and available frame time still affect the total wait.
- Hidden ring effects avoid unnecessary animation starts on Forever. The expanded Journal uses bounded memory and storage, with extra processing when it collects or serializes evidence.

### Client-specific corrections

- Forever uses its own character sidebar, native equipment list, bank capabilities and controller routing. Contextual Interact can use the native range result when available. Raid and dungeon level guidance stays on Forever.
- Retail keeps its native instance maps and profession information, its own Equipment Manager layout and Warband Bank. No Forever gathering thresholds are applied to Retail.

### Known limitations

Blizzard can block automatic search after a successful Forever group listing, restrict hardware lighting when mana data is hidden, or deny protected actions. A directed emote has no delivery receipt. Server-side access, equipment swaps, live rendering and hardware effects still depend on the client. See [Known limitations](KNOWN-LIMITATIONS.md) for recording, map and access boundaries.

## 1.2.0

### Plan your leveling path on WoW Forever

Open **Talent Planner** from the active talent tree. Use the familiar specialization tabs, backgrounds, icons, arrows and tooltips to plan your next ranks. Learned ranks appear in gold and future ranks in blue. Editing a draft leaves learned talents alone.

- Add or remove points with the controller, review the numbered order and revise the plan from any future step. Save a separate plan for each character and active talent group.
- Turn on **Auto** and save to spend available points in order and continue as you level. The planner checks prerequisites and confirms each learned rank before advancing. Manual allocation remains available.

### Explore dungeons and raids on the Forever World Map

- Browse **53 entrances across 29 geographic maps**. Select an entrance to see inside before traveling, or open the map in an instance to see its interior automatically.
- Explore **80 floors and sections across 28 dungeons and three raids**, including Hyjal Summit and The Barrow Deeps. Use the native-style floor selector, zoom, pan and return to your original map view.
- Find **298 mapped encounters at 295 boss icons**. Three shared rooms list both encounters. Hover or focus a marker for names and any available status, even when browsing from outside. Defeated bosses turn grey only when encounter or lockout data supports it.
- Reveal Maps covers more Forever areas and restores exploration artwork more reliably after zone changes and map refreshes. Entrance markers stay separate from the reveal setting.

### Auction House

- On Forever, selecting a commodity price now gives the sale form time to finish loading the deposit. If the quote is missing, Post waits for valid information and checks it again before submission. You still decide when to post.
- Large market scans run in smaller batches. A late reply can finish the scan while the same Auction House visit remains open. Incomplete results leave previously saved prices intact.

### Controller navigation and gameplay

- Move through visible trainer rows, nested filters and the Train button on Forever. The Menu Ring opens Talents or Spellbook as selected, even if the other tab was open last.
- Use the controller to navigate loot history and bonus-roll prompts. The bonus prompt favors Pass so moving focus cannot spend currency.
- Improved controller clicks on native dialogs and Forever world transfer alerts, including their minimize button. Switching input modes restores pointer handling more reliably. The Addon Ring filters out ordinary map pins.
- Updated the on-screen keyboard's Send action for chat, links and slash commands. Native text and channel restrictions still apply.
- Use the contextual exit control to leave a vehicle or request an early taxi landing. Repeated presses send one landing request per flight. Temporary ability briefings on Forever can pick up actions that load late.
- In supported aiming seats, the controls for slots 11 and 12 adjust aim only when their respective slot is empty. A populated slot keeps its ability. Movement and steering recover more reliably after loading screens. Camera checks now account for zoom settling without sending extra zoom commands.
- Fixed stale range and usability tint on Retail's rotating Assisted Combat icon. Improved the Forever Toy Ring icon, equipment picker paging and low-mana warnings.

### Reliability

- Improved how controller navigation shares raid frames and action bars with Blizzard. Item click handlers now restore their original state after an error.
- VR Journal can distinguish more attempted actions from observed results and collect relevant failure details during normal play. Records remain local.
- Expanded automated checks for Retail and Forever. All 206 maintained checks passed offline. Coverage includes input, map navigation, talent planning, auction handling and existing configurations.

### What to expect

Five boss locations remain unverified and are omitted. Some alternative entrances are also unmarked. Forever interiors have no reliable live player position. Portraits can fall back to a skull, and unknown encounter status stays neutral. Some artwork and lockout transitions still need live confirmation. Low Mana lighting depends on Blizzard exposing enough mana information, even when the screen warning is visible.

## 1.1.1

- Added optional Recommended Blizzard Settings and restoration under System & Maintenance. Applying the preset requires confirmation.
- Dynamic Camera yields to native vehicle aiming seats and the Retail Lightforged Battery. The reported camera reversal still needs live confirmation.
- Improved Journal reporting for vehicle seats, map binding restoration, protected-action failures and HUD fades. Combat action-bar and map-pin failures remain under investigation.

## 1.1.0

### Controller input and navigation

- Added Hybrid Input Mode for controller and native action-bar presentation, independent keyboard and gamepad bindings, and combat-deferred presentation changes.
- Improved touchpad pointer ownership, controller mouse clicks, contextual button hints, shoulder-tab navigation and focus handling in native panels. Premade Group listing fields accept physical keyboard input without invoking the virtual keyboard or switching bar presentation.
- Fixed stale Assisted Combat highlights when the client clears a recommendation. Expanded secure bag-slot routing to cover item enhancements and consumables without a reported use spell. Above-target icons retain their native sizing.

### Rings and communication

- Added the Communication Ring, contextual phrases, local favorites and typing suggestions. Moved the Emote Ring into the Smart Ring.
- Added paged Wardrobe and Toy rings where the native collection APIs are available. Toy pages omit duplicates from other rings and retain selection. Owned toys in Travel, Utility and nested previews now use native toy usability for coloring.
- Improved remembered selections and immediate Cross activation, including independent Menu Ring memory.

### Adventure, maps and interface

- Added the Adventure dashboard and read-only Bank view, equipment upgrade indicators, optional immersive dialogue and contextual gameplay notices. The Bank view displays cached contents when the bank is closed.
- Added the independent Retail Midnight missing-portal overlay with destination tooltips, faction and quest checks, native-marker deduplication and waypoint placement where supported. The bundled inventory covers 225 entrance positions across 96 maps. Coverage of some phased and temporary routes remains incomplete.
- Improved waypoint visibility during HUD dimming, map interactions and settings organization. Added optional Questie integration for abandoned quests and marker colors on supported installations.

### Diagnostics and compatibility

- Expanded local VR Journal evidence for keyboard focus, controller clicks, item use, map input, HUD opacity and toy icon state. A dispatched action or an observed texture alone does not establish a successful gameplay outcome.
- Preserved existing Universal Guide bindings, configuration migration, profile backup and restoration across both clients.

## 1.0.0

First public ConsolePort VR package for Retail and WoW Forever. It preserves the unified controller layouts, settings migration, artwork and VR Journal.

Compared with original ConsolePort 3.3.16, this edition adds managed collection and profession rings, contextual HUD and camera behavior, controller feedback, a cosmetic second-controller companion, inventory automation, local diagnostics and cross-client configuration migration.

The release includes Forever profession discovery from the learned spellbook, native profession icons, Legacy panel shoulder navigation and pointer support for the minimap tracking dropdown. The character menu uses the native character button on Forever. VR Journal records denied battleground queue attempts as failures.
