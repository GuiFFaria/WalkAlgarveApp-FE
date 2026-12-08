# Trails

**Files:**
- `lib/views/screens/trails_list_screen.dart`
- `lib/views/screens/trail_details_screen.dart`
- `lib/views/components/trail_card_widget.dart`

---

## Trails List

Displays all trails belonging to a specific zone:

- Fetches from `GET /trails/?zone={id}`
- Handles both plain JSON list and GeoJSON `features` array response formats
- Renews an expired access token before fetching, since the API returns no favorites
  to one. If it can't be renewed, the saved favorites are kept
- Sends waiting favorite changes before fetching, and shows the ones still waiting
- Pull-to-refresh support
- Offline fallback with cached data and an offline banner
- Header with a back button, the zone's name and the language switch
- Search by name in the current language, ignoring case and accents
- Filter icon in the header, with the number of active filters, opening a bottom sheet:
  difficulty, maximum distance and duration, circular or linear, bikes, and the sort
  order (distance by default; duration, difficulty or rating). Trails without the value
  go last, and are hidden by a filter on it
- Search, filters and sorting work on the loaded or saved list, last until the screen is
  closed and never change what is saved

---

## Trail Card Widget

Each trail is displayed as a card with:

- Cached network image, or a placeholder
- Trail name, distance (km), duration (hours), type, and difficulty. Missing facts are
  left out; the difficulties Easy, Moderate and Hard are translated
- **Heart button** for favoriting:
  - Toggles immediately in the UI (optimistic update) and in the saved list
  - Sends the change with `POST /trails/`, or keeps it for later (see
    [Offline Support](07_offline_support.md))
  - A change the API refuses is undone

---

## Trail Details

Full-screen detail view for a selected trail:

- Photo (300px) with a back button over it
- Scrolling panel with the name, four fact tiles (distance, duration, type, difficulty),
  a bike label (hidden when unknown), the review summary and the localized description
- **"View map" button** fixed at the bottom → opens Trail Map Screen

---

## Reviews

Handled by `lib/views/helpers/review_store.dart`. Each user has one public review per
trail: a rating of 1 to 5 and an optional comment of up to 500 characters. It can't be
edited or deleted.

### Publishing

The completion screen of a finished walk shows that the rating and comment are visible to
others, with **"Publish review"** (needs a star) and **"Not now"**.

- "Not now" publishes nothing and adds no rating or note to the walk
- Once the review is published or kept to be sent, both are also written onto the walk,
  which is what History shows. A refused review leaves the walk as it was
- Back navigation is blocked while the review is being sent
- A review that can't be sent yet is published later (see
  [Offline Support](07_offline_support.md))
- The form is hidden when the user already reviewed the trail or has a review waiting.
  If an earlier review couldn't be known and publishing gets `already_reviewed`, the
  screen says so and the walk is left as it was. A review sent later in the background
  gets the same answer quietly, keeping the earlier review

### Reading

- Trail Details shows the average and count from the trail's `average_rating` and
  `review_count`, and opens the reviews list. A list saved before reviews existed shows
  only a "Reviews" link
- The list (`lib/views/screens/trail_reviews/`) shows the average, the user's own review
  first, then the newest. The API returns at most 100, plus the user's own
- A list shorter than that updates the summary shown in Trail Details, and so does a
  review published from the completion screen
- Nothing is saved for offline reading
