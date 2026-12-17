# API endpoints used by the Flutter app

All paths are relative to `API_URL` + `/api`. Every request sends `Accept: application/json` and `Accept-Language` (uz/ru/en), plus `Authorization: Bearer <token>` when signed in. Responses use the envelope `{data, meta}`. Errors are RFC 9457 problem details (`title`, `detail`, `code`, `request_id`).

Paging: `?page=&limit=` or `?cursor=&limit=`. The `meta` object carries `page, limit, total, has_more, next_cursor`; when a cursor is present, the next request uses it.

Auth column: **—** public, **user** signed in, **perm** needs that admin permission (from `GET /guard/auth/me`).

Source files are under `lib/contexts/<context>/infrastructure/`.

## Identity (`identity/…/account_repository.dart`)

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/config` | — | CAPTCHA site key, analytics switch |
| POST | `/auth/login` | — | `{login, password}` → session, or `{mfa_required, mfa_token}` |
| POST | `/auth/login/2fa` | — | `{mfa_token, code}` → session |
| POST | `/auth/register` | — | `{username, email, password, captcha_token?, website:""}` → session |
| POST | `/auth/refresh` | user | Rotates the token. The HTTP client calls it on a 401 and retries the request once |
| POST | `/auth/logout` | user | End this session |
| GET | `/me` | user | Current user |
| PATCH | `/me` | user | `{display_name, bio, avatar_url}` |

## Account and security (`account/…/account_security_repository.dart`)

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/auth/forgot-password` | — | `{email}` |
| POST | `/auth/reset-password` | — | `{token, password}` |
| POST | `/auth/verify-email` | — | `{code}` from the email link |
| POST | `/me/verify-email` | user | Resend the verification email |
| POST | `/unsubscribe?s=&a=&sig=` | — | One-click email unsubscribe |
| PUT | `/me/password` | user | `{old_password, new_password}` → new session |
| DELETE | `/me` | user | `{password}`. Deletes the account |
| POST | `/auth/logout-all` | user | Sign out every device |
| GET | `/me/sessions` | user | Devices |
| DELETE | `/me/sessions/{id}` | user | Revoke one device |
| GET | `/me/2fa` | user | `{enabled, backup_codes_left}` |
| POST | `/me/2fa/setup` | user | `{secret, otpauth_url}` |
| POST | `/me/2fa/enable` | user | `{code}` → backup codes |
| POST | `/me/2fa/disable` | user | `{password, code}` |
| POST | `/me/2fa/backup-codes` | user | `{code}` → new backup codes |
| GET | `/me/blocks`, `/me/mutes` | user | Paged users |
| GET / POST | `/me/hidden` | user | List / `{kind: post\|author\|tag, target}` |
| DELETE | `/me/hidden/{kind}/{target}` | user | Unhide |
| GET | `/me/tags` | user | Followed topics |
| POST / DELETE | `/tags/{tag}/follow` | user | Follow / unfollow a topic |
| POST / DELETE | `/users/{u}/block`, `/mute`, `/subscribe` | user | Toggle |
| GET | `/users/{u}/followers`, `/following` | — | Paged users |

## Reading (`reading/…/reading_repository.dart`)

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/posts` | — | Latest; `?tag=` topic feed; `?q=` search |
| GET | `/me/for-you`, `/me/feed` | user | For you / Following |
| GET | `/me/bookmarks` | user | Saved stories |
| GET | `/me/posts?status=published\|draft\|scheduled` | user | Own stories |
| GET | `/users/{u}/posts`, `/publications/{slug}/posts`, `/lists/{slug}/posts` | — | Feeds |
| GET | `/posts/trending?limit=6` | — | Trending |
| GET | `/slug/{slug}` | — | Story by slug |
| GET | `/posts/{id}` | — | Story by id |
| GET | `/posts/{id}/related` | — | More to read |
| GET | `/tags` | — | Topics with counts |
| GET | `/users/{u}` | — | Profile |
| GET | `/me/suggestions/users?limit=3` | user | Who to follow |
| POST | `/posts/{id}/view` | — | View counter |
| POST | `/posts/{id}/read` | — | `{progress}` once 90% is read |

## Engagement (`engagement/…/engagement_repository.dart`)

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/posts/{id}/clap` | user | `{count}`, batched. 50 per reader per story |
| POST / DELETE | `/posts/{id}/bookmark` | user | Save |
| POST / DELETE | `/users/{u}/follow` | user | Follow writer |
| GET / POST | `/posts/{id}/comments` | — / user | Paged / `{text, parent_id?}` |
| PUT / DELETE | `/comments/{id}` | user | Edit / delete own response |
| POST / DELETE | `/comments/{id}/like` | user | Like response |
| POST | `/reports` | user | `{target_type: post\|comment\|user, target_id, reason, note}` |
| GET | `/me/notifications` | user | Paged; `meta.unread` |
| POST | `/me/notifications/read` | user | `{all: true}` |
| POST | `/me/stream-ticket` | user | Single-use ticket for SSE |
| GET (SSE) | `/me/notifications/stream?ticket=` | ticket | Live notifications |
| GET (SSE) | `/posts/{id}/comments/stream` | — | Live responses |
| POST | `/uploads` (multipart `file`) | user | → `{url}` for images |

