# Local notifications

Two opt-in notifications, both off by default and stored per signed-in user
(`notify_badges_<id>`, `notify_weekly_<id>`), switched in Settings.

- **Badge**: `AchievementsProvider` reports each badge its unlock diff finds
  fresh; `NotificationsProvider.badgeUnlocked` shows it unless the app is open
  (the celebration covers that) and records it in `notified_badges_<id>` so it
  is announced once, and only after the system took it. While the choice is off
  the badge is recorded without a notification, so turning it on later does not
  announce what the user already knew.
- **Weekly summary**: Monday 09:00 device time, inexact, covering the previous
  Monday-Sunday (`WeeklySummaryWindow`). The distance is the completed walks
  that ended in that week (`WalkStore.distanceBetween`). It is rescheduled on
  start, resume, a saved walk and a language change, and not scheduled when the
  week has no completed walk.
- The summary is a one-shot notification, not a repeating one: it is scheduled
  for the next Monday only, and each start, resume, saved walk or language
  change replaces it. A user who never opens the app after one summary gets no
  further ones, as the distance would otherwise be stale.
- **Time zone**: read from the device again on each scheduling. If it can't be
  read nothing is scheduled, rather than a 09:00 in a guessed zone.
- **Permission**: asked on the first toggle-on through `permission_handler`;
  a refusal keeps the toggle off and links to the device settings. It is
  re-checked on resume.
- **Tap**: `NotificationRouter` opens the achievements (badge) or the trail
  history (summary), waiting for the splash screen on a cold start and
  dropping the tap if nobody is signed in.
- **Sign-out** (`AuthProvider.logout`, so also session expiry) makes
  `NotificationsProvider` cancel everything scheduled.

Code: `lib/views/helpers/notifications_service.dart` (logic),
`local_notifications_gateway.dart` (the plugin and permission),
`lib/views/context/notifications_provider.dart` (state).
