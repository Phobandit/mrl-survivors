# Feedback inbox

Notes written in-game with F5 (scripts/dev/feedback_notes.gd), newest session last. Claude moves them into TODO.md.

## Session 2026-12-01 00:37:30

- [00:34:58] The enemy camps are too small in size and need to be 2x or 3x larger.
  Screen: Run - Test Lab, Moonlit Meadow, 00:15, level 2 - at a Outpost (alert) - language en
  Screenshot: shots/2026-12-01_003458.png
- [00:37:24] There is too many markers on the edge of the screen now, I need to remove markers from enemy camps and need a minimap that can toggle into a semi-transparent overlay by pressing the tab button, similar to Diablo 2.
  Screen: Run - Test Lab, Moonlit Meadow, 00:32, level 5 - language en
  Screenshot: shots/2026-12-01_003724.png

## Session 2026-12-01 01:01:00

- [00:57:35] Player projectiles should not go through walls.
  Screen: Run - Test Lab, Moonlit Meadow, 00:22, level 4 - language en
  Screenshot: shots/2026-12-01_005735.png
- [00:58:33] There is way too many camps, especially small camps. Camps feel way too close together and too close to the player spawn point.
  Screen: Run - Test Lab, Moonlit Meadow, 00:34, level 4 - map open - language en
  Screenshot: shots/2026-12-01_005833.png
- [01:00:01] There should be a buff icon that indicates what shrine buffs are active as well as the remaining duration. The buff icon should also have a hoverable tooltip.
  Screen: Run - Test Lab, Moonlit Meadow, 01:05, level 6 - level-up menu open - event Blood Ritual (idle) - language en
  Screenshot: shots/2026-12-01_010001.png

## Session 2026-12-01 02:22:11

- [02:01:56] On the false load screen that the game initially opens into, the screen shouldn't say "Press any key to skip", since it breaks the immersion of it being a load screen. The screen should take slightly longer to get through but still be skippable with any button input.
  Screen: PC - login - language en
  Screenshot: shots/2026-12-01_020156.png
- [02:03:05] The energy shield art is too small for Vixen's character model and should be resized.
  Screen: Run - Test Lab, Moonlit Meadow, 00:19, level 3 - language en
  Screenshot: shots/2026-12-01_020305.png
- [02:04:36] When the overlay map isn't on screen, there should be a minimap in the top right corner of the screen.
  Screen: Run - Test Lab, Moonlit Meadow, 00:26, level 3 - language en
  Screenshot: shots/2026-12-01_020436.png
- [02:09:29] Shrines should have some form of rng to their spawn. A high probability to spawn the first, with a reduced probability for the next shrine. Repeating this process until a shrine fails to spawn.
  Screen: Run - Test Lab, Moonlit Meadow, 01:13, level 5 - event Champion Hunt (idle) - language en
  Screenshot: shots/2026-12-01_020929.png
- [02:22:07] We need to add tutorialization for the equipment at some point. It should be after the toys tutorial but not immediately. I would probably let the player do one more run in MRL-Survivors before having them do the equipment gacha and then showing them how to equip an item. Show them the equipment banner, which should be unavailable to the player until they progress to the point of getting this tutorial or have skipped it but instead of having them buy an equipment banner, have Daisy bring the player to the Daily Deals section of the store and have a 1x offer of a free R rarity chest armor. We also need a new app for managing equipment, which should come prior to working on the equipment tutorial. The equipment app should have a layout of equipment slots that the player can drag and drop relevant equipment onto, similar to Diablo 2 but with a menu of equipment rather than diablo 2 style of inventory system.
  Screen: PC - desktop - language en
  Screenshot: shots/2026-12-01_022207.png

## Session 2026-12-01 02:37:24

- [02:35:38] Weapon traits shouldn't cause player movement, like the rapier lunge upgrade.
  Screen: Run - Test Lab, Moonlit Meadow, 01:33, level 7 - level-up menu open - event Blood Ritual (idle) - at a Stronghold (alert) - language en
  Screenshot: shots/2026-12-01_023538.png
- [02:37:18] The defeated menu should have an exit to desktop button below back to start run.
  Screen: Run - Test Lab, Moonlit Meadow, 02:19, level 9 - results screen - language en
  Screenshot: shots/2026-12-01_023718.png

## Session 2026-12-01 05:18:47

- [04:08:05] The equipment summons tab in the royal parlor app shouldn't let players buy any banners and have a "Coming Soon!" type of notice.
  
  I also noticed that I started with 900 crystals on a fresh save. It should be zero crystals.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-01_040805.png
- [04:09:53] The free body armor on the Daily Deals tab of the Royal Parlor app shouldn't show up until the player is brought to this tab through the equipment tutorial.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-01_040953.png
- [04:12:47] On the feedback menu, I want a side panel that shows feedback notes from this session so that I can make edits to previous notes.
  Screen: PC - desktop - language en
  Screenshot: shots/2026-12-01_041247.png