## Collections (`collections/…/collections_repository.dart`)

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/me/lists?post_id=` | user | Own lists; `contains` set for that post |
| GET | `/users/{u}/lists` | — | Public lists |
| POST | `/lists` | user | `{name, description, private}` |
| GET / PATCH / DELETE | `/lists/{slug}` | — / owner | Read / edit / delete |
| PUT / DELETE | `/lists/{slug}/posts/{postId}` | owner | Add / remove story |
| GET | `/users/{u}/series` | — | Series of a writer |
| POST | `/series` | user | `{title, description}` |
| GET / PATCH / DELETE | `/series/{slug}` | — / owner | |
| PUT | `/series/{slug}/posts` | owner | `{post_ids}` (order) |
| GET | `/posts/{id}/series` | — | Place in series (404 = none) |
| GET / POST | `/posts/{id}/highlights` | — / user | `{top, mine}` / `{start, end}` (rune offsets) |
| DELETE | `/highlights/{id}` | user | |
| GET | `/me/publications` | user | Own publications with `my_role` |
| POST | `/publications` | user | `{slug, name, description}` |
| GET / PATCH / DELETE | `/publications/{slug}` | — / owner, editor | |
| GET | `/publications/{slug}/members` | member | |
| PUT / DELETE | `/publications/{slug}/members/{u}` | owner, editor | `{role: editor\|writer}` |

## Publishing (`publishing/…/story_repository.dart`)

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/posts` | verified user | `{title, subtitle, body, status, cover_url, tags, publish_at, publication_id}` |
| PUT / DELETE | `/posts/{id}` | author | Update / delete |
| POST | `/posts/import` | user | `{url}` → draft |
| GET | `/posts/{id}/revisions` | author | History |
| GET | `/posts/{id}/revisions/{v}` | author | Revision + diff |
| POST | `/posts/{id}/revisions/{v}/restore` | author | |
| GET | `/me/stats` | user | Paged per-story stats |
| GET | `/me/stats/{id}?days=30` | user | Daily views/reads |
| PUT / DELETE | `/me/pin` | user | `{post_id}` pin to profile |

## Admin (`admin/…/admin_repository.dart`)

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/guard/auth/me` | user | Roles → permissions; decides admin vs client app |
| GET | `/admin/stats` | `stats.read` | Site totals |
| GET | `/admin/analytics?days=` | `stats.read` | DAU/WAU/MAU, funnel, retention |
| GET | `/admin/reports?status=` | `report.moderate` | Paged reports |
| PUT | `/admin/reports/{id}` | `report.moderate` | `{status: resolved\|dismissed, remove_content}` |
| GET | `/admin/comments` | `comment.moderate` | Paged responses |
| DELETE | `/comments/{id}` | `comment.moderate` | Remove response |
| GET | `/admin/users?q=` | `user.read` | Paged users |
| GET | `/admin/bans` | `user.ban` | Current sanctions |
| GET / PUT / DELETE | `/admin/users/{u}/ban` | `user.ban` | Read (404 = none) / `{reason, until?}` / lift |

## Analytics (`shared/analytics.dart`)

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/events` | — | `{name: page_view\|read_time\|signup_open, path?, post_id?, value?, visitor, lang}`. Sent only with "all" consent |

## Checked against the dev backend

`flutter test integration_api` (see README) runs every group above against a running API (`iblog-api`, port 8088), including email verification through Mailpit and the admin flow. Last run: 12/12 passed.
