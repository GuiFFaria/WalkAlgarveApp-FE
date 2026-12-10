# UI Components

---

## Custom AppBar (`custom_appbar_widget.dart`)

- Colors from the theme (`app_theme.dart`)
- Centered title
- Left: back button on screens opened above another screen
- Right: PT/EN language toggle flags

---

## Bottom Tab Bar (`app_tab_bar_widget.dart`)

Shown by `home_screen.dart`, the screen opened after login. Screens opened from a tab
cover the bar.

| Tab | Screen |
|---|---|
| Explore | Zones list |
| Favorites | Favorite trails, newest first; the heart removes one |
| History | "Coming soon" |
| Profile | Profile, with an entry to Settings ("Coming soon") |

---

## Trail Card (`trail_card_widget.dart`)

Used in the trails list. Shows photo, name, fact labels, and a heart button with offline queueing.

---

## Zone Card (`zone_card_widget.dart`)

Used in the zones list. Shows photo, name, municipality and locked/unlocked labels.

---

## Shared pieces of the browsing screens

| Component | Use |
|---|---|
| `photo_placeholder_widget.dart` | Missing or failing photo |
| `offline_banner_widget.dart` | List shown from saved data |
| `info_chip_widget.dart`, `zone_tags_widget.dart` | Rounded labels |
| `square_icon_button_widget.dart` | Back and filter buttons |
| `walk_save_notice.dart` | Message about a walk that is not saved |
| `empty_state_widget.dart` | Empty list |
| `language_switch_widget.dart` | PT/EN flags in headers and on the welcome screen |
| `screen_header_widget.dart` | Large screen title with controls |
| `centered_spinner_widget.dart` | Loading indicator in the middle of a screen |
| `app_snack_bar.dart` | `showAppSnackBar`, a message at the bottom of the screen |
| `stats_card_widget.dart` | A card with a row of (label, value) figures |
| `profile_option_widget.dart` | A tappable row of the profile menu |

Navigation goes through `lib/utils/app_routes.dart` (`pushScreen`, `replaceWithScreen`,
`pushScreenAndClear`) rather than a hand-built `MaterialPageRoute`.

---

## POI Info Popup (`lib/views/screens/trail_map/components/poi_info_popup.dart`)

Bottom sheet with About, Fauna, Flora, Geology and Messages tabs.
