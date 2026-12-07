# Offline Support & Caching

**Mechanism:** `SharedPreferences` + `connectivity_plus`, and files for map tiles

---

## Connectivity Detection

Every screen that fetches remote data first checks for internet connectivity. If offline:
- Loads data from local cache
- Shows an offline banner (zones, trails list, favorites and history)

---

## Cache Keys

| Key | Content |
|---|---|
| `auth_token` | JWT access token |
| `refresh_token` | JWT refresh token |
| `user` | User object (JSON) |
| `cached_zones` | All zones list |
| `cached_user_zones` | List of zone IDs owned by the user |
| `cached_trails_zone_{id}` | Trails for a specific zone |
| `cached_favorite_list` | The favorite trails last read, with their account id |
| `pending_favorites` | Favorite changes waiting to be confirmed |
| `pending_walks` | Finished walks waiting to be confirmed |
| `cached_walk_history` | Completed walks last read, for the Profile totals |
| `pending_reviews` | Trail reviews waiting to be confirmed |
| `cached_profile_picture` | Address of the profile picture, with its account id |

Only a successful `GET /user/zones/` replaces `cached_user_zones`. When that request
doesn't succeed, even online, the zones list shows the saved ones.

Signing out removes both tokens, `user`, `cached_user_zones`, `cached_walk_history`,
`cached_profile_picture`, `cached_favorite_list` and the `cached_trails_zone_{id}` lists, which belong to the account. It happens from the Logout
button, or at startup when the API rejects the session. Being offline never signs out.

---

## Pending Favorites Sync

Handled by `lib/views/helpers/favorites_store.dart`.

1. Every change is first written to `pending_favorites` as
   `{"trail_id", "favorite", "user_id"}`; only the latest choice per trail is kept.
2. It is sent at once when online, and otherwise when a trail list is next opened or
   refreshed online, before the list is fetched.
3. `POST /trails/` only flips a favorite, so the app compares the `is_favorite` in the
   reply with the wanted state and sends once more if they differ.
4. A change is removed when the API confirms it. It stays after a lost connection, a
   server error or an unexpected reply, and while the user has to sign in again (an
   expired token is renewed first).
5. A change the API refuses (for example, a removed trail) is dropped.
6. Only the signed-in account's changes are sent and shown.

Changes queued by earlier versions have no `favorite` or `user_id`; each is sent once.

---

## Pending Walks Sync

Handled by `lib/views/helpers/walk_store.dart`.

1. A finished walk is first written to `pending_walks`, with its start and end times, a
   `client_uuid` and the `user_id`.
2. It is sent at once, and otherwise when the app opens or is resumed, or the phone
   reports a connection. Nothing is sent while the app is closed.
3. Each walk is one `POST /users/{id}/history/`. If an earlier attempt already created
   the record, the API answers 200 and the app sends the details again with `PATCH`.
4. A rating or comment published afterwards replaces the waiting walk, or queues it again, so
   it reaches the same record.
5. A walk is removed when the API confirms it, unless it changed while being sent. It
   stays after a lost connection, a server error or an unexpected reply, and while the
   user has to sign in again.
6. A walk the API refuses is kept, marked as refused, and not sent again on its own.
7. Waiting and refused walks survive signing out, and only their own account sends them.

A walk is only kept once it is finished, so one in progress is lost if the app closes.

### Telling the user

After a walk ends, or gains a rating or comment, `walk_save_notice.dart` shows a message if
it is not saved.

| Outcome | Message | Offers |
|---|---|---|
| Waiting to be sent | Disappears on its own | Retry |
| Refused by the API | Stays until closed | Retry, and a notice on Profile |
| Not stored on the phone | Stays until closed | Retry, while the walk is held in memory |

The Profile notice lists each refused walk, to retry or to discard after confirming.

---

## Pending Reviews Sync

Handled by `lib/views/helpers/review_store.dart`.

1. A published review is first written to `pending_reviews` with the trail and `user_id`.
2. It is sent at once, and otherwise when the app opens or is resumed, or the phone
   reports a connection.
3. It is removed when the API confirms it, or answers 409 `already_reviewed`, so it is
   published once even if a reply is lost. A review being published from the completion
   screen is not sent a second time by this sync.
4. It stays after a lost connection, a server error or an unexpected reply, and while the
   user has to sign in again.
5. A review the API refuses is dropped. The completion screen says so if it is still open.
6. Waiting reviews survive signing out, and only their own account sends them.

---

## Offline Maps

Handled by `lib/views/context/offline_maps.dart`.

- A trail's map is downloaded from its details screen, and listed and deleted in
  Profile > Manage offline maps.
- Imagery is DGT Ortofotos 2025 (CC BY 4.0, mainland Portugal only), from its WMS. Esri and
  OpenStreetMap do not allow keeping their tiles, so they are never downloaded.
- Zooms 12 to 18, within 250 m of the path (`helpers/offline_maps/tile_grid.dart`).
- Files are kept in `offline_maps/{trail id}/` in the application support folder, with a
  `manifest.json`. A download is written to `{trail id}.partial` and renamed once complete.
  A failed or cancelled one is removed, and so is one the app was closed during, at the
  next start.
- Each tile is tried up to three times. Anything but a JPEG fails the download.
- A download goes on after leaving the screen, but not while the app is suspended.
- A downloaded trail uses the DGT imagery online and offline. Tiles outside the download
  come from DGT when online and are blank offline. It never switches to OpenStreetMap.
- Downloads belong to the phone and survive signing out.

Known limits:
- If a trail's path changes, its download is not refreshed; delete and download it again.
- The files are not excluded from iCloud or Android backups.

### Before release

- Ask DGT whether the app may download tiles in bulk from its WMS. It publishes no rate
  limit or statement about this. If it may not, the tiles have to be built from DGT's
  files and hosted by the project.
