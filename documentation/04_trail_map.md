# Trail Map & Navigation

**File:** `lib/views/screens/trail_map/trail_map_screen.dart`

The most complex screen in the app. Provides an interactive map for navigating a trail in real time.

---

## Map Setup

- Uses `flutter_map`. With `ARCGIS_API_KEY` in `.env`, tiles are Esri World Imagery through
  ArcGIS Location Platform; without it, OpenStreetMap. Each shows its attribution in one
  line that expands on tap (`map_imagery.dart`): under the header before the walk, above the
  Finish button while walking, and back under the header while a point is open. The key is bundled with the app, as `.env` is an asset. - If several satellite tiles fail at once while online, the map switches to OpenStreetMap for that visit (`tile_failures.dart`)
- A trail with a downloaded map uses DGT imagery instead (see Offline Maps in
  `07_offline_support.md`)
- Trail path rendered as an **amber polyline** from GeoJSON coordinates
- Points reached are teal markers, the next one is white
- In the dark theme the tiles are dimmed
- Initial camera position centered on the trail's bounding box

---

## User Location

- Uses `geolocator` to track real-time GPS position
- User represented as a **blue dot** with a halo on the map
- From the first position of a walk the map stays centred on the user and turns north up.
  While a point is open, the user is drawn midway between the header and the point's sheet.
  Pinching and double-tap-and-drag still zoom; panning and rotating are off, as they would move the user off centre. Double-tap
  zoom is off on this map altogether
- Location updates trigger proximity checks against POIs

---

## Trail Start Confirmation

- On first load, a bottom sheet asks if the user wants to start the trail
- If confirmed: starts location tracking
- Back, or closing the sheet any other way, leaves the map without starting

---

## Header Card

A card beside the back button:
- Before the start: trail name, distance, duration, type and difficulty
- While walking: distance covered out of the total, a progress bar and the time elapsed

---

## Arrival at the End

Handled by `lib/views/screens/trail_map/controllers/arrival_detector.dart`.

- Positions are matched to the route in the order it is walked, up to 40 m away from it.
- The user must first be seen in the first fifth of the route (or its first 200 m).
- Arrival needs at least 80% of the route covered and a position within 30 m of the last
  route point, in the recorded direction only.
- When positions stop arriving, as with the phone locked, the search widens with the time
  that has passed (3 m/s), so a later position can catch up.
- A circular trail with no position between its start and its end is not detected.

On arrival the walk is saved as completed and the completion screen replaces the map. It
shows distance, duration and points visited, and takes an optional rating and note,
saved privately in the walk's history record.

---

## Finishing a Walk Early

The Finish trail button opens a sheet to confirm. Confirming saves the walk as not
completed, without asking for a rating, and closes the map without waiting for the
server. Going back, or closing the sheet, keeps the walk running. See Pending Walks Sync
in `07_offline_support.md`.

---

## Leaving the Map

During a walk, the back button on the map and the phone's back button open the same
sheet as Finish trail. The iOS back swipe is turned off until the walk ends. Before the
start, leaving asks nothing.
