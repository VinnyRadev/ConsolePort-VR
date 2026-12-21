# Known limitations · ConsolePort VR 1.3.1

## Adventure and services

- Loot and recipe lists depend on the character’s current professions, native data and available references. A missing result cannot establish that an item is unobtainable. Some icons become available only after the client loads them.
- On Forever, the elapsed time between observed stops can include waiting and walking. A recent inbound observation does not establish a departure schedule. Missing observations, incomplete journeys or expired records can leave timing unknown.
- Camera zoom can stop short of its intended distance. The Journal records the requested and reported distance. It cannot confirm what obstructed movement.
- A bank option must be unambiguous. Automatic deposits depend on eligible items and bank readiness. When inventory evidence is insufficient, transfer status stays unverified. A listed group can still encounter a native follow-up search restriction.
- Chronicle narration depends on recorded events. Unseen travel, ambiguous fights and missing participation records cannot establish a full sequence. The current character’s state determines whether an adventure can resume.
- Restricted power readings can prevent low-mana expressions. No hidden unit values are needed. Real device feedback, rendering and protected operations require in-game checks.

## Controller navigation and sales in 1.2.4

- Native availability varies by character, class, trained profession, permission and client. A visible interaction can still be restricted. Offscreen pins, custom drag surfaces, preview gestures and freehand color editing may need native controls.
- Command shortcuts yield to existing owners. Navigation never authorizes a protected operation or an irreversible confirmation.
- Blizzard can deny or withhold a junk confirmation. ConsolePort will stop on an unexpected dialog, a failed readback or an interrupted visit. Changes to money from another source, including repairs, can make a completed sale impossible to verify.
- **Shoulder targeting.** The default can change your current target immediately, even when you intend to steer. Cancelling does not restore your previous target. The game decides eligibility. An unchanged or hidden target cannot independently confirm a selection.
- Turn off **Settings → Controller & Input → Targeting → Select Nearest on Press** to request nearest on release only when you have no directional pick. This optional fallback is unavailable in combat. Blizzard’s active native gamepad interface on Forever retains its own targeting options. The ConsolePort preference applies when ConsolePort owns the controls.

## Controls and data introduced in 1.2.3

- **Earlier targeting behavior.** Version 1.2.4 replaces the former short tap cutoff. Time and stick travel alone no longer decide whether the optional release action runs. A pick, cancellation, competing input, changed target or unavailable selection result suppresses it.
- **Presets.** A manual snapshot and one automatic recovery point are separate. Complete can replace existing controller bindings. Preserve can skip commands or encounter a conflicting modifier. Matching character, client, settings scope and active binding set are required for restore. Recovery only covers backed-up controls and settings. File replacement cannot undo changed bindings.
- **Forever spell ranks.** Enable before training. The player spellbook must expose an unambiguous numbered rank, a matching ability, the prior highest rank and a newly learned higher rank. Absent metadata, new spells, overrides, passives, other characters' profiles, macros and lower ranks are left alone. Busy cursor and combat can defer work. A reload clears pending changes. Automatic changes to shared ring assignments can affect other characters using those rings.
- **Junk sales.** The client supplies no itemized receipt for bulk requests. Inventory identity and exact money changes can corroborate an uncomplicated sale. Concurrent trading, repairs, delayed updates or interruption can leave proceeds unverified. Inspect buyback before leaving. An uncertain stack is never automatically requested again during that visit.
- **Chronicle.** The book starts with observed gameplay. It cannot reconstruct earlier adventures. Names, places, spells, contributions and outcomes require readable evidence. Recording can miss restricted combat events and brief sessions. Daily information accumulates, detailed histories have limits and a long search can take longer. Local records can contain player names.
- **Quest maps and interaction.** Historical protected quest-map and map-pin failures have no blanket live clearance. The native map can refuse a pin or an action. Eligibility, a cursor highlight or a submitted request cannot establish success.
- **Optional integrations.** LayerSwap controls its own group actions. Commands cannot disclose a layer that native or addon data withhold. Questie can encounter a protected tracker creation block on combat reload before integration starts. The originating call cannot always be attributed. Spoken controls require that addon's supported commands and available audio. Artwork alone cannot supply an unavailable command.
- **Travel and navigation.** Transportation Timers can show exposed clocks and eligible flight estimates. A native timer does not identify a vessel's phase. There is no verified general Forever timetable. Flight estimates depend on route identity and completed trips. Zone signposts cover selected crossings. Dungeon Routes (Beta) covers nine Retail instances on 16 floors and 27 Forever dungeons on 70 pages. All Retail routes and 20 Forever pages are approximate. Sunken Temple room mapping and the second Ruins of Lordaeron page lack a safe Forever path. Paths do not guarantee access, traversability or boss order.
- **Validation.** Visual rendering, real controllers, secure combat behavior and server acceptance require live use. Supported capabilities vary by game build, controller, bindings and installed addons.

## Character reactions and local state

- Native expressions can be visible to others. A self-emote line has no unique request identifier. A returned call is insufficient to confirm delivery. Some class, social, combat and environmental cues are unavailable on a given client.
- A duel request or countdown alone cannot establish that the duel actually started. The addon skips an uncertain opening charge. Mood and fatigue are fictional character states. Intoxication can be unknown after reload.
- The addon uses reviewed animation-free responses during taxi travel. An actual uninterrupted ride and visible response still depend on the game.
- Cold auction items can keep the sell button unavailable until native item and deposit validation finish. The addon never repeats the submission for you. A created auction may not immediately appear in owned results.
- Third-party addons may encounter protected actions when loading in combat. An observed block identifies a call boundary and does not establish who originally caused it.

