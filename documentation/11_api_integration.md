# API Integration

**Base URL:** Loaded from `.env` via `flutter_dotenv`, read in one place: `lib/services/api_client.dart` (`apiUri`, `apiTimeout`, `authHeaders`). Stores and the repositories in `lib/data/` build requests through it; screens make no HTTP calls.

---

## Endpoints

| Method | Endpoint | Auth | Purpose |
|---|---|---|---|
| POST | `/auth/login/` | No | Login |
| POST | `/auth/register/` | No | Register |
| POST | `/auth/token/refresh/` | No | Refresh JWT |
| GET | `/zones/` | No | All zones |
| GET | `/user/zones/` | Bearer | User-owned zones |
| POST | `/zones/{id}/unlock/` | Bearer | Grant a zone to the user |
| GET | `/trails/?zone={id}` | Optional | Trails in a zone |
| POST | `/trails/` | Bearer | Toggle favorite |
| GET | `/trails/{id}/reviews/` | Optional | Reviews of a trail |
| POST | `/trails/{id}/reviews/` | Bearer | Publish a review |
| GET | `/user/favorites/` | Bearer | Favorite trails, newest favorite first |
| GET | `/users/{id}/history/` | Bearer | Walk history, for the Profile totals |
| POST | `/users/{id}/history/` | Bearer | Save a finished walk |
| PATCH | `/users/{id}/history/{history_id}/` | Bearer | Add a rating to a saved walk, or resend it |

---

## Token Handling

- Access token is cleaned before use (strips extra quotes/spaces)
- Sent as `Authorization: Bearer {token}` header
- On 401/403 responses, the app redirects to the login screen
