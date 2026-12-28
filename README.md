# DebuffTimers

Track your debuffs on the current target and your own timed buffs in OctoWoW. Type `/dt` to choose which effects to watch.

## Version 2.2.9

Open `/dt` and select **Consumables** to enable reminders. Choose Monitor or Ignore when you use a recognized item. Set the warning time from 1 to 60 minutes, uncheck an item to pause monitoring, or click the minus button to remove it.

The addon remembers your choices per character and lists monitored items when you join a raid. Expiry warnings work solo, in parties, and in raids. Items that share a buff share one setting and show the last matched item name.

## Version 2.2.3

Switch targets and come back to see the time remaining on your debuffs. Timers keep counting down while you're away, and dismissed warnings stay dismissed. The addon checks that the effect is still visible before showing it again.

Target memory requires unit GUIDs and clears on zoning or UI reload. For full caster tracking, use SuperWoW and Nampower with `NP_EnableAuraCastEvents` enabled.

## Earlier updates

- 2.2.2 filters out debuffs applied by other players.
- 2.2.1 saves window positions between sessions.

See the [installation and settings guide](DebuffTimers/README.txt) for details.

## Publishing an update

Set `## Version:` in `DebuffTimers/DebuffTimers.toc` to a higher three-part version such as `2.2.4`. Push that change to `main` together with the finished addon files. GitHub Actions checks the ZIP, creates the matching tag (for example, `v2.2.4`) at that commit, and publishes a release with generated notes and `DebuffTimers-2.2.4.zip` attached.

Keep installable files inside `DebuffTimers/`. Changes without a version bump leave the current release alone. To retry, open **Actions → Release DebuffTimers → Run workflow** and select `main`. The workflow skips versions at or below the latest release and refuses to move an existing tag.