## Data availability and privacy

- **Equipment sets.** The ring needs the native equipment set APIs and at least one saved set to appear in Smart Ring. Combat, missing items and client restrictions can prevent a complete swap. The equipped marker uses native wear information. Deleting a set removes the saved configuration, not the items.
- **Attunements.** The five routes describe character progress. Another player may open a door. A completed chain does not guarantee that you still have its item or can enter now. The Barrow Deeps tracker covers an inner lock. Its last handoff order and reward flag can be uncertain. Missing evidence can produce Unknown.
- **Optional Questie.** The tracker uses compatible information only after initialization. The additional character history reader is limited to Questie 12.20.0 with matching identity. QuestieDB interface 6 may supply individual objectives and unambiguous giver locations. Unsupported interfaces leave the native tracker available. The addon does not write Questie data.
- **Bank.** A dated Guild Bank snapshot reflects the last authorized observation, which can be incomplete or stale. Tabs require native access and data. A change of guild, identity or permissions can make old results unavailable.
- **Gathering.** Some objects expose no usable identity, skill or numeric rank. The Forever lookup covers 146 object IDs, not every possible variant. Skinning requires a native indication. Retail uses its own profession information.
- **Auction House.** Closing the window can interrupt access to the dataset. Continuation requires valid data in the same session. Reloads and logout end the scan. Native callbacks have no unique snapshot identifier, so checks cannot rule out every server-side change.
- **VR Journal.** The addon cannot see every protected outcome. It groups incidents and may shorten fields or evict older evidence. Extra diagnostics cost some memory, CPU time and storage. SavedVariables depend on normal client saves. An unexpected exit can lose unsaved history. Keep personal logs and account files private.

## Native actions

- **Forever Group Finder.** Controller listing can succeed even if Blizzard then blocks its automatic search. Check the active listing before trying again.
- **Solo buff thanks.** Private auras, unknown senders, casting, combat and native restrictions may prevent a directed emote. No recipient receipt is available.
- **Map updates.** The Forever guide covers the catalogued locations and routes. Newly introduced areas and encounter records may lack pins. Stop pins show destinations. Separate native timing requires an available clock. Stop pins do not predict departures or create waypoints.

## WoW Forever maps

- **Five sites in the original map catalogue lack verified coordinates.** Mana Wraith in City of Dalaran has no dependable site. The proposed Unbound Spirit positions in Blackmaw Hold fall outside the drawn room. In The Barrow Deeps, the exact positions of Ravus and Darlissa, Del'lynar Songwood and Sonya Darkhallow remain unverified. Ravus and Darlissa count as one encounter.
- **New Forever encounters.** The 71427 client adds 23 encounter records. Eighteen match existing map sites. There are no pins for Archimonde’s Fall, Torment of the Sayaad, Del'lynar Songwood, Umbrinoth or Sonya Darkhallow. Some encounter titles differ from the boss names printed on the map. A result available only by name may stay unknown.
- **Some alternative doors are unmarked.** The 53 markers cover 31 catalogued instances. Some indicate a shared approach. Separate access points remain uncertain at Gnomeregan Workshop, Maraudon, Dire Maul East, Uldaman and the route into The Barrow Deeps through Blackmaw Hold.
- **Interiors are static.** Forever does not supply a reliable player position for these maps. The addon draws no estimated player arrow. Choose the floor manually when a wing or room cannot be identified. Locations indicate areas where fights occur, including optional encounters. They do not predict whether a boss has spawned.
- **Artwork varies by client.** Six of 80 pages require in-game decoding. They include both Alcaz Prison pages and the first pages of The Drowned City, Blackmaw Hold, The Shaper's Terrace and Krol'dok Stronghold. Native portrait rendering, final alignment and clipping still need gameplay confirmation. A skull appears when a portrait is unavailable.
- **Full color alone does not mean undefeated.** A tooltip shows status only when the game supplies enough evidence. Outside the instance this requires an unambiguous active saved lockout. Missing IDs, unmatched names or restricted data can leave a boss neutral. A shared icon shows the defeated skull only when both encounters are confirmed defeated.

## Controls and game restrictions

- **Low Mana lighting** requires a readable mana threshold. Blizzard can show the on-screen pulse while withholding the value needed to turn a controller purple. Hardware feedback depends on the client and controller.
- **Automatic talent allocation** requires a saved, enabled plan, an eligible point and permission to change talents. Conflicting manual edits or an unconfirmed rank can pause progress. Review the saved sequence before resuming.
- **Auction prices** can remain out of date if the server response is late, incomplete or unavailable. A missing deposit prevents posting until a valid quote arrives. A price refresh never posts an item for you.
- **Native restrictions** still govern combat actions, chat, item use, map pins and confirmations. Offline checks cannot establish message delivery, physical feedback, every vehicle's aiming behavior or the absence of all protected-action errors.

## Price and travel estimates

History reflects saved samples only. Missing scans cannot establish a zero price. Conflicting timestamps may leave an older price visible. Travel times depend on the path, speed bonuses, loading and available schedule information. A crossing estimate does not guarantee a departure time. Unknown routes may show elapsed time alone.