- [04:15:52] I need a Quests app to generate quests for the player to work towards for rewards. It should be a gacha style quest menu with Daily, Weekly, and Challenges. It will be a feature for the future, so don't generate any quests for the time being and just leave the quest lists as a "Coming Soon!" message.
  Screen: PC - desktop - language en
  Screenshot: shots/2026-12-01_041552.png
- [04:19:47] I think the player encounters too many weapon traits while leveling up and think a redesign needs to occur where weapon traits are gated by the player's level during a run. With a change like this, it's possible that the player runs into way less weapon traits throughout a run so it may be best to offload some of the weapon leveling to side content such as enemy camps, medium camp reward going to small camps and medium camps getting weapon trait chests. We also may need to bring down the max weapon level to level 10 rather than 15.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 00:19, level 3 - level-up menu open - language en
  Screenshot: shots/2026-12-01_041947.png
- [04:48:29] I want to create a text file that gets generated before exporting the exe that very briefly summarizes changes since the last export of the exe. Export should also append a version number to the name of the exe file, example being "MRL-Survivors v0.1.6" (the last build that I uploaded to github was v0.1.5, which would make the next build after this note v.0.1.6). This summary should be listed in a new channel called "patch-notes" of the Haven Hall server in the chat app, lead by the current version number and posted by a an npc named "MRL Fanclub Bot". The server should also be renamed to "MRL Fanclub".
  
  I also need to tag specific npcs as "Mod" for the chat app. Npcs that are tagged as a mod should appear in the user list in a category called "Mod", above the "Online" category, which is above "Offline". The color pink should be given to any npc that has the mod tag and not used as a color for npcs without the mod tag.
  Screen: PC - desktop - window: Parley - language en
  Screenshot: shots/2026-12-01_044829.png
- [04:58:14] The Riot Wall trait on the shield is too powerful. Having the ability to block projectiles from every direction is the main issue with block being guaranteed rather than being a chance, which blocking should be a chance anyways. Add a block chance stat to the player and make a note that we need to figure out where we can grant the player access to more block chance, like equipment or toys or even weapon traits that include some form of blocking.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 03:52, level 18 - weapon trait choice open - language en
  Screenshot: shots/2026-12-01_045814.png
- [05:11:56] On teh equipment menu, there should be a filter button to the left of the salvage all button that allows us to change the rarity of equipment that salvage all will recycle. Setting the salvage filter should salvage unlocked equipment of that rarity and below. Instead of having equipment salvage into crystals, create a new placeholder currency for it which we will figure out how to spend later.
  Screen: PC - desktop - window: Equipment - language en
  Screenshot: shots/2026-12-01_051156.png
- [05:13:25] Remove the directional markers for shrines but leave them on the minimap and overlay map.
  Screen: Run - Test Lab, Moonlit Meadow, 00:19, level 3 - level-up menu open - language en
  Screenshot: shots/2026-12-01_051325.png
- [05:15:51] Move the experience bar to the bottom of the screen along with the player level. Above the minimap, display the version number of the current build and the name of the map beneath it.
  Screen: Run - Test Lab, Moonlit Meadow, 00:55, level 5 - language en
  Screenshot: shots/2026-12-01_051551.png
- [05:18:33] I fgured out the bug from one of the earlier entries of this session in regards to tutorials. When resetting your save data, if skip all tutorials was enabled, it stays enabled. This should also reset and be a per user toggle.
  Screen: PC - desktop - language en
  Screenshot: shots/2026-12-01_051833.png

## Session 2026-12-01 08:58:21

- [08:29:46] We've implemented the changes to how weapons level up incorrectly. Remind me to elaborate further so I can take the time to properly write out the system in mind.
  Screen: Run - Test Lab, Moonlit Meadow, 00:05, level 3 - level-up menu open - tutorial step eq_wait - language en
  Screenshot: shots/2026-12-01_082946.png
- [08:30:59] The shotgun should inherently have 1 pierce as a baseline.
  Screen: Run - Test Lab, Moonlit Meadow, 00:39, level 5 - at a Outpost (cleared) - tutorial step eq_wait - language en
  Screenshot: shots/2026-12-01_083059.png
- [08:34:44] Give the royal parlor app a shop icon.
  Screen: PC - desktop - window: Royal Parlor - tutorial step eq_wait - language en
  Screenshot: shots/2026-12-01_083444.png
- [08:35:39] Push the changes from test lab into mrl-survivors.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 00:10, level 2 - tutorial step eq_wait - language en
  Screenshot: shots/2026-12-01_083539.png
