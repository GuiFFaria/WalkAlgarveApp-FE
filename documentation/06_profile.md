# Profile

**File:** `lib/views/screens/profile_screen.dart`

---

## User Info

- Displays username and email loaded from `SharedPreferences`
- Profile picture with a camera icon for changing the photo (uses `image_picker`)
- Profile image upload to the backend is not yet implemented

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
| Manage Offline Maps | TODO |
| Trail History | TODO |

---

## Logout

- Red logout button at the bottom
- Calls `AuthProvider.logout()` → clears both tokens, the saved user, owned zones,
  trail lists and walk history
- Opens the Login screen
