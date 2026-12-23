Debuff Timers 2.2.3 | English OctoWoW 1.12 | Standalone

Install
Close the game. Replace the DebuffTimers folder in Interface/AddOns. Check
that Interface/AddOns/DebuffTimers/DebuffTimers.toc is directly inside it.
Disable OctoTimers if present. For full caster tracking, use SuperWoW and
Nampower with NP_EnableAuraCastEvents enabled. No other addon is required.
Settings are per character. Existing selections are retained. New entries
start unchecked unless previously selected as custom timers of the same name.

Window positions
Use /dt and Test to show both windows. Unlock them and drag each into place.
Positions save when you release the mouse and persist after normal logout
or /console reloadui. Locking is optional. Each character has separate
positions shared across all its profiles. Older warning coordinates carry
over. Set the timer position once after upgrading from 2.1.

Watch profiles
Open /dt. The name between the arrows is your active profile. On upgrade,
Default contains your old selections. Click Profiles and type a name.
New creates an empty watch list. Copy duplicates your current selections.
Rename changes the current name. Delete requires a second click and always
leaves at least one profile. Selections save automatically per character.
Switch with the arrows or /dt profile Feral. Use /dt profile to list names.
Switch manually when changing specs. Talents still update automatically.
Window settings and the custom spell catalog are shared across profiles.
Removing a custom spell removes it from every profile for this character.

Controls
Open /dt or /debufftimers. All and None apply to the class list. "(self)"
tracks the player's own visible timed buffs. Other entries use the current
hostile target. Test previews the layout out of combat without changing spells.
Drag either unlocked header to move it. Reset Position resets the warning.
The timer lock hides the header. Open /dt to unlock it. Warnings at five
seconds or less can be cleared until a new application or refresh.
Use Timer and Warning for independent widths, or /dt width 85 and /dt warning 85.
The two color buttons adjust the backgrounds. Transparent, Restore and Reset
apply only to the corresponding background. The width range is 50 to 150%.
Custom enemy example: /dt add 12 Example Name or /dt remove Example Name.
Then use /console reloadui. Enter the exact English name, up to 26 characters.
Maximum 32 rows per class including built-ins. Durations range from 1 to 600s.

Class notes
149 built-in choices across all nine classes. Talent ranks are checked on login,
spell and talent changes, and every five seconds. New enemy applications use
updated ranks. Passive damage bonuses and cooldowns do not extend timers.

Druid (18) - Brutal Impact extends Bash and the stun part of Pounce. Pounce
Bleed takes priority while visible. Carnage checks landed Ferocious Bites.
A five-point Bite at rank 2 refreshes tracked Rake and Rip. Otherwise a bonus
combo point after spending suggests a proc. A one-point Bite may be ambiguous.
Tiger's Fury and other self buffs use client time including talent modifiers.

Hunter (20) - Trap Mastery adjusts Freezing and Frost Trap. Planning Ahead
requires a recorded trap cast at least five seconds before triggering. Stinging
Nettle uses a shorter Serpent Sting after a detected Mongoose Bite or fire trap.
Eligible ranged critical hits refresh visible Piercing Shots. Watch Improved
Wing Clip, Improved Concussive Shot and Intimidation as separate procs.

Mage (16) - Permafrost extends Frostbolt, Cone of Cold, armor chills and
Improved Blizzard. IceStorm texture separates Blizzard from armor. Both armor
chills share an icon, so Ice Armor takes priority. Full-rank Winter's Chill
and Fire Vulnerability use eligible hits to estimate refreshes at cap.
Lower ranks rely on observed stacks and messages. Fire crits can refresh
visible Ignite. Fireball duration uses the highest learned rank.

Paladin (11) - Light and Wisdom use Lasting Judgement if the talent is present.
Melee hits and Holy/Crusader Strike estimate refreshes of visible Judgements.
Track Zeal, Vengeance, Holy Might and Hand of Freedom on yourself.

Priest (15) - Improved Shadow Word: Pain extends each new application.
Shadow Weaving tracks visible stacks and estimates refreshes from selected
Shadow hits. Renew, Spirit Tap and Power Infusion use your own buff time.

Rogue (19) - Taste for Blood extends Rupture. Improved Gouge extends Gouge.
Kidney Shot uses spell rank and recent combo points. Deadly and Corrosive
Poison track visible stacks. Self buffs include Slice and Dice and Flourish.

Shaman (15) - A landed Molten Blast refreshes visible Flame Shock. The
Improved Molten Blast talent modifies damage, not duration. Totemic Slam
also recognizes Concussion. Includes Earthquake, Hex, shields, Bloodlust,
Flurry, Elemental Mastery, Elemental Devastation and Clearcasting.

Warlock (18) - Rapid Deterioration estimates a 3% or 6% effective speed
increase for Agony, Corruption and Siphon Life. External haste is not
available. Visible Dark Harvest accelerates the three timers while observed.
Includes Aftermath, Pyroclasm, Shadow Vulnerability and Shadow Trance.

Warrior (17) - Booming Voice extends Demoralizing Shout. Physical critical
hits can refresh visible Deep Wounds. Includes Revenge Stun, Shield Bash
silence, Improved Pummel slow, Mortal Strike and Sunder Armor stacks.

Accuracy limits
Only the current target shows enemy timers and warnings. With unit GUIDs,
switching targets preserves your deadlines and dismissed warnings. Returning
checks that each effect is still visible and has time left. Memory clears
on entering the world or reloading the UI. Without GUIDs, changing targets
clears timers to avoid confusing enemies with the same name.
A new cast of the same effect by someone else
clears the timer, even if both copies can coexist. The client reports
some durations directly. Others use the estimates described above.
Without caster events, only explicit personal combat messages can start
enemy timers. Effects with no such message may be missed. Player buffs
and interrupt lockouts are tracked separately. Tested with simulated events.