- [08:42:26] Apps that don't have gameplay modes should have a minimize button similar to a windows pc application.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-01_084226.png
- [08:51:24] The equipment banners should unlock after the player finishes/skips the initial equipment tutorial.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-01_085124.png
- [08:56:09] The crystal economy feels very incorrect and I believe the income of crystals should be reduced substantially. A good push into a run should only net potentially 1 pull while a full run should net 2 to 3 pulls with a chance at getting a currency to pull a higher tier banner.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-01_085609.png

## Session 2026-12-01 09:24:06

- [09:20:04] The minimized app display on the taskbar should be the app icon rather than the app name.
  Screen: PC - desktop - language en
  Screenshot: shots/2026-12-01_092004.png
- [09:21:55] The quests app doesn't need to display your currency.
  Screen: PC - desktop - window: Quests - language en
  Screenshot: shots/2026-12-01_092155.png
- [09:23:40] I want to delete the old Haven stuff but we need to check the old Haven menu to see if there's any systems we need to bring into the new desktop theme format.
  Screen: PC - desktop - language en
  Screenshot: shots/2026-12-01_092340.png

## Session 2026-12-01 13:03:36

- [12:52:24] Medium sized camps feel too easy, even for a low level player.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 00:47, level 4 - tutorial step eq_wait - language en
  Screenshot: shots/2026-12-01_125224.png

## Session 2026-12-02 03:49:59

- [02:41:59] Details and records should be split into to separate buttons on the character select window of start run. The details and records page should have a button you can press to toggle between the two.
  Screen: Run setup - MRL-Survivors - language en
  Screenshot: shots/2026-12-02_024159.png
- [02:51:03] Add a stat called "Area Damage" that scales area damage.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 03:32, level 17 - level-up menu open - at a Camp (alert) - language en
  Screenshot: shots/2026-12-02_025103.png
- [02:58:16] Status effects need to be planned out before making major changes to how weapon traits.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 01:35, level 7 - level-up menu open - event Champion Hunt (active) - language en
  Screenshot: shots/2026-12-02_025816.png
- [03:01:18] Remove the reduced costs for opening multiple banners.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-02_030118.png
- [03:02:14] When opening a mystery box, make a hoverable tooltip for the toys.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-02_030214.png
- [03:03:38] You should be able to see your relevant currency when you summon a toy from a mystery box.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-02_030338.png

## Session 2026-12-02 05:29:58

- [04:39:11] I need a way to see what weapon traits I've chosen in a run.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 02:10, level 10 - pause menu open - language en
  Screenshot: shots/2026-12-02_043911.png
- [04:42:47] Light the beacon should be in a larger area.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 04:15, level 22 - level-up menu open - event Light the Beacon (active) - language en
  Screenshot: shots/2026-12-02_044247.png

## Session 2026-12-02 08:03:13

- [07:50:57] Ideas for weapon effects:
  - some form of damage scaling based on armor
  - some form of damage scaling based on projectile speed
  - on crit triggers
  Screen: Run - Test Lab, Moonlit Meadow, 02:13, level 11 - level-up menu open - event Champion Hunt (idle) - language en
  Screenshot: shots/2026-12-02_075057.png
- [07:52:44] weapon traits on level up should go away entirely and be only rewarded for completing content
  Screen: Run - Test Lab, Moonlit Meadow, 02:25, level 12 - level-up menu open - event Champion Hunt (idle) - language en
  Screenshot: shots/2026-12-02_075244.png
- [07:58:53] Event chest shouldn't allow banish
  Screen: Run - Test Lab, Moonlit Meadow, 04:31, level 24 - chest reward window open - language en
  Screenshot: shots/2026-12-02_075853.png
- [08:00:31] figure out what's happening when i click spacebar during a level up screen
  Screen: Run - Test Lab, Moonlit Meadow, 05:02, level 28 - pause menu open - event Light the Beacon (idle) - language en
  Screenshot: shots/2026-12-02_080031.png
- [08:03:06] the monster density feels way too high still
  Screen: Run - Test Lab, Moonlit Meadow, 06:17, level 36 - results screen - event Light the Beacon (idle) - at a Camp (alert) - language en
  Screenshot: shots/2026-12-02_080306.png

## Session 2026-12-02 08:21:12

- [08:16:50] mouse click should let you get past the press any button to continue prompt of the intro disclaimer. furthermore, in the debug build, you should be able to skip the disclaimer, despite what the text says.
  Screen: PC - disclaimer - language en
  Screenshot: shots/2026-12-02_081650.png
- [08:21:04] there should be a channel in the mrl fanclub server of the chat app called MRL-S, where users talk about how the game, their recent runs, and one or two users complaining about the game.
  Screen: PC - desktop - window: Parley - language en
  Screenshot: shots/2026-12-02_082104.png

## Session 2026-12-02 21:36:08

- [21:26:04] The consumables should have their own tab on the sidebar and shop should remain as a daily deals tab.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-02_212604.png

