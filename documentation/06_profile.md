# Profile

**File:** `lib/views/screens/profile_screen.dart`

---

## User Info

- Displays username and email loaded from `SharedPreferences`
- Profile picture with a camera icon for changing the photo (uses `image_picker`)

---

## Profile Picture

- The chosen photo is shrunk to at most 1024 px and sent to
  `POST /users/{id}/profile-picture/`, with a progress indicator over the avatar.
- When the upload fails or the phone is offline, a message says so and the previous photo
  stays. Failed uploads are not queued.
- The picture's address is read each time Profile opens, and saved per account so
  `cached_network_image` can show the photo offline.
- A new address replaces the saved one only after its image is in the cache: the picked
  file after an upload, a download otherwise. If that fails, the previous photo stays.
- An image that failed to load is tried again when the Profile tab is shown again.
- GIFs are refused with a message, as the API only accepts JPEG, PNG and WebP.

---

## Walk Totals

Total distance walked and total time, added up from the completed walks: those in the
user's history and those still waiting to be sent, each counted once.

- The history is read when Home opens and each time the Profile tab is opened.
- The last history read is saved, so the totals also show offline.
- A dash is shown until the history has been read at least once.
- Walks the API refused are left out.

---

## Unsaved Walks

A notice for each walk the API refused, with its date and distance, offers to retry it or
discard it. Discarding asks first, as it deletes the walk from the phone.

---

## Statistics (Placeholder)

Three more statistics still use hardcoded values:
- Favorites: 12
- Completed: 8
- Zones: 3

---

## Menu Options (Partially Implemented)

| Option | Status |
|---|---|
| Change Language | TODO |
| Change Password | TODO |
| Manage Offline Maps | Lists downloaded maps and deletes them |
| Trail History | TODO |

---

## Logout

- Red logout button at the bottom
- Calls `AuthProvider.logout()` → clears both tokens, the saved user, owned zones,
  trail lists and walk history
- Opens the Login screen
