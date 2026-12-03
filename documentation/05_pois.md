# Points of Interest (POIs)

**Files:**
- `lib/views/screens/trail_map_screen.dart`
- `lib/views/components/poi_info_popup.dart`

---

## POI Markers

- POIs are fetched as part of the trail GeoJSON data
- Each POI is displayed as a labeled marker on the map (A, B, C, …)
- POIs are sorted by distance from the trail's starting point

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
| **Messages** | Notes typed by the user, kept only while the sheet is open on that point |

- Name and content follow the app language (`properties.translations[]`); a tab without
  content says so
- Animated slide-up entrance from the bottom of the screen