## Session 2026-12-03 05:13:07

- [04:36:02] The pause menu showing stats is great and all but it adds too much clutter to the screen. Not only that but the exit button is off the screen because of it. Just have a button in the pause menu that can bring up all the stat stuff.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 00:06, level 2 - pause menu open - language en
  Screenshot: shots/2026-12-03_043602.png
- [04:42:59] When picking cards, Banish should not repopulate that slot.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 04:49, level 19 - level-up menu open - event Burn the Nests (idle) - language en
  Screenshot: shots/2026-12-03_044259.png
- [04:50:07] Currently the exp drop merging system feels way too obvious and it simultaneously makes the magnet shrine feel worse since you end up sucking less things to you. I would like to propose an alternative solution that I would have to elaborate further with you.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 03:19, level 12 - event Blood Ritual (idle) - language en
  Screenshot: shots/2026-12-03_045007.png
- [04:52:50] The weapon trait into weapon level card screens doesn't feel right and I think we need to decouple them. I have an idea where we rework the event system on top of increasing the frequency and amount of events that spawn at once.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 03:50, level 14 - level-up menu open - language en
  Screenshot: shots/2026-12-03_045250.png
- [05:08:55] Enemies tied to camps should have a marker indicating that they are part of an enemy camp.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 03:58, level 15 - event Light the Beacon (idle) - at a Outpost (alert) - language en
  Screenshot: shots/2026-12-03_050855.png
- [05:12:12] We should limit the amount of consumables a player can bring into a run.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 06:06, level 27 - event Burn the Nests (idle) - at a Outpost (cleared) - language en
  Screenshot: shots/2026-12-03_051212.png

## Session 2026-12-03 07:31:03

- [07:16:12] I don't like that event chests have both weapon traits and weapon levels. I think that elite enemies that spawn throughout the run should be the source of weapon levels rather than them dropping a free level up.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 02:55, level 10 - level-up menu open - language en
  Screenshot: shots/2026-12-03_071612.png

## Session 2026-12-03 07:47:43

- [07:45:54] debug screen goes off the screen now. we should categorize it into tabs.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 06:58, level 28 - at a Outpost (cleared) - debug menu open - language en
  Screenshot: shots/2026-12-03_074554.png

## Session 2026-12-03 23:41:56

- [22:48:21] Choose stage should be a menu after hero selection.
  Screen: Run setup - MRL-Survivors - language en
  Screenshot: shots/2026-12-03_224821.png
- [22:49:04] The consumables should be shown on the right side of the screen rather than the bottom center.
  Screen: Run setup - MRL-Survivors - language en
  Screenshot: shots/2026-12-03_224904.png
- [22:50:57] The left side of the character select screen should show the currently selected character's hero traits. If the trait is locked, it should show a lock icon.
  Screen: Run setup - MRL-Survivors - language en
  Screenshot: shots/2026-12-03_225057.png
- [22:53:34] Each consumable should have an up and down arrow to change the amount the player wants to purchase and the ability to type in the number they wish to purchase.
  Screen: PC - desktop - window: Royal Parlor - language en
  Screenshot: shots/2026-12-03_225334.png
- [22:56:09] I want a debug menu during the run that allows me to adjust enemy health scaling on the fly. It should allow me to set health scaling at time based intervals. The debug menu should also have a section that carries each enemy relevant to the current map, so that I can adjust that enemies base health and spawn density.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 00:07, level 3 - language en
  Screenshot: shots/2026-12-03_225609.png
- [22:59:56] The blood ritual event needs to be reworked. Currenly it is too difficult to kill enemies inside of the circle because the player character is always attacking and killing enemies before they enter the circle. We need to discuss ideas for how to make it flow better and be more interesting.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 01:40, level 7 - event Blood Ritual (active) - language en
  Screenshot: shots/2026-12-03_225956.png
- [23:11:24] There needs to be better health sustain. We should discuss ways to do this.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 10:02, level 37 - results screen - boss fight - at a Camp (alert) - language en
  Screenshot: shots/2026-12-03_231124.png
- [23:12:46] When banishing a card on the level up screen, the card should be crossed out and say "BANISHED!" across it, instead of it disappearing from the UI. It still should reroll when using a reroll consumable.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 00:05, level 2 - level-up menu open - language en
  Screenshot: shots/2026-12-03_231246.png
- [23:41:47] The blue ghost enemies that teleport on you might need to be toned down.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 07:49, level 27 - results screen - at a Stronghold (alert) - language en
  Screenshot: shots/2026-12-03_234147.png

## Session 2026-12-04 04:25:45

