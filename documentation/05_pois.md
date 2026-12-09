# Points of Interest (POIs)

**Files:**
- `lib/views/screens/trail_map_screen.dart`
- `lib/views/screens/trail_map/components/poi_info_popup.dart`

---

## POI Markers

- POIs are fetched as part of the trail GeoJSON data
- Revealed POIs are displayed as labeled markers on the map (A, B, C, …)
- POIs are sorted by distance from the trail's starting point
- A walk starts with the first two markers. Reaching a point reveals the one after it,
  and the points already revealed stay on the map

---

## Proximity Detection

- When the user's GPS position is within **25 meters** of a POI, that POI becomes "active"
- The POI info popup slides up from the bottom of the screen automatically
- Tapping a POI marker also opens the popup
- An open popup stays on its point while in reach, even if other points are too
- Leaving the radius closes it. A popup closed by hand stays closed until the user
  leaves that point's radius; tapping the marker reopens it

---

## POI Info Popup

A bottom sheet (`poi_info_popup.dart`) headed by the point's marker letter, its name and a
close button, with five tabs. It always opens on About.

| Tab | Content |
|---|---|
| **About** | Description of the point |
| **Fauna** | Animal species found near this POI |
| **Flora** | Plant species found near this POI |
| **Geology** | Geological features of the area |
| **Messages** | Messages saved on the server for this point, newest first, and an input to add one |

- Messages (`data/stores/poi_messages_store.dart`, `GET`/`POST /pois/{id}/messages/`)
  are read when the tab is opened and are not cached or queued: both need a connection.
  A message has up to 500 characters, and the typed text stays if sending fails
- Name and content follow the app language (`properties.translations[]`); a tab without
  content says so
- Animated slide-up entrance from the bottom of the screen
