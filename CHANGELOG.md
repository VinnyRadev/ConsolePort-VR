# Changelog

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