- [03:39:32] Events (58c, 58d)
  1. It's definitely too much. For how powerful the reward is for clearing an event, they hardly feel optional. This leaves me feeling less like I can plan my route and more like I'm just reacting to events popping off while hoping I can clear a nearby camp in the vicinity.
  
  2. The map doesn't necessarily feel crowded but again, it's a pacing issue that clashes with the thought of planning a route early in a run. It might be better to determine at the start of the run where events will take place, with a vague indication on the map of when they will pop off rather than an informative timer. It might also feel better if there was some decorative terrain to put in where the event will take place if we go the route of predetermined areas. I think this would help the player to plan a route for the run but not know truly if the plan will work with the vague timer information.
  
  3. It's not something I really think about to be honest. I just do the content that the game is providing me. I think with the new variations, if we limit the amount of events per run to below the total number of events, the run to run player experience will feel better.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 02:32, level 8 - event Champion Hunt (idle) - language en
  Screenshot: shots/2026-12-04_033932.png
- [03:49:32] Chests (58e)
  4. For a player power perspective, it is better. Without the pick of three traits, the player is left to a random reward which adds variation. I lean towards pick of three for the weapon traits as it allows a player to put a build together during the run, where they are able to choose weapon traits that synergize with the level up stats they've been taking. I do like variation in runs however, so event weapon traits being randomly selected seems appropriate, those traits already spice the run up enough.
  5. Roughly 13, fairly easily, which feels a bit too high.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 02:33, level 8 - pause menu open - event Champion Hunt (idle) - language en
  Screenshot: shots/2026-12-04_034932.png
- [04:05:40] Vault Elite (58h)
  6. They read differently and are easy enough to spot. I think they only need a map marker and no map edge indicator. They should have a special message popup for when they spawn however.
  7. I think it would be better to take them off the timer and instead have one spawn after the player clears half (rounded down) of the camps of any given size, as in one spawns after half of the small camps are cleared, one is spawned when half the medium sized camps are cleared, and again for half the large camps being cleared.
  8. They feel tough enough compared to a normal elite. Rather appropriate difficulty for the reward.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 10:11, level 37 - results screen - boss fight - language en
  Screenshot: shots/2026-12-04_040540.png
- [04:10:00] Weapon levels (61)
  9. It doesn't feel right at all. I would rather see them removed from that and put solely on elites. Elites themselves should be increased and maybe not just via a timer. Or another source for weapon levels needs to be what happens.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 10:11, level 37 - results screen - boss fight - language en
  Screenshot: shots/2026-12-04_041000.png
- [04:12:18] Smaller built items I haven't seen in-game
  10. 55. it's easy to find the stats and traits page but it is not easy to read by any means. We may have to create an action rpg style character sheet like Path of Exile to display this type of stat information in a human readable manner.
  
  11. 56 and 70. yes and yes. i just found a bug however where the level up screen does not close when you click continue, so I am stuck with it on my screen for the remainer of the run until i die or exit. on top of that, i can still click reroll, which does nothing except clear all of the banished cards and replace them with nothing. I am still stuck in the level up screen after doing the reroll button.
  
  
  12. 59. if by camps penants you mean the indicators that an enemy is tied to a camp, then no. otherwise, i'm unsure of what you mean with this question.
  
  13. 71. it's fair now, i'm not just eating random damage without knowing why.
  
  14. 62 and 67. the new debug stuff works. I am able to tune enemies on the fly, though it only changes newly spawned enemies as far as i can tell.
  
  15. 63 to 66. Yes, the start run page is clear but the stats page has similar issues to the stats being in the pause menu, it's just a giant wall-of-text that is hard to look at. Yes, these popup windows work as expected and are clear to read. As a side note for the start run menu, things could be centered or more symmetrical is maybe a better word. For example, the consumables could be made to mirror how the hero traits are lined up, rather than against the far right portion of the screen.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 00:01, level 1 - pause_stats open - language en
  Screenshot: shots/2026-12-04_041218.png

## Session 2026-12-04 04:38:26

- [04:38:21] When I hover the hero trait, i get a long semi transparent dark box filled with a long single line of text that describes the trait rather than a carefully created tooltip popup on mouse hover.
  Screen: Run setup - MRL-Survivors - language en
  Screenshot: shots/2026-12-04_043821.png

## Session 2026-12-04 06:44:01

- [06:16:19] 74 and 75: Vault elites spawning: I think it would be better to tie the spawn of the vault elite to a randomly selected enemy camp of each size rather than at half completion. The pick of 3 event traits feels good though.
  
  Elites: The number of elites feels good.
  Screen: Run - Test Lab, Moonlit Meadow, 01:42, level 7 - map open - at a Camp (cleared) - language en
  Screenshot: shots/2026-12-04_061619.png
- [06:21:11] 78: The red camp guard ring seems fine.
  Screen: Run - Test Lab, Moonlit Meadow, 03:51, level 14 - level-up menu open - at a Outpost (cleared) - language en
  Screenshot: shots/2026-12-04_062111.png
