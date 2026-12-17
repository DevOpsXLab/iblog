# iBlog Blog API — Endpoint reference

> OpenAPI 3.0 spec'dan avtomatik yaratilgan ([openapi.json](openapi.json), Spector). Yangilash: `Doc/backend/README.md` ga qarang.
> Umumiy konventsiyalar (envelope, xatolar, pagination, auth) — [TECHNICAL.md](TECHNICAL.md#4-api-konventsiyalari).

Jami: **139** operatsiya, **23** bo'lim.

## Mundarija

- [admin](#admin) (9)
- [moderation](#moderation) (3)
- [auth](#auth) (9)
- [categories](#categories) (4)
- [comments](#comments) (7)
- [ops](#ops) (2)
- [analytics](#analytics) (1)
- [feeds](#feeds) (4)
- [highlights](#highlights) (3)
- [labels](#labels) (3)
- [lists](#lists) (9)
- [me](#me) (21)
- [2fa](#2fa) (5)
- [bookmarks](#bookmarks) (3)
- [notifications](#notifications) (4)
- [users](#users) (14)
- [posts](#posts) (14)
- [likes](#likes) (3)
- [revisions](#revisions) (3)
- [series](#series) (7)
- [publications](#publications) (8)
- [uploads](#uploads) (2)
- [other](#other) (1)

## admin

### `GET /api/admin/analytics`

Is the product dashboard: DAU, WAU/MAU, signups, average read

time, the signup funnel (visit, signup form, signup, first story) and
D1/D7/D30 retention of new users.

Query: days (1-365, default 30).
Auth: stats.read.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `days` | query | integer |  |

**Javoblar:** `200`

### `GET /api/admin/bans`

Lists banned and suspended users, newest first.

Auth: user.ban.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/admin/comments`

Lists all comments, newest first (moderation).

Auth: comment.moderate.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/admin/posts`

Lists every author's posts in one status.

status is draft, scheduled, published (default) or unlisted; q, tag,
category, label, page and limit work as in GET /api/posts.
Auth: post.read_draft.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/admin/stats`

Returns site totals.

Auth: stats.read (admin).

**Javoblar:** `200`

### `GET /api/admin/users`

Lists users, searchable by username or email.

Roles, bans and sessions are managed through /api/guard/users/{id}/...
Auth: user.read.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `q` | query | string |  |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `DELETE /api/admin/users/{username}/ban`

Lifts a ban or suspension.

Auth: user.ban.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/admin/users/{username}/ban`

Returns a user's current ban or suspension (404 when none).

Auth: user.ban.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`

### `PUT /api/admin/users/{username}/ban`

Bans or suspends a user.

Without until the ban is permanent; with until (RFC 3339, future) it is a
suspension lifted automatically. The user's sessions end, they cannot log
in, and they are emailed the reason. Banning again replaces the reason
and end date. Admins can only be banned by a super admin.
Auth: user.ban (moderator, admin).

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Body** (`application/json`): `sanctionInput`

**Javoblar:** `200`


## moderation

### `GET /api/admin/reports`

Lists reports, newest first.

status: open, resolved, dismissed or empty for all. reports is the number
of open reports on the same target.
Auth: report.moderate.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `status` | query | string |  |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `PUT /api/admin/reports/{id}`

Resolves or dismisses an open report and all other open

reports on the same target.

Body: {"status": "resolved"|"dismissed", "remove_content": bool}.
remove_content deletes the reported post or comment. 409 if already decided.
Auth: report.moderate (+ post.delete / comment.delete to remove).

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `POST /api/reports`

Reports a post, comment or user to moderators.

Body: {"target_type": "post"|"comment"|"user", "target_id": n,
"reason": "spam"|"abuse"|"harassment"|"off_topic"|"other", "note": "..."}.
note is required for reason other. One open report per target per caller
(409 otherwise). Rate limit: 20 per hour.
Auth: report.create.

**Javoblar:** `200`, `201`


## auth

### `POST /api/auth/forgot-password`

Emails a password reset link.

Always 202, whether or not the address exists. The link is valid for one
hour. Rate limit: 5 per minute per IP.
Auth: none.

**Body** (`application/json`): `forgotInput`

**Javoblar:** `200`, `202`

### `POST /api/auth/login`

Returns a session for a username or email and password.

Send the token as Authorization: Bearer <token>; it expires after 30
minutes idle (renew with POST /api/auth/refresh). Logging in to an
account with a pending deletion restores it. Rate limit: 10 per minute
per IP; repeated failures lock the account briefly.
Auth: none.

**Body** (`application/json`): `loginInput`

**Javoblar:** `200`

### `POST /api/auth/login/2fa`

Finishes a login for an account with two-factor authentication.

POST /api/auth/login answers {"mfa_required": true, "mfa_token": "..."}
for such accounts; send that token with a 6-digit code from the
authenticator app or a backup code. The token lives 5 minutes and allows
5 guesses; at most 10 guesses per account per 15 minutes. Rate limit: 10
per minute per IP.
Auth: none.

**Body** (`application/json`): `mfaLoginInput`

**Javoblar:** `200`

### `POST /api/auth/logout`

Ends the current session.

Auth: Bearer token.

**Javoblar:** `204`

### `POST /api/auth/logout-all`

Ends every session of the caller.

Auth: user.

**Javoblar:** `200`, `204`

### `POST /api/auth/refresh`

Rotates the session token.

The old token stops working; use the returned one.
Auth: Bearer token.

**Javoblar:** `200`

### `POST /api/auth/register`

Creates an account and returns a session.

Username: 3-32 letters, digits or _. Email is validated (emailx) and
disposable addresses are refused. Password: 8-72 bytes. New accounts get
role "user". When CAPTCHA is on (GET /api/config returns
captcha_site_key), captcha_token must be a valid Turnstile response.
Rate limit: 10 per minute per IP.
Auth: none.

**Body** (`application/json`): `registerInput`

**Javoblar:** `201`

### `POST /api/auth/reset-password`

Sets a new password with the emailed token.

Ends every session. The token works once.
Auth: none.

**Body** (`application/json`): `resetInput`

**Javoblar:** `204`

### `POST /api/auth/verify-email`

Confirms the caller's email with the emailed code.

Body: {"code": "..."}. The code works once and expires after 48 hours.
Auth: none.

**Javoblar:** `204`


## categories

### `GET /api/categories`

Lists categories with post counts.

Auth: none.

**Javoblar:** `200`

### `POST /api/categories`

Creates a category.

Names are unique, case-insensitive. Audited.
Auth: category.write (admin).

**Body** (`application/json`): `categoryInput`

**Javoblar:** `200`, `201`

### `DELETE /api/categories/{id}`

Deletes a category; its posts stay, uncategorized.

Audited.
Auth: category.write (admin).

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/categories/{id}/posts`

Lists published posts in a category.

Paginate with page and limit.
Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`


## comments

### `DELETE /api/comments/{id}`

Deletes a comment and its replies.

Auth: the author (ABAC policy) or comment.delete. Audited when a
moderator deletes someone else's comment.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `204`

### `PUT /api/comments/{id}`

Edits a comment and sets edited_at.

Auth: the author (ABAC policy) or comment.update.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Body** (`application/json`): `commentEdit`

**Javoblar:** `200`

### `DELETE /api/comments/{id}/like`

Removes the caller's like from a comment.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `POST /api/comments/{id}/like`

Likes a comment and notifies its author.

Idempotent. Rate limit: 60 per minute.
Auth: like.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `GET /api/posts/{id}/comments`

Lists a post's comments, oldest first.

Flat list with parent_id; clients build the thread. Paginate with page
and limit, or with cursor (next_cursor). With a session, liked tells
whether the caller liked each comment.
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `POST /api/posts/{id}/comments`

Comments on a post, or replies when parent_id is set.

Notifies the post author and, for replies, the parent's author; pushes a
"created" event to the comment stream. Text up to 5000 characters.
Rate limit: 10 per minute.
Auth: comment.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Body** (`application/json`): `commentInput`

**Javoblar:** `200`, `201`

### `GET /api/posts/{id}/comments/stream`

Streams a post's comment events (Server-Sent Events).

Events: {"event": "created"|"updated"|"deleted", "comment": {...}}.
Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`


## ops

### `GET /api/config`

Is what the client needs to know about this deployment.

Auth: none.

**Javoblar:** `200`

### `GET /api/healthz`

Reports Postgres, Redis and MinIO health.

503 problem (HANDLER_SERVICE_UNAVAILABLE) with checks when a dependency is down.
Auth: none.

**Javoblar:** `200`


## analytics

### `POST /api/events`

Records a product analytics event.

name is page_view, read_time (post_id and value = seconds required) or
signup_open. visitor is a random id (8-64 letters, digits, dashes) the
client keeps only after the reader accepts analytics cookies; send
nothing without consent. The signed-in user is attached from the session.
No IP or user agent is stored; referrer is reduced to its host.
Rate limit: 120 per minute.
Auth: optional.

**Body** (`application/json`): `AnalyticsEvent`

**Javoblar:** `204`


## feeds

### `GET /api/feed.xml`

Is the RSS 2.0 feed of the latest 20 published posts.

Auth: none.

**Javoblar:** `200`

### `GET /api/prerender/{path}`

Serves crawlers (search engines, link previews in Telegram,

Slack, X, Facebook) a static page with title, description, Open Graph,
Twitter card, canonical link and JSON-LD for a client route. The client's
nginx sends known bot user agents here; people get the SPA.

path is the client route without the leading slash: "", "@user",
"@user/slug", "p/slug" or "tag/name".
Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `path` | path | string | ha |

**Javoblar:** `200`

### `GET /api/sitemap.xml`

Lists published posts for search engines (up to 50,000).

Auth: none.

**Javoblar:** `200`

### `GET /api/users/{username}/feed.xml`

Is the RSS 2.0 feed of one author's latest 20 published posts.

Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`


## highlights

### `DELETE /api/highlights/{id}`

Removes a highlight.

Auth: the highlight's owner or highlight.delete.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/posts/{id}/highlights`

Returns a post's most highlighted passages and, with a

session, the caller's own highlights.

Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `POST /api/posts/{id}/highlights`

Highlights a passage of a post.

Body: {"start": n, "end": m}, rune offsets into the post body; the text is
taken from the body. Rate limit: 60 per minute.
Auth: highlight.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `201`


## labels

### `GET /api/labels`

Lists labels.

Labels are curated and coloured; set them on a post with label_ids, filter
with GET /api/posts?label=.
Auth: none.

**Javoblar:** `200`

### `POST /api/labels`

Creates a label.

Audited.
Auth: label.write (admin).

**Body** (`application/json`): `labelInput`

**Javoblar:** `200`, `201`

### `DELETE /api/labels/{id}`

Deletes a label and removes it from posts.

Audited.
Auth: label.write (admin).

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `204`


## lists

### `POST /api/lists`

Creates a reading list.

Body: {"name", "description", "private"}. At most 100 lists.
Auth: user.

**Body** (`application/json`): `ListInput`

**Javoblar:** `200`, `201`

### `DELETE /api/lists/{slug}`

Deletes a list; its posts stay.

Auth: the list's owner.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/lists/{slug}`

Returns a reading list.

Private lists are visible to their owner only (404 for others).
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Javoblar:** `200`

### `PATCH /api/lists/{slug}`

Changes a list's name, description and privacy.

Auth: the list's owner.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Body** (`application/json`): `ListInput`

**Javoblar:** `200`

### `GET /api/lists/{slug}/posts`

Pages the published posts in a list, newest first.

Auth: optional (private lists: owner only).

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `DELETE /api/lists/{slug}/posts/{id}`

Removes a post from a list.

Auth: the list's owner.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |
| `id` | path | string | ha |

**Javoblar:** `200`, `204`

### `PUT /api/lists/{slug}/posts/{id}`

Saves a post to a list. Idempotent.

Auth: the list's owner.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |
| `id` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/me/lists`

Lists the caller's lists, private ones included.

With ?post_id=, each list has contains: whether the post is in it.
Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `post_id` | query | integer |  |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/users/{username}/lists`

Lists a user's public reading lists.

Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`


## me

### `DELETE /api/me`

Deletes the caller's account after a 30-day grace period.

Needs the current password. Every session ends now; logging in again
within 30 days restores the account, otherwise it is purged with all its
posts and comments.
Auth: user.

**Body** (`application/json`): `deleteAccountInput`

**Javoblar:** `200`, `202`

### `GET /api/me`

Returns the logged-in user with roles.

Auth: user.

**Javoblar:** `200`

### `PATCH /api/me`

Edits the caller's profile.

Auth: user.

**Body** (`application/json`): `ProfileUpdate`

**Javoblar:** `200`

### `GET /api/me/blocks`

Lists users the caller blocked, newest first.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/me/feed`

Lists posts from authors the caller follows.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/me/for-you`

Is the caller's ranked home feed.

Ranks published posts by followed authors and tags, tags of posts the
caller clapped, read or bookmarked, and claps, favouring recent posts.
Leaves out own, already read and hidden posts and blocked or muted
authors. page and limit as usual.
Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/me/hidden`

Lists what the caller hid, newest first.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `POST /api/me/hidden`

Is "show less like this": keeps a post, author or tag out of the

caller's feed and For You.

Body: {"kind": "post"|"author"|"tag", "target": post id|username|tag}.
Idempotent.
Auth: user.

**Body** (`application/json`): `hideInput`

**Javoblar:** `200`, `204`

### `DELETE /api/me/hidden/{kind}/{target}`

Undoes a hide.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `kind` | path | string | ha |
| `target` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/me/mutes`

Lists users the caller muted, newest first.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `PUT /api/me/password`

Changes the password and returns a fresh session.

Every other session ends.
Auth: user.

**Body** (`application/json`): `passwordChange`

**Javoblar:** `200`

### `DELETE /api/me/pin`

Removes the caller's pinned post.

Auth: user.

**Javoblar:** `200`, `204`

### `PUT /api/me/pin`

Shows one of the caller's published posts first on their profile.

Body: {"post_id": n}. Replaces the previous pin.
Auth: user.

**Body** (`application/json`): `pinInput`

**Javoblar:** `200`, `204`

### `GET /api/me/posts`

Lists the caller's posts by status.

status: published (default), draft or scheduled.
Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `status` | query | string |  |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/me/publications`

Lists publications the caller belongs to, with my_role.

Auth: user.

**Javoblar:** `200`

### `GET /api/me/sessions`

Lists the caller's logged-in devices.

Most recently used first; current marks the session making this request.
Auth: user.

**Javoblar:** `200`

### `DELETE /api/me/sessions/{id}`

Logs one of the caller's devices out.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/me/stats`

Lists the caller's posts with views, claps, comments, bookmarks

and highlights, newest first, plus totals for the page.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/me/stats/{id}`

Returns a post's views and reads per day, oldest first.

?days= 1-30 (default 30).
Auth: whoever may edit the post.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |
| `days` | query | integer |  |

**Javoblar:** `200`

### `GET /api/me/tags`

Lists tags the caller follows.

Auth: user.

**Javoblar:** `200`

### `POST /api/me/verify-email`

Emails a new verification link to the caller.

400 when already verified. Rate limit: 3 per 10 minutes.
Auth: user.

**Javoblar:** `200`, `202`


## 2fa

### `GET /api/me/2fa`

Tells whether two-factor authentication is on and how many

backup codes are left.

Auth: user.

**Javoblar:** `200`

### `POST /api/me/2fa/backup-codes`

Replaces every backup code with 10 new ones.

Needs a current code (or an unused backup code).
Auth: user.

**Body** (`application/json`): `mfaCodeInput`

**Javoblar:** `200`

### `POST /api/me/2fa/disable`

Turns two-factor authentication off.

Needs the password and a current code or a backup code.
Auth: user.

**Body** (`application/json`): `mfaDisableInput`

**Javoblar:** `200`, `204`

### `POST /api/me/2fa/enable`

Turns two-factor authentication on with a code from the app.

Returns 10 single-use backup codes; they are shown only once.
Auth: user.

**Body** (`application/json`): `mfaCodeInput`

**Javoblar:** `200`

### `POST /api/me/2fa/setup`

Starts two-factor setup and returns a new secret.

Show otpauth_url as a QR code (or the secret for manual entry), then
confirm with POST /api/me/2fa/enable. Calling it again replaces a pending
setup. 400 when 2FA is already on.
Auth: user.

**Javoblar:** `200`


## bookmarks

### `GET /api/me/bookmarks`

Lists the caller's bookmarked posts.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `DELETE /api/posts/{id}/bookmark`

Removes a post from the caller's bookmarks.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `204`

### `POST /api/posts/{id}/bookmark`

Saves a post to the caller's bookmarks.

Idempotent. Rate limit: 60 per minute.
Auth: bookmark.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `204`


## notifications

### `GET /api/me/notifications`

Lists the caller's notifications, newest first, with the

unread count.

Types: comment, reply, like, follow, new_post.
Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `POST /api/me/notifications/read`

Marks notifications as read.

Auth: user.

**Body** (`application/json`): `readInput`

**Javoblar:** `200`, `204`

### `GET /api/me/notifications/stream`

Streams new notifications (Server-Sent Events).

EventSource cannot send headers, so browsers pass a single-use ticket
from POST /api/me/stream-ticket as ?ticket= (never the session token,
which would end up in access logs).
Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `ticket` | query | string |  |

**Javoblar:** `200`

### `POST /api/me/stream-ticket`

Issues a single-use ticket (valid 30 s) for

GET /api/me/notifications/stream?ticket=.

Auth: user.

**Javoblar:** `200`, `201`


## users

### `GET /api/me/suggestions/users`

Is who to follow.

Ranked by how many people you follow follow them, then by their posts in
tags you follow, then by followers. Leaves out you, people you follow,
blocked, muted and banned users. reason says why each was suggested.
?limit= 1-50 (default 10).
Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `limit` | query | string |  |

**Javoblar:** `200`

### `POST /api/unsubscribe`

Ends an email subscription from the signed link in a

new-post email (List-Unsubscribe one-click, RFC 8058).

Query: s (subscriber id), a (author id), sig. Idempotent.
Auth: none.

**Javoblar:** `204`

### `GET /api/users/{username}`

Returns a public profile.

With a token, is_following describes the caller.
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`

### `DELETE /api/users/{username}/block`

Removes a block.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `204`

### `POST /api/users/{username}/block`

Blocks a user.

Neither side can follow the other (existing follows are removed); the
blocked user cannot comment on your posts or reply to your comments, and
you get no notifications from them.
Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `204`

### `DELETE /api/users/{username}/follow`

Stops following a user.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`, `204`

### `POST /api/users/{username}/follow`

Follows a user and notifies them.

Idempotent. Rate limit: 60 per minute.
Auth: follow.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/users/{username}/followers`

Lists who follows a user.

Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `GET /api/users/{username}/following`

Lists who a user follows.

Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `DELETE /api/users/{username}/mute`

Removes a mute.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `204`

### `POST /api/users/{username}/mute`

Silences notifications from a user.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `204`

### `GET /api/users/{username}/posts`

Lists a user's published posts.

Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `DELETE /api/users/{username}/subscribe`

Stops new-post emails from this user.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`, `204`

### `POST /api/users/{username}/subscribe`

Emails the caller whenever this user publishes.

Needs a verified email. Idempotent. Rate limit: 30 per minute.
Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`, `204`


## posts

### `GET /api/posts`

Lists published posts, newest first.

Full-text search with q (title and body), filter by tag, category and
label, paginate with page and limit (max 50).
Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `category` | query | integer |  |
| `label` | query | integer |  |
| `q` | query | string |  |
| `tag` | query | string |  |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`

### `POST /api/posts`

Publishes, drafts or schedules a post as the logged-in user.

status is draft, scheduled (needs a future publish_at) or published
(default). Body is Markdown; cover_url comes from POST /api/uploads.
Followers are notified when it is published. Rate limit: 10 per minute.
Auth: post.create.

**Body** (`application/json`): `Draft`

**Javoblar:** `200`, `201`

### `POST /api/posts/import`

Imports a story from another site as a draft.

Body: {"url": "https://..."}. The page's article becomes Markdown;
canonical_url points back to the original. Private and internal
addresses are refused. Rate limit: 5 per minute.
Auth: post.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `Content-Type` | header | string |  |

**Body** (`application/json`): `importInput`

**Javoblar:** `200`, `201`

### `GET /api/posts/trending`

Lists the most viewed posts of the last days.

days (1-30, default 7) and limit (max 50, default 10). Views are unique per
user or IP.
Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `days` | query | integer |  |
| `limit` | query | integer |  |

**Javoblar:** `200`

### `DELETE /api/posts/{id}`

Deletes a post with its comments, likes and bookmarks.

Auth: the author (ABAC policy) or post.delete. Audited.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/posts/{id}`

Returns one post.

Drafts and scheduled posts are visible only to their author and
moderators. With a token, liked and bookmarked describe the caller.
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `PUT /api/posts/{id}`

Edits a post.

Fields left out of the body keep their current values; send "tags": []
or "label_ids": [] to clear them. Moving a draft to published notifies followers; status scheduled
(re)schedules it.
Auth: the author (ABAC policy) or post.update.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Body** (`application/json`): `Draft`

**Javoblar:** `200`

### `POST /api/posts/{id}/read`

Records a read: the reader got through most of the post.

Clients send it once progress (scroll, 0-1) reaches 0.6 or the reader
spent half the reading time on the post. counted is true for the first
qualifying read per user (or IP); the author's own reads never count.
Rate limit: 120 per minute.
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Body** (`application/json`): `postReadInput`

**Javoblar:** `200`

### `GET /api/posts/{id}/related`

Lists published posts similar to this one.

Ranked by shared tags, then same category and author, newest first on
ties. ?limit= 1-20 (default 5).
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |
| `limit` | query | string |  |

**Javoblar:** `200`

### `POST /api/posts/{id}/view`

Counts a view.

Unique per user (or IP when anonymous); feeds views and trending.
Rate limit: 120 per minute.
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `204`

### `GET /api/slug/{slug}`

Returns one post by its URL slug.

Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Javoblar:** `200`

### `GET /api/tags`

Lists tags of published posts with counts.

Auth: none.

**Javoblar:** `200`

### `DELETE /api/tags/{tag}/follow`

Removes a tag from the caller's feed.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `tag` | path | string | ha |

**Javoblar:** `200`, `204`

### `POST /api/tags/{tag}/follow`

Adds a tag to the caller's feed.

Idempotent. Auth: follow.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `tag` | path | string | ha |

**Javoblar:** `200`, `204`


## likes

### `POST /api/posts/{id}/clap`

Adds claps to a post, like Medium.

Body: {"count": 1-50}. A reader has at most 50 claps per post; extra claps
are ignored. The author is notified on the first clap. Rate limit: 60 per minute.
Auth: like.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `DELETE /api/posts/{id}/like`

Removes all of the caller's claps.

Auth: user.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `POST /api/posts/{id}/like`

Likes a post and notifies its author.

Idempotent: one like per user per post. Rate limit: 60 per minute.
Auth: like.create.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`


## revisions

### `GET /api/posts/{id}/revisions`

Lists a post's earlier versions, newest first.

Every edit that changes the title, subtitle or body keeps the previous
text as a revision. Bodies are left out; fetch one revision for its body
and diff.
Auth: whoever may edit the post (author, post.update, publication editor).

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `GET /api/posts/{id}/revisions/{version}`

Returns a revision with a line diff against the current text.

diff.title, diff.subtitle and diff.body are lists of {op, text} where op
is "=" (unchanged), "-" (only in the revision) or "+" (only in the
current text).
Auth: whoever may edit the post.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |
| `version` | path | string | ha |

**Javoblar:** `200`

### `POST /api/posts/{id}/revisions/{version}/restore`

Makes an earlier version the current text.

The text it replaces becomes a new revision, so a restore can be undone.
Status, tags and other fields stay as they are.
Auth: whoever may edit the post.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |
| `version` | path | string | ha |

**Javoblar:** `200`


## series

### `GET /api/posts/{id}/series`

Returns a post's place in its series: position, previous and

next parts and the full list.

404 when the post is in no series.
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `id` | path | string | ha |

**Javoblar:** `200`

### `POST /api/series`

Creates an empty series owned by the caller.

Add posts with PUT /api/series/{slug}/posts.
Auth: post.create.

**Body** (`application/json`): `SeriesInput`

**Javoblar:** `200`, `201`

### `DELETE /api/series/{slug}`

Deletes a series; its posts stay.

Auth: series author or post.update.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/series/{slug}`

Returns a series with its posts in order.

Readers see published parts; the author also sees drafts.
Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Javoblar:** `200`

### `PATCH /api/series/{slug}`

Changes a series' title and description.

Auth: series author or post.update.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Body** (`application/json`): `SeriesInput`

**Javoblar:** `200`

### `PUT /api/series/{slug}/posts`

Replaces a series' posts, in reading order.

Posts must be the series author's and not in another series. Send an
empty list to clear it. At most 100 posts.
Auth: series author or post.update.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Body** (`application/json`): `seriesPostsInput`

**Javoblar:** `200`

### `GET /api/users/{username}/series`

Lists a user's series, newest first.

Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `username` | path | string | ha |

**Javoblar:** `200`


## publications

### `POST /api/publications`

Creates a team blog owned by the caller.

Body: {"slug", "name", "description", "avatar_url"}. slug: 3-40 chars,
a-z, 0-9 and -, unique (409).
Auth: publication.create.

**Body** (`application/json`): `PublicationInput`

**Javoblar:** `200`, `201`

### `DELETE /api/publications/{slug}`

Deletes a publication; its posts stay with their authors.

Auth: publication owner. Audited.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/publications/{slug}`

Returns a publication; my_role is the caller's role.

Auth: optional.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Javoblar:** `200`

### `PATCH /api/publications/{slug}`

Edits name, description and avatar_url (slug is fixed).

Auth: publication owner or editor.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Body** (`application/json`): `PublicationInput`

**Javoblar:** `200`

### `GET /api/publications/{slug}/members`

Lists members: owner, editors, then writers.

Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |

**Javoblar:** `200`

### `DELETE /api/publications/{slug}/members/{username}`

Removes a member, or lets the caller leave.

The owner cannot be removed.
Auth: publication owner/editor (by role), or the member themself.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |
| `username` | path | string | ha |

**Javoblar:** `200`, `204`

### `PUT /api/publications/{slug}/members/{username}`

Adds a member or changes their role.

Body: {"role": "editor"|"writer"}. Owners manage editors and writers;
editors manage writers.
Auth: publication owner or editor.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |
| `username` | path | string | ha |

**Javoblar:** `200`, `204`

### `GET /api/publications/{slug}/posts`

Lists a publication's published posts, newest first.

Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `slug` | path | string | ha |
| `page` | query | string |  |
| `limit` | query | string |  |
| `cursor` | query | string |  |

**Javoblar:** `200`


## uploads

### `POST /api/uploads`

Stores an image in MinIO and queues a JPEG thumbnail and WebP

variants (320, 640, 1280 wide) for responsive images.

Multipart field "file". JPEG, PNG, GIF or WebP up to 5 MB, detected from
content. Use url as cover_url or avatar_url, and srcset in <img srcset>.
Rate limit: 10 per minute.
Auth: upload.create.

**Javoblar:** `200`, `201`

### `GET /api/uploads/{key}`

Serves an uploaded image or its thumbnail from MinIO.

Auth: none.

| Parametr | Joyi | Tur | Majburiy |
|---|---|---|---|
| `key` | path | string | ha |

**Javoblar:** `200`


## other

### `GET /metrics`

**Javoblar:** `200`


## Request sxemalari

### AnalyticsEvent

| Maydon | Tur | Majburiy |
|---|---|---|
| `lang` | string |  |
| `name` | string |  |
| `path` | string |  |
| `post_id` | integer |  |
| `referrer` | string |  |
| `value` | integer |  |
| `visitor` | string |  |

### Draft

| Maydon | Tur | Majburiy |
|---|---|---|
| `body` | string |  |
| `canonical_url` | string |  |
| `category_id` | integer |  |
| `cover_url` | string |  |
| `label_ids` | integer[] |  |
| `publication_id` | integer |  |
| `publish_at` | string |  |
| `status` | Status |  |
| `subtitle` | string |  |
| `tags` | string[] |  |
| `title` | string |  |

### ListInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `description` | string |  |
| `name` | string |  |
| `private` | boolean |  |

### ProfileUpdate

| Maydon | Tur | Majburiy |
|---|---|---|
| `avatar_url` | string |  |
| `bio` | string |  |
| `display_name` | string |  |

### PublicationInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `avatar_url` | string |  |
| `description` | string |  |
| `name` | string |  |
| `slug` | string |  |

### SeriesInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `description` | string |  |
| `title` | string |  |

### categoryInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `name` | string |  |

### commentEdit

| Maydon | Tur | Majburiy |
|---|---|---|
| `text` | string |  |

### commentInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `parent_id` | integer |  |
| `text` | string |  |

### deleteAccountInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `password` | string |  |

### forgotInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `email` | string |  |

### hideInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `kind` | object |  |
| `target` | string |  |

### importInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `url` | string |  |

### labelInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `color` | string |  |
| `name` | string |  |

### loginInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `login` | string |  |
| `password` | string |  |

### mfaCodeInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `code` | string |  |

### mfaDisableInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `code` | string |  |
| `password` | string |  |

### mfaLoginInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `code` | string |  |
| `mfa_token` | string |  |

### passwordChange

| Maydon | Tur | Majburiy |
|---|---|---|
| `new_password` | string |  |
| `old_password` | string |  |

### pinInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `post_id` | integer |  |

### postReadInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `progress` | number |  |
| `seconds` | integer |  |

### readInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `all` | boolean |  |
| `ids` | integer[] |  |

### registerInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `captcha_token` | string |  |
| `email` | string |  |
| `password` | string |  |
| `username` | string |  |
| `website` | string |  |

### resetInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `password` | string |  |
| `token` | string |  |

### sanctionInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `reason` | string |  |
| `until` | string |  |

### seriesPostsInput

| Maydon | Tur | Majburiy |
|---|---|---|
| `post_ids` | integer[] |  |
