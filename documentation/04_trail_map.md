# Trail Map & Navigation

**File:** `lib/views/screens/trail_map_screen.dart`

The most complex screen in the app. Provides an interactive map for navigating a trail in real time.

---

## Map Setup

- Uses `flutter_map` with OpenStreetMap tile layer
- Trail path rendered as a **blue polyline** from GeoJSON coordinates
- Initial camera position centered on the trail's bounding box

---

## User Location

- Uses `geolocator` to track real-time GPS position
- User represented as a **red dot** on the map
- Location updates trigger proximity checks against POIs

---

## Trail Start Confirmation

- On first load, shows a confirmation dialog asking if the user wants to start the trail
- If confirmed: starts location tracking
- If declined: map is still viewable without active tracking

---

## Header Info Chips

Fixed header at the top of the map showing:
- Distance, Duration, Trail Type, Difficulty

A back button sits below the header.

---

## Arrival at the End

Handled by `lib/views/screens/trail_map/arrival_detector.dart`.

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

The Finish Trail button opens a sheet to confirm. Confirming saves the walk as not
completed, without asking for a rating, and closes the map without waiting for the
server. Going back, or closing the sheet, keeps the walk running. See Pending Walks Sync
in `07_offline_support.md`.

---

## Leaving the Map

During a walk, the back button on the map and the phone's back button open the same
sheet as Finish Trail. The iOS back swipe is turned off until the walk ends. Before the
start, leaving asks nothing.