- [06:30:37] Trait Count: I ended the first run at 8 traits. I don't know if there's any way to see what event traits I acquired during a run, so that number is uncertain.
  Screen: Run - Test Lab, Moonlit Meadow, 10:51, level 44 - results screen - boss fight - at a Stronghold (cleared) - language en
  Screenshot: shots/2026-12-04_063037.png
- [06:35:02] 72. I was sort of able to plan a route with the m:ss-m:ss hint but it will take a bit to adjust to utilizing this information. I think it's the right direction though. The map overlay information is a bit too much though, I would prefer if it just had the timer hint underneath the map icon without the text explaining what event it was.
  
  3-4 events feels like a good amount.
  
  The sites do only show once explored or when they actually start, which feels good. You can plan around the event sites that you are aware of and then have to make a decision on whether or not you go for one that suddenly shows up in the fog of war because it spawned.
  Screen: Run - Test Lab, Moonlit Meadow, 10:51, level 44 - results screen - boss fight - at a Stronghold (cleared) - language en
  Screenshot: shots/2026-12-04_063502.png

## Session 2026-12-04 21:30:53

- [13:50:54] Event display on the overlay map shouldn't have text.
  Screen: Run - Test Lab, Moonlit Meadow, 01:26, level 7 - language en
  Screenshot: shots/2026-12-04_135054.png
- [13:58:33] In the gameplay debug-tuning menu, the enemy section should include global density of enemies. It may be better to spawn enemies as packs rather than individuals (with the ability to still spawn one).
  Screen: Run - Test Lab, Moonlit Meadow, 05:08, level 19 - level-up menu open - debug menu open - language en
  Screenshot: shots/2026-12-04_135833.png
- [14:03:35] The gameplay debug-tuning menu should have a visual line graph where I can change health scaling. It should probably have its own subtab. The health scaling should carry over between runs so that we can include this data into live gameplay.
  Screen: Run - Test Lab, Moonlit Meadow, 06:50, level 27 - level-up menu open - at a Stronghold (alert) - debug menu open - language en
  Screenshot: shots/2026-12-04_140335.png
- [14:04:35] Stronghold's remain uncleared after the mini boss dies.
  Screen: Run - Test Lab, Moonlit Meadow, 07:12, level 28 - event Blood Ritual: Sacrifice (idle) - at a Stronghold (cleared) - language en
  Screenshot: shots/2026-12-04_140435.png
- [14:05:34] There should be a tutorial teaching the player about how the run consumables work and what they're good for.
  Screen: Run - Test Lab, Moonlit Meadow, 07:44, level 30 - event Blood Ritual: Sacrifice (idle) - language en
  Screenshot: shots/2026-12-04_140534.png
- [14:10:05] Enemy health approaching 3x by the end of the run feels alright. Just need to smooth it. Elites/champions/bosses/ whatever modified enemies should have more of a health multiplier.
  Screen: Run - Test Lab, Moonlit Meadow, 09:57, level 40 - level-up menu open - language en
  Screenshot: shots/2026-12-04_141005.png

## Session 2026-12-05 00:43:45

- [23:43:36] The false load screen should have some sort of computer boot up sound effects.
  Screen: PC - boot - language en
  Screenshot: shots/2026-12-04_234336.png
- [23:45:07] During a tutorial, I lose the ability to type into feedback notes but can at least open the feedback notes menu.
  Screen: PC - desktop - language en
  Screenshot: shots/2026-12-04_234507.png
- [23:45:38] The skip all tutorials checkbox is too difficult to see that it's a checkbox if it's unchecked.
  Screen: PC - desktop - language en
  Screenshot: shots/2026-12-04_234538.png
- [23:48:12] Insetad of saying around m:ss-m:ss for an event, it should have a small hourglass symbol instead of the word "around". Hourglass symbol m:ss-m:ss.
  Screen: Run - Test Lab, Moonlit Meadow, 01:11, level 4 - map open - language en
  Screenshot: shots/2026-12-04_234812.png
- [00:18:45] I need a way to disable hero traits so that I can more easily test a fresh character run. At the moment, at the moment, it is too easy to unlock all of a hero's traits.
  Screen: Run - Test Lab, Moonlit Meadow, 00:21, level 3 - language en
  Screenshot: shots/2026-12-05_001845.png
- [00:26:37] The equipment menu doesn't need to tell me the last thing that I equipped. Example, in pink is says now wearing Fleetstep Boots.
  Screen: PC - desktop - window: Equipment - language en
  Screenshot: shots/2026-12-05_002637.png
- [00:32:45] It takes too long for the initial packs of enemies to spawn.
  Screen: Run - Test Lab, Moonlit Meadow, 00:28, level 3 - language en
  Screenshot: shots/2026-12-05_003245.png
- [00:42:22] The base freeze duration is too short. Weaker enemies tend to die faster than cryo can build up, it may need some form of rework to take damage to enemy health ratio into consideration when applying cryo, where a hit that deals a considerable amount of the enemy's total health adds more cryo.
  Screen: Run - Test Lab, Moonlit Meadow, 06:26, level 20 - event Burn the Nests: Guarded (idle) - at a Garrison (alert) - language en
  Screenshot: shots/2026-12-05_004222.png

## Session 2026-12-05 06:16:12

- [06:12:53] The trait icons on the left side of the screen should have an arrow that collapses/opens the hud display for them.
  Screen: Run - MRL-Survivors, Moonlit Meadow, 00:10, level 2 - tutorial step first_run - language en
  Screenshot: shots/2026-12-05_061253.png
- [06:16:07] I opened the quests app earlier than the timed daisy tutorial but it didn't trigger the quest tutorial.
  Screen: PC - desktop - window: Quests - tutorial step eq_wait - language en
  Screenshot: shots/2026-12-05_061607.png

## Session 2026-12-05 06:36:21

- [06:36:04] The tutorial gets stuck on open the quests app. After opening the app, the tutorial hangs.
  Screen: PC - desktop - window: Quests - tutorial step q_app - language en
  Screenshot: shots/2026-12-05_063604.png

## Session 2026-12-07 01:52:29

- [01:50:19] Light the Beacon: Two Beacons
  The event is impossible to finish because the beacon drain happens even after a filled beacon is stepped away from. A filled beacon should be locked in for several seconds before draining again.
  Screen: Run - Test Lab, Moonlit Meadow, 08:24, level 27 - event Light the Beacon: Two Beacons (active) - language en
  Screenshot: shots/2026-12-07_015019.png

## Session 2026-12-07 02:58:23  (recovered after the game closed unexpectedly)

- [02:33:30] I cannot see the checkbox for skip all tutorials when it is unchecked. Show an empty box, similar to what is shown when there it is checked.
  Screen: PC - desktop - tutorial step parley_icon - language en
  Screenshot: shots/2026-12-07_023330.png

## Session 2026-12-07 04:06:11

- [02:33:30] I cannot see the checkbox for skip all tutorials when it is unchecked. Show an empty box, similar to what is shown when there it is checked.
  Screen: PC - desktop - tutorial step parley_icon - language en
  Screenshot: shots/2026-12-07_023330.png

## Session 2026-12-07 04:32:20

- [04:28:10] blood ritual: pulse needs a larger area and waves to spawn faster. also they should be stronger enemies.
  Screen: Run - Test Lab, Moonlit Meadow, 06:51, level 28 - level-up menu open - event Blood Ritual: Pulse (active) - language en
  Screenshot: shots/2026-12-07_042810.png

## Session 2026-12-07 05:13:39

- [05:03:47] The light the beacon: two beacons needs a better indicator that the beacon is filled. Perhaps an audio queue as well as the beacon visual itself glowing, or being dim initially and lighting up to full.
  Screen: Run - Test Lab, Moonlit Meadow, 03:00, level 11 - event Light the Beacon: Two Beacons (active) - language en
  Screenshot: shots/2026-12-07_050347.png
- [05:12:56] Not getting a third weapon makes weapon chests post maxing out the first two weapons pointless.
  Screen: Run - Test Lab, Moonlit Meadow, 09:43, level 31 - language en
  Screenshot: shots/2026-12-07_051256.png

## Session 2026-12-07 05:15:57

- [05:15:54] Weapon traits is a top priority.
  Screen: PC - disclaimer - language en
  Screenshot: shots/2026-12-07_051554.png

## Session 2026-12-30 10:20:11

- [10:05:31] the slime girls are facing the wrong direction to their movement.
  Screen: Run - Test Lab, Moonlit Meadow, 00:28, level 4 - language en
  Screenshot: shots/2026-12-30_100531.png
- [10:07:48] i don't understand what's on top of the goblin chieftan's sprite. it looks like a small metal helmet or something.
  Screen: Run - Test Lab, Moonlit Meadow, 01:49, level 8 - event Light the Beacon: Two Beacons (idle) - language en
  Screenshot: shots/2026-12-30_100748.png
- [10:14:00] the offset for the miniboss at this camp when they are flipped is way off. also they are facing the wrong direction for their movement direction.
  Screen: Run - Test Lab, Moonlit Meadow, 05:54, level 19 - event Bounty Hunt: Retinue (idle) - at a Garrison (alert) - language en
  Screenshot: shots/2026-12-30_101400.png

## Session 2026-12-30 20:18:04

- [20:12:14] Vixen's size is a bit too big now.
  Screen: Run - Test Lab, Moonlit Meadow, 06:12, level 22 - event Blood Ritual: Sacrifice (idle) - language en
  Screenshot: shots/2026-12-30_201214.png
- [20:13:39] The overlay map legend should be off to the side, where the minimap usually is when the overlay isn't on, and condensed into a box.
  Screen: Run - Test Lab, Moonlit Meadow, 06:49, level 25 - map open - event Light the Beacon: Drifting (idle) - language en
  Screenshot: shots/2026-12-30_201339.png

## Session 2026-12-31 04:40:39

- [04:04:34] the new objects that fill up the first level should have collision.
  Screen: Run - Test Lab, Moonlit Meadow, 00:12, level 2 - language en
  Screenshot: shots/2026-12-31_040434.png
- [04:05:21] the playground equipment that animates should be extremely slow animations with less movement. there is no one using the equipment so it should just be something like the wind that is making them sway a bit.
  Screen: Run - Test Lab, Moonlit Meadow, 00:19, level 2 - language en
  Screenshot: shots/2026-12-31_040521.png
- [04:05:46] the slide on the playground looks super weird and needs more iteration.
  Screen: Run - Test Lab, Moonlit Meadow, 00:26, level 2 - language en
  Screenshot: shots/2026-12-31_040546.png
- [04:06:38] the manhole covers or whatever these area on the sidewalk area should be changed. they don't look like manhole's or they maybe need a lid because they look like they are open. the manhole's should also not spawn near each other and should be centered on the walkways.
  Screen: Run - Test Lab, Moonlit Meadow, 00:29, level 2 - language en
  Screenshot: shots/2026-12-31_040638.png
- [04:07:36] the enemy camps need to be an artstyle pass to make them fit in better.
  Screen: Run - Test Lab, Moonlit Meadow, 00:51, level 5 - at a Outpost (cleared) - language en
  Screenshot: shots/2026-12-31_040736.png
- [04:08:32] there are too many playgrounds and potentially restrooms. they should be less common landmarkers.
  Screen: Run - Test Lab, Moonlit Meadow, 01:08, level 6 - map open - language en
  Screenshot: shots/2026-12-31_040832.png
- [04:09:16] the weapon choice from a chest should just say Weapon rather than new weapon and we need a better term than hero package to go here.
  Screen: Run - Test Lab, Moonlit Meadow, 01:17, level 6 - chest open - at a Outpost (cleared) - language en
  Screenshot: shots/2026-12-31_040916.png
- [04:13:25] you should be able to use reroll tokens at the weapon selection. it should also be more than one choice, but this gives me an idea to add challege quests to guarantee a second choice. there should be a chance of an extra choice from better chests. we should also design quests that eventually lead to unlocking all weapons into the drop pool and then only having a small amount of weapons available as drops at the start. we should plan that out.
  Screen: Run - Test Lab, Moonlit Meadow, 01:17, level 6 - chest open - at a Outpost (cleared) - language en
  Screenshot: shots/2026-12-31_041325.png
- [04:14:00] the enemy camps should not overlap these sorts of landmark areas in the park. the water fountain is colliding with the camp.
  Screen: Run - Test Lab, Moonlit Meadow, 01:22, level 6 - at a Outpost (cleared) - language en
  Screenshot: shots/2026-12-31_041400.png
- [04:16:11] the health bar on the minibosses needs to be adjusted so that it's not overlapping the sprite.
  Screen: Run - Test Lab, Moonlit Meadow, 02:11, level 9 - event Blood Ritual: Pulse (idle) - at a Garrison (alert) - language en
  Screenshot: shots/2026-12-31_041611.png
- [04:18:01] vault guardians shouldn't spawn so close to the base that spawns them.
  Screen: Run - Test Lab, Moonlit Meadow, 03:06, level 13 - event Blood Ritual: Pulse (idle) - at a Stronghold (cleared) - language en
  Screenshot: shots/2026-12-31_041801.png
- [04:18:42] the random traits acquired from the new chests are missing the description of what they are providing the player.
  Screen: Run - Test Lab, Moonlit Meadow, 03:08, level 13 - chest open - event Blood Ritual: Pulse (idle) - language en
  Screenshot: shots/2026-12-31_041842.png
- [04:24:42] tab shouldn't change the selection highlight in the level up screen.
  Screen: Run - Test Lab, Moonlit Meadow, 06:29, level 28 - level-up menu open - at a Garrison (cleared) - language en
  Screenshot: shots/2026-12-31_042442.png
- [04:34:21] there's a weird bug where standing where I am at (an enemy camp entrance), the enemies all path away from me and seem to clump up in the corner that they're standing at.
  Screen: Run - Test Lab, Moonlit Meadow, 02:34, level 8 - event Bounty Hunt: Most Wanted (idle) - at a Outpost (cleared) - tutorial step eq_wait - language en
  Screenshot: shots/2026-12-31_043421.png
