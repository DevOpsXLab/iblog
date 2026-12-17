# iBlog Blog API — Backend texnik hujjati

> Versiya: 2.0.0 · Holat: 2026-10-05 · Manba: `Backend/monolith/golang`
>
> Bu hujjat backend arxitekturasi, biznes-logikasi va REST API'ni tushuntiradi. Endpoint'lar bo'yicha eng aniq manba — har bir handler'ning doc-komentariyasi (Spector shu yerdan OpenAPI yaratadi: `GET /api/docs/`).

---

## 1. Umumiy ko'rinish

Medium uslubidagi blog platformasi uchun monolit REST API.

| Qatlam | Texnologiya |
|---|---|
| Til | Go 1.26, standart `net/http` (`ServeMux` method + path pattern) |
| Ma'lumotlar bazasi | PostgreSQL 18 (`pgx`), migratsiyalar `goose` (binary ichiga embed qilingan, startda avtomatik) |
| Kesh / navbat / realtime | Redis 8: HTTP kesh, rate limit, unikal ko'rishlar (HyperLogLog), trending, Pub/Sub, `asynq` navbati, bir martalik tokenlar |
| Fayllar | MinIO (S3) |
| Auth / RBAC / ABAC / Audit | [Guard](https://github.com/bakhod1r/guard) (`guard_*` jadvallari) |
| Xatolar | [errorx](https://github.com/bakhod1r/errorx) — RFC 9457 problem details |
| API hujjat | [Spector](https://github.com/bakhod1r/spector) — manba koddan OpenAPI 3.0 |
| Kuzatuv | Prometheus `/metrics` (alohida port `METRICS_ADDR`, default `:9090`), OpenTelemetry (OTLP/HTTP), `zap` JSON log (kutubxonalar uchun `slog` → zap ko'prigi) |
| Pochta | SMTP (dev'da Mailpit), SMTP berilmasa — xotirada (`mail.Memory`) |

### 1.1. Arxitektura (DDD)

```
cmd/app/main.go            entrypoint: config → telemetry → app.New → HTTP server, graceful shutdown (15s)
app/app.go                 composition root: barcha bog'liqliklarni ulaydi
config/                    env konfiguratsiya (oneenv)
migrations/                goose SQL
internal/
  domain/                  entity, biznes qoidalar, repository interfeyslari (infratuzilmani bilmaydi)
  application/             use case'lar + ruxsat tekshiruvi (HTTP/SQL/Redis/Guard'ni bilmaydi)
  infrastructure/          port implementatsiyalari: postgres, redis, guardauth, queue, storage, images, markdown, importer, mail, secretbox, telemetry
  interfaces/http/         REST handler'lar, route'lar, middleware
```

Bog'liqlik yo'nalishi: `interfaces → application → domain`; `infrastructure` esa `application` portlarini (interfeyslarini) implementatsiya qiladi.

**Asosiy portlar** (`internal/application/ports.go`):

| Port | Vazifasi | Implementatsiya |
|---|---|---|
| `Authorizer.Can(resource, action, id, ownerID)` | RBAC + ABAC qarori | `guardauth.Authorizer` |
| `Auditor.Record` | audit log (hech qachon xato qaytarmaydi) | `guardauth.Auditor` |
| `Identity` | akkaunt, parol, sessiya, rol, ban | `guardauth.Identity` |
| `Jobs` | fon vazifalari | `queue.Client` (asynq) |
| `Events` | Pub/Sub (SSE uchun) | `redis.Events` |
| `ViewCounter` | unikal ko'rishlar, trending | `redis.Views` |
| `Storage` | fayl saqlash | `storage.MinIO` |
| `Markdown` | Markdown → xavfsiz HTML | `markdown` |
| `Importer` | tashqi sahifadan maqola olish | `importer` |
| `MFAChallenges`, `ResetTokens`, `SecretBox` | 2FA challenge, bir martalik tokenlar, shifrlash | `redis`, `secretbox` |

Ikki asosiy servis:
- **`Blog`** — postlar, izohlar, teglar, publikatsiyalar, moderatsiya, bildirishnomalar, tavsiyalar.
- **`Accounts`** — ro'yxatdan o'tish, login, 2FA, sessiyalar, parollar, profil, follow, ban, akkaunt o'chirish.

### 1.2. So'rov yo'li (middleware zanjiri)

Tashqaridan ichkariga:

```
otelhttp (tracing)
 └ RequestID        X-Request-ID (klientdan yoki yangi), log va xatolarda bir xil
  └ Observe         log + Prometheus metrikalar
   └ root mux       /api/docs/ (+ /metrics faqat METRICS_TOKEN bilan)
    └ CORS          faqat CORS_ORIGINS ro'yxatidagi origin'lar, PATCH ham
     └ GuardFormat  Guard javoblarini API formatiga o'tkazadi
      └ httpguard.Authenticate   Bearer token / guard_session cookie → principal
       └ WithPrincipal           principal'ni context'ga
        └ Cache                  anonim GET javoblari Redis'da
         └ withoutGuardLogin     /api/guard/auth/login|register → 404
          └ SpanRoute → api mux (blog route'lari + /api/guard/*)
```

HTTP server: `ReadHeaderTimeout 5s`, `Read/WriteTimeout 30s`, `IdleTimeout 2m`. SSE oqimlari write deadline'ni o'chiradi va shutdown boshlanganda darhol yopiladi. `/metrics` alohida `METRICS_ADDR` listener'da.

---

## 2. Backend logikasi

### 2.1. Autentifikatsiya va sessiyalar

Foydalanuvchi ikki joyda saqlanadi: `users` jadvali (profil) va Guard akkaunti (parol xeshi argon2id, sessiyalar, rollar). Sessiya tokeni — opaque string, `Authorization: Bearer <token>` (yoki `guard_session` cookie).

**Register** (`POST /api/auth/register`):
1. `user.NewRegistration` validatsiya: username 3–32 belgi (harf, raqam, `_`), email to'g'ri va disposable emas, parol ≥ 8 belgi va ≤ 72 bayt.
2. `users` qatori yaratiladi → Guard akkaunti yaratiladi (rol `user`). Guard xato bersa `users` qatori o'chiriladi (rollback).
3. Tasdiqlash tokeni (Redis, 48 soat) → email navbatga (`{SITE_URL}/verify-email?code=...`).
4. Darhol sessiya qaytariladi.

**Login** (`POST /api/auth/login`, `login` = username yoki email):
1. Foydalanuvchi topilmasa → `INVALID_CREDENTIALS` (borligini oshkor qilmaydi).
2. 2FA yoqilgan bo'lsa: parol tekshiriladi, sessiya o'rniga `{mfa_required: true, mfa_token}` qaytadi (challenge Redis'da 5 daqiqa).
3. Aks holda Guard sessiya ochadi. Guard noto'g'ri urinishlarni sanaydi va qulflaydi (`too many failed attempts`).
4. Akkaunt o'chirish kutilayotgan bo'lsa (`deleted_at`), login uni **tiklaydi**.

**2FA login** (`POST /api/auth/login/2fa`): bir challenge'ga 5 ta urinish, bir foydalanuvchiga 15 daqiqada 10 ta urinish (barcha challenge'lar bo'yicha). Kod — TOTP yoki backup kod. TOTP qadami (`last_step`) qayta ishlatilmaydi (replay himoyasi). Muvaffaqiyatda challenge o'chiriladi va parolsiz sessiya ochiladi (`StartSession`, ban holati baribir tekshiriladi).

**2FA sozlash:** `setup` → yangi shifrlangan secret (`MFA_KEY` bilan, `user_mfa.secret`) + `otpauth_url` → `enable {code}` → 10 ta backup kod (bir marta ko'rsatiladi, SHA-256 xesh sifatida saqlanadi). `disable` parol + kod talab qiladi.

**Refresh** sessiyani rotatsiya qiladi: eski token ishlamay qoladi. **Parol o'zgartirish / reset** barcha sessiyalarni yopadi. **Forgot password** email mavjudligini oshkor qilmaydi; token 1 soat, bir martalik.

**Akkaunt o'chirish** (`DELETE /api/me`, parol bilan): `deleted_at` belgilanadi, barcha sessiyalar yopiladi, 30 kundan keyin `account:purge` vazifasi rejalashtiriladi. Shu muddat ichida login qilinsa — tiklanadi.

### 2.2. Ruxsatlar (RBAC + ABAC)

`Authorizer.Can(ctx, resource, action, id, ownerID)` → Guard: avval ABAC siyosatlari (prioritet bo'yicha, deny ustun), keyin rol ruxsatlari. Natija: `nil`, `ErrUnauthorized` (principal yo'q) yoki `ErrForbidden`.

Rollar startda `guardauth.Seed` orqali idempotent yaratiladi:

| Rol | Ruxsatlar |
|---|---|
| anonim | faqat o'qish (published postlar, izohlar, profillar, publikatsiyalar, teglar, RSS) |
| `user` | `post.create`, `comment.create`, `like.create`, `bookmark.create`, `follow.create`, `upload.create`, `highlight.create`, `report.create`, `publication.create` |
| `moderator` | `user` + `highlight.delete`, `report.moderate`, `user.ban`, `post.read_draft`, `post.update`, `post.delete`, `comment.update`, `comment.delete`, `comment.moderate`, `user.read`, `audit.read` |
| `admin`, `super_admin` | wildcard (hammasi): `category.write`, `label.write`, `stats.read`, Guard admin API |

**Egalik siyosatlari (ABAC)** — `resource.owner_id == $user.id` bo'lsa ruxsat: o'z draft'ini o'qish, o'z postini tahrirlash/o'chirish, o'z izohini tahrirlash/o'chirish, o'z highlight'ini o'chirish.

**Publikatsiya rollari** (Guard'dan tashqari, `publication_members`): `owner` (editor/writer boshqaradi, o'chiradi), `editor` (publikatsiyadagi istalgan postni tahrirlaydi, writer'larni boshqaradi), `writer` (publikatsiyaga post yozadi).

**Email tasdiqlash:** `REQUIRE_VERIFIED_EMAIL=true` bo'lsa post yaratish, import, izoh yozish, publikatsiya yaratish → `403 EMAIL_NOT_VERIFIED`.

**Bloklash:** `block` ikki tomonlama — follow, izoh, reply va bildirishnomalar ishlamaydi (`USER_BLOCKED`). `mute` faqat bildirishnomalarni o'chiradi.

### 2.3. Postlar

**Statuslar:** `draft` → `scheduled` → `published`; qo'shimcha `unlisted` (havola orqali o'qiladi, ro'yxat/feed/qidiruvda yo'q).

- `IsPublic()` = `published`; `IsReadable()` = `published` yoki `unlisted`.
- Draft/scheduled faqat muallifga va `post.read_draft` egalariga ko'rinadi, boshqalarga `404`.

**Validatsiya** (`post.Draft.Normalize`): title majburiy ≤ 200, subtitle ≤ 300, body ≤ 100 000 bayt, teglar ≤ 10 (kichik harf, takrorsiz, 1–40 belgi), label ≤ 5, `cover_url` — `/api/uploads/...` yoki http(s), `canonical_url` — http(s) ≤ 2000. Status bo'sh bo'lsa → `published`. `scheduled` uchun kelajakdagi `publish_at` majburiy.

**Yaratishda:** slug = title'dan lotin harf/raqam (≤ 60) + 8 hex tasodifiy suffiks (`k8s-tips-a1b2c3d4`), slug keyin o'zgarmaydi. O'qish vaqti = so'zlar / 200 (min 1 daqiqa). `published_at` birinchi nashrda o'rnatiladi.

**Saqlashdan keyin (`afterSave`):**
- `scheduled` → `post:publish` vazifasi `publish_at` vaqtiga (task ID `publish:{id}:{unix}` — qayta rejalashtirishda eski vazifa postni "hali vaqti emas" deb o'tkazib yuboradi).
- Post endi public bo'ldi → `post:fanout` (followerlarga `new_post` bildirishnoma + email obunachilarga).
- Public postda `@username` eslatmalari → bildirishnoma (faqat yangi qo'shilganlari).

**Tahrirlash:** muallif (ABAC), `post.update` roli yoki publikatsiya editori. Boshqa publikatsiyaga ko'chirish u yerda writer bo'lishni talab qiladi. Title/subtitle/body o'zgarsa oldingi versiya `post_revisions`ga snapshot qilinadi. Revision'ni tiklash — joriy matn yangi revision bo'ladi.

**Body:** Markdown. Bitta post o'qilganda `body_html` qaytadi — GFM, sanitizatsiya qilingan, alohida qatordagi YouTube/Vimeo havolalari embed'ga aylanadi.

**Import** (`POST /api/posts/import`): tashqi sahifa yuklanadi (10s timeout, ≤ 2 MB, ≤ 3 redirect), maqola Markdown'ga o'giriladi, `draft` sifatida `canonical_url` bilan saqlanadi. **SSRF himoyasi:** dialer darajasida private/loopback/link-local IP'lar bloklanadi (`IMPORT_FORBIDDEN_ADDRESS`).

### 2.4. Engagement

| Funksiya | Logika |
|---|---|
| **Clap** | Bir o'quvchi bir postga jami 1–50 clap. `likes` qatori `claps` ustuni bilan; `posts.likes` = clap qilganlar soni, `posts.claps` = jami. Muallifga faqat birinchi clap'da bildirishnoma. `like` = 1 clap, `DELETE like` = barcha clap'larni olib tashlash. |
| **View** | Redis HyperLogLog `views:post:{id}` (viewer = `user:{id}` yoki `ip:{addr}`). Yangi unikal ko'rish → kunlik sorted set `trending:YYYYMMDD` (TTL 31 kun) ga +1. |
| **Trending** | Oxirgi `days` (1–30) kunlik setlar `ZUNION` qilinadi, eng ko'p ko'rilganlar (limit ≤ 50). |
| **Read** | Klient `{progress, seconds}` yuboradi. "O'qildi" = progress ≥ 0.6 **yoki** seconds ≥ reading_time × 30. Muallifning o'zi hisoblanmaydi. `post_reads`da bir o'quvchi bir marta. |
| **Highlight** | `[start, end)` rune offset'lari; matn serverda body'dan olinadi (klient ixtiyoriy matn saqlay olmaydi), ≤ 1000 rune. Postda top-5 passaj + o'zimniki. |
| **Bookmark, reading list** | Bookmark — oddiy saqlash. Reading list — nomli, private bo'lishi mumkin, slug bilan. |
| **Statistika** | `/api/me/stats`: har post bo'yicha views, claps, comments, bookmarks, highlights, reads, `read_ratio = reads/views`, sahifa bo'yicha `totals`. `/api/me/stats/{id}`: kunlik views/reads (≤ 30 kun). |

### 2.5. Izohlar

- Matn 1–5000 bayt. `parent_id` — shu postdagi izoh bo'lishi shart (tekis ro'yxat, daraxtni klient quradi).
- Yozish: `comment.create` + email tasdiqlangan + post o'qiladigan + post muallifi va parent izoh muallifi bilan blok yo'q.
- Yangi izoh: post muallifiga `comment`, parent muallifiga (agar post muallifi bo'lmasa) `reply`, eslatilganlarga `mention` bildirishnomasi.
- Har o'zgarish Redis `comments:{postId}` kanaliga: `created` / `updated` / `deleted` → SSE `GET /api/posts/{id}/comments/stream`.
- Boshqaning izohini o'chirish audit log'ga yoziladi.

### 2.6. Bildirishnomalar va realtime

`notify()` — aktyorning o'zini, mute/block qilganlarni chiqarib tashlaydi → `notifications` jadvaliga yozadi → Redis `notifications:{userId}` kanaliga publish.

Turlari: `comment`, `reply`, `like`, `follow`, `new_post`, comment like, mention.

SSE: `GET /api/me/notifications/stream` (EventSource header yubora olmaydi: avval `POST /api/me/stream-ticket` → 30 soniyalik bir martalik ticket, keyin `?ticket=`; session token URL'ga qo'yilmaydi). Har 25 soniyada `: ping`. Har event: `data: {"data": {...}}`.

### 2.7. Feed va tavsiyalar

- **`/api/me/feed`** — kuzatilgan mualliflar va teglar postlari, yashirilganlar chiqarilgan, xronologik.
- **`/api/me/for-you`** — reytingli feed (oxirgi 60 kun):

  ```
  score = ( 3 × [muallif kuzatiladi]
          + 2 × [kuzatilgan teglar soni]
          + 0.5 × Σ min(5, o'quvchi clap/read/bookmark qilgan postlardagi shu teg soni)
          + 0.5 × ln(1 + claps) )
          × exp(−yosh_kun / 14)
  ```

  Chiqarib tashlanadi: o'z postlari, allaqachon o'qilganlar, yashirilganlar, bloklangan/mute qilingan/banlangan/o'chirilgan mualliflar.
- **"Show less like this"** (`/api/me/hidden`): post, muallif yoki tegni yashirish (≤ 1000 ta).
- **Related posts** — umumiy teg, kategoriya, muallif. **Who to follow** — `reason`: `followed_by_people_you_follow`, `writes_about_your_tags`, `popular`.
- **Qidiruv** — `?q=` PostgreSQL full-text (`tsvector` `simple`, title + body, GIN indeks); ranjirlangan, shuning uchun faqat offset pagination.

### 2.8. Series, publikatsiyalar, email obuna

- **Series** — muallifning tartiblangan postlari; bitta post faqat bitta seriyada. Post sahifasida position, prev/next.
- **Publikatsiyalar** — slug 3–40 (`a-z0-9-`). Owner o'zini olib tashlay olmaydi; a'zolar o'zi chiqib keta oladi. Publikatsiya o'chirilsa postlar muallifda qoladi.
- **Email obuna** — muallif post chop etsa obunachilarga xat (`SendEmailOnce`, ID `new-post:{post}:{sub}` — retry'da takrorlanmaydi). `List-Unsubscribe` (RFC 8058) — HMAC-SHA256 imzoli bir-klik havola `POST /api/unsubscribe?s=&a=&sig=`.
- **Pinned post** — profilda birinchi ko'rsatiladigan o'z published posti.

### 2.9. Moderatsiya

- **Report** — target `post | comment | user`, sabab `spam | abuse | harassment | off_topic | other`. Bir reporter bitta targetga bitta ochiq report (unique partial indeks). Limit: soatiga 20.
- **Qaror** (`PUT /api/admin/reports/{id}`) — `resolved` yoki `dismissed`; shu targetdagi barcha ochiq reportlar ham yopiladi. `remove_content: true` (faqat `resolved` bilan) post/izohni o'chiradi. Yopilgan reportga qayta qaror → `409`.
- **Ban / suspend** (`user.ban`) — `until` yo'q = doimiy ban, `until` bor = vaqtinchalik. Guard statusi `banned` qilinadi (barcha sessiyalar tugaydi, login bo'lmaydi), sabab `user_sanctions`da, foydalanuvchiga email. Muddati tugagan suspensiyalarni sweep vazifasi avtomatik olib tashlaydi. O'zini sanksiya qilib bo'lmaydi; oxirgi super_admin'ni ham.
- Barcha muhim harakatlar Guard audit log'iga (`GET /api/guard/audit`).

### 2.10. Fayl yuklash

`POST /api/uploads` (multipart `file`, ≤ 5 MB, 10/daqiqa). Tur kontentdan aniqlanadi (JPEG, PNG, GIF, WebP). Kalit — 32 hex tasodifiy + kengaytma. `image:thumbnail` vazifasi: WebP variantlar 320/640/1280 px (`img/{key}-{w}.webp`) va oxirida JPEG thumbnail (`thumb/{key}.jpg`) — klient thumbnail paydo bo'lishini polling qilib hammasi tayyorligini biladi. Javob: `url`, `thumbnail_url`, `variants`, `srcset`. Yuklab olish: `Cache-Control: public, max-age=31536000, immutable`.

### 2.11. Fon vazifalari (asynq, Redis)

`WORKER=true` bo'lsa shu jarayonda ishlaydi (concurrency 5).

| Vazifa | Ishga tushishi | Ish |
|---|---|---|
| `post:publish` | `publish_at` vaqtida | scheduled postni nashr qiladi → mention → fanout |
| `post:fanout` | post public bo'lganda (ID bo'yicha unikal) | followerlarga `new_post`, obunachilarga email |
| `account:purge` | o'chirish so'rovidan 30 kun keyin | akkauntni butunlay o'chiradi |
| `email:send` | kerak bo'lganda, 5 retry | SMTP orqali yuborish |
| `image:thumbnail` | yuklashdan keyin | WebP variantlar + thumbnail |
| `sweep` | har 1 daqiqa (scheduler) | kechikkan nashrlar, kechikkan purge'lar, muddati tugagan suspensiyalar (xavfsizlik to'ri) |

Buzilgan payload → `SkipRetry`.

### 2.12. Kesh, rate limit

**HTTP kesh** (`middleware.Cache`): faqat anonim (Authorization va `guard_session` cookie'siz) `GET` JSON `200` javoblari, TTL 5 daqiqa, kalit `cache:{ver}:{URI}`. Kontent yozish so'rovi (`< 400`) `cache:ver`ni oshiradi → butun kesh bekor. Hisoblagichlar (view, read, clap, like va h.k.) hamda `/api/auth/`, `/api/guard/` keshni bekor qilmaydi. Kalitdagi query parametrlari tartiblanadi. Startda ham bekor qilinadi. Keshlanmaydi: `/api/uploads/`, `/api/healthz`, `/api/me`, `/api/admin`, `/api/guard`, `/api/auth`, `*/stream`. Javobda `X-Cache: HIT|MISS`.

**Rate limit** — Guard'ning Redis sliding-window limiteri, kalit foydalanuvchi ID yoki IP bo'yicha. Redis ishlamasa: login, register, forgot, reset, mfa, verify — **fail-closed** (`429`, 30 s); qolganlari **fail-open**. Oshganda `429 HANDLER_TOO_MANY_REQUESTS` + `Retry-After`.

| Nom | Limit |
|---|---|
| register, login, login-mfa, reset, verify, mfa (setup/enable/disable) | 10 / daqiqa |
| forgot | 5 / daqiqa |
| verify-resend | 3 / 10 daqiqa |
| post (yaratish), comment, upload | 10 / daqiqa |
| import | 5 / daqiqa |
| like/clap, highlight, bookmark, follow | 60 / daqiqa |
| view, read | 120 / daqiqa |
| subscribe | 30 / daqiqa |
| report | 20 / soat |

`TRUST_PROXY=true` bo'lsa klient IP `X-Real-IP`dan olinadi — faqat to'g'ridan-to'g'ri peer `TRUSTED_PROXIES` CIDR'larida bo'lsa (aks holda soxta header e'tiborsiz).

---

## 3. Ma'lumotlar modeli

Asosiy jadvallar (migratsiyalar `00001`–`00022`; Guard o'z `guard_*` jadvallarini alohida migratsiya qiladi):

| Jadval | Maqsad | Muhim ustunlar / cheklovlar |
|---|---|---|
| `users` | profil | `username` (unique lower), `email` (unique lower), `email_verified_at`, `deleted_at`, `display_name`, `bio`, `avatar_url`, `pinned_post_id` |
| `posts` | postlar | `slug` unique, `status` ∈ draft/scheduled/published/unlisted, `publish_at`, `published_at`, `tags TEXT[]` (GIN), `likes`, `claps`, `reading_time`, `search tsvector` (GIN), `canonical_url`, `user_id`, `category_id`, `publication_id` |
| `comments` | izohlar | `parent_id` (cascade), `edited_at`, `likes` |
| `likes` | clap'lar | PK (user_id, post_id), `claps` 1–50 |
| `comment_likes`, `bookmarks`, `highlights` | engagement | |
| `post_reads` | o'qishlar | PK (post_id, reader), reader = `user:<id>` / `ip:<addr>` |
| `follows`, `tag_follows` | kuzatish | self-follow CHECK |
| `user_relations` | block / mute | kind ∈ block/mute |
| `notifications` | bildirishnomalar | `type`, `actor_id`, `post_id`, `comment_id`, `read_at` |
| `categories`, `labels`, `post_labels` | taksonomiya | nom unique (lower), label rangi `#rrggbb` |
| `publications`, `publication_members` | jamoaviy bloglar | role ∈ owner/editor/writer |
| `series`, `series_posts` | seriyalar | post faqat bitta seriyada (UNIQUE post_id) |
| `post_revisions` | versiyalar | UNIQUE (post_id, version) |
| `lists`, `list_items` | reading list | `private` |
| `feed_hides` | "show less" | kind ∈ post/author/tag |
| `email_subscriptions` | email obuna | |
| `reports` | shikoyatlar | bitta ochiq report (reporter, target) |
| `user_mfa`, `user_backup_codes` | 2FA | secret shifrlangan, kodlar SHA-256 |
| `user_sanctions` | ban/suspend | `until` NULL = ban |

Pagination indekslari: posts `(COALESCE(published_at, publish_at, updated_at) DESC, id DESC)`, comments `(post_id, id)`, follows `(…, created_at DESC)`, notifications `(user_id, id DESC)`.

**Redis kalitlari:** `cache:ver`, `cache:{ver}:{uri}`, `views:post:{id}` (HLL), `trending:YYYYMMDD` (ZSET), `mfa:{sha256(token)}`, `mfa:user:{id}`, reset/verify tokenlari, Pub/Sub `notifications:{id}`, `comments:{id}`, asynq kalitlari, Guard sessiya/limit/kesh kalitlari.

---

## 4. API konventsiyalari

**Base URL:** `http://localhost:8080` · **Auth:** `Authorization: Bearer <token>` · **Content-Type:** `application/json` · **Til:** `Accept-Language: uz | ru | en` (xato `title`i uchun).

### 4.1. Javob formati

```json
{ "data": { "id": 15, "title": "K8s tips", "status": "published" } }
```

Paginatsiyali ro'yxat:

```json
{
  "data": [ { "id": 15 }, { "id": 14 } ],
  "meta": { "page": 2, "limit": 10, "total": 42, "has_more": true, "next_cursor": "MTc1OTY2..." }
}
```

- `?page=&limit=` (limit ≤ 50) yoki `?cursor=<next_cursor>` (keyset; posts — `q`siz, comments, followers/following, notifications). Cursor = base64url(`unixMicro:id`).
- Kichik ro'yxatlar (tags, categories, labels, trending, related, series, sessions, suggestions) — `meta`siz. Bo'sh ro'yxat har doim `[]`.
- `204` — bodysiz. RSS va sitemap — XML.

### 4.2. Xatolar (RFC 9457)

```json
{
  "type": "about:blank",
  "title": "So'ralgan resurs topilmadi.",
  "status": 404,
  "detail": "post not found",
  "instance": "/api/posts/999",
  "code": "NOT_FOUND",
  "numeric_code": 1012,
  "request_id": "6f1c0e5a9b..."
}
```

Klient `code` / `numeric_code` bo'yicha tarmoqlanadi (ular o'zgarmaydi).

| code | numeric | HTTP | Qachon |
|---|---|---|---|
| `BAD_REQUEST` | 1001 | 400 | noto'g'ri JSON (≤ 1 MB), id yoki parametr |
| `VALIDATION_ERROR` | 1003 | 400 | domen qoidasi buzildi, `detail`da sababi |
| `UNAUTHORIZED` | 1004 | 401 | sessiya yo'q / yaroqsiz |
| `FORBIDDEN` | 1008 | 403 | ruxsat yo'q |
| `NOT_FOUND` | 1012 | 404 | resurs yoki endpoint yo'q |
| `CONFLICT` | 1015 | 409 | allaqachon mavjud |
| `INTERNAL_ERROR` | 1017 | 500 | kutilmagan (tafsilot faqat server logida) |
| `HANDLER_TOO_MANY_REQUESTS` | 4029 | 429 | rate limit, `Retry-After` |
| `HANDLER_SERVICE_UNAVAILABLE` | 5003 | 503 | healthz: bog'liqlik ishlamayapti |
| `INVALID_CREDENTIALS` | 6001 | 401 | login/parol noto'g'ri |
| `EMAIL_NOT_VERIFIED` | 6002 | 403 | avval emailni tasdiqlang |
| `USER_BLOCKED` | 6003 | 400 | o'zaro blok |
| `IMPORT_FORBIDDEN_ADDRESS` | 6004 | 400 | importda private manzil |

---

## 5. API reference

Auth ustuni: `—` ochiq, `opt` ixtiyoriy (bo'lsa shaxsiy maydonlar to'ldiriladi), `user` — sessiya, boshqalari — kerakli ruxsat/rol.

> Javob namunalari (response) faqat asosiy turlar uchun berilgan: `Session`, `Draft`, envelope, xato (§4). Har endpoint'ning to'liq sxemasi — `/api/docs/openapi.json` (Spector). Ba'zi request body'lar (masalan 2FA, ban) faqat jadvalda yozilgan, alohida misol yo'q.

### 5.1. Auth

| Method | Path | Auth | Body → Javob |
|---|---|---|---|
| POST | `/api/auth/register` | — | `{username, email, password}` → `Session` (201) |
| POST | `/api/auth/login` | — | `{login, password}` → `Session` yoki `{mfa_required, mfa_token}` |
| POST | `/api/auth/login/2fa` | — | `{mfa_token, code}` → `Session` |
| POST | `/api/auth/refresh` | session | → yangi `Session` (eski token o'ladi) |
| POST | `/api/auth/logout` | session | → 204 |
| POST | `/api/auth/logout-all` | session | → 204 |
| POST | `/api/auth/forgot-password` | — | `{email}` → 204 (har doim) |
| POST | `/api/auth/reset-password` | — | `{token, password}` → 204 |
| POST | `/api/auth/verify-email` | — | `{code}` → 204 |

`Session`:

```json
{ "token": "…", "expires_at": "2026-11-04T10:00:00Z", "user": { "id": 1, "username": "ali", "email": "…", "email_verified": true, "roles": ["user"] } }
```

Login misoli:

```bash
curl -X POST localhost:8080/api/auth/login -H 'Content-Type: application/json' \
  -d '{"login":"admin","password":"admin12345"}'
```

### 5.2. Me (joriy foydalanuvchi) — hammasi `user`

| Method | Path | Tavsif |
|---|---|---|
| GET / PATCH / DELETE | `/api/me` | profil; `PATCH {display_name, bio, avatar_url}`; `DELETE {password}` → 30 kunlik o'chirish |
| PUT | `/api/me/password` | `{old_password, new_password}` → yangi `Session` |
| POST | `/api/me/verify-email` | tasdiqlash xatini qayta yuborish |
| GET | `/api/me/posts?status=` | o'z postlari (draft/scheduled/published/unlisted) |
| GET | `/api/me/feed` | kuzatilgan mualliflar va teglar |
| GET | `/api/me/for-you` | reytingli feed |
| GET / POST | `/api/me/hidden` | yashirilganlar; `{kind: post/author/tag, target}` |
| DELETE | `/api/me/hidden/{kind}/{target}` | |
| PUT / DELETE | `/api/me/pin` | `{post_id}` |
| GET | `/api/me/stats`, `/api/me/stats/{id}?days=` | muallif statistikasi |
| GET | `/api/me/bookmarks`, `/api/me/tags`, `/api/me/publications`, `/api/me/lists` | |
| GET | `/api/me/notifications` | `meta.unread` bilan |
| POST | `/api/me/notifications/read` | `{ids: []}` yoki `{all: true}` (bo'sh `ids` = hech narsa) |
| GET | `/api/me/notifications/stream` | SSE |
| GET | `/api/me/sessions` | qurilmalar (`current`) |
| DELETE | `/api/me/sessions/{id}` | qurilmani chiqarish |
| GET | `/api/me/2fa` | `{enabled, backup_codes_left}` |
| POST | `/api/me/2fa/setup` | `{secret, otpauth_url}` |
| POST | `/api/me/2fa/enable` | `{code}` → 10 backup kod |
| POST | `/api/me/2fa/disable` | `{password, code}` |
| POST | `/api/me/2fa/backup-codes` | `{code}` → yangi kodlar |
| GET | `/api/me/blocks`, `/api/me/mutes` | |
| GET | `/api/me/suggestions/users?limit=` | kimni kuzatish |

### 5.3. Postlar

| Method | Path | Auth | Tavsif |
|---|---|---|---|
| GET | `/api/posts?q=&tag=&category=&label=&page=&limit=&cursor=` | — | published postlar, qidiruv |
| GET | `/api/posts/trending?days=&limit=` | — | unikal ko'rishlar bo'yicha |
| GET | `/api/posts/{id}`, `/api/slug/{slug}` | opt | `body_html`, `views`, `my_claps`, `liked`, `bookmarked` |
| POST | `/api/posts` | `post.create` | `Draft` → 201 |
| PUT | `/api/posts/{id}` | muallif / pub. editor / `post.update` | `Draft` |
| DELETE | `/api/posts/{id}` | muallif / `post.delete` | 204 |
| POST | `/api/posts/import` | `post.create` | `{url}` → draft |
| POST | `/api/posts/{id}/view` | opt | unikal ko'rish |
| POST | `/api/posts/{id}/read` | opt | `{progress: 0–1, seconds}` |
| POST | `/api/posts/{id}/clap` | user | `{count: 1–50}` |
| POST / DELETE | `/api/posts/{id}/like` | user | 1 clap / hammasini olish |
| POST / DELETE | `/api/posts/{id}/bookmark` | user | |
| GET / POST | `/api/posts/{id}/highlights` | opt / user | `{top, mine}` / `{start, end}` |
| DELETE | `/api/highlights/{id}` | egasi / `highlight.delete` | |
| GET | `/api/posts/{id}/related?limit=` | opt | |
| GET | `/api/posts/{id}/series` | opt | position, prev/next |
| GET | `/api/posts/{id}/revisions` | tahrirlovchi | |
| GET | `/api/posts/{id}/revisions/{version}` | tahrirlovchi | body + diff |
| POST | `/api/posts/{id}/revisions/{version}/restore` | tahrirlovchi | |

`Draft`:

```json
{
  "title": "K8s tips", "subtitle": "", "body": "# Markdown…",
  "status": "draft | scheduled | published | unlisted",
  "publish_at": "2026-10-10T09:00:00Z",
  "category_id": 0, "publication_id": 0,
  "cover_url": "/api/uploads/ab12….jpg", "canonical_url": "",
  "tags": ["kubernetes"], "label_ids": [1]
}
```

### 5.4. Izohlar

| Method | Path | Auth | Tavsif |
|---|---|---|---|
| GET | `/api/posts/{id}/comments` | opt | tekis ro'yxat: `parent_id`, `likes`, `liked` |
| GET | `/api/posts/{id}/comments/stream` | — | SSE: `{event: created/updated/deleted, comment}` |
| POST | `/api/posts/{id}/comments` | user | `{text, parent_id}` |
| PUT / DELETE | `/api/comments/{id}` | muallif / moderator | `{text}` |
| POST / DELETE | `/api/comments/{id}/like` | user | |

### 5.5. Series va reading list

| Method | Path | Auth |
|---|---|---|
| POST | `/api/series` | `post.create` — `{title, description}` |
| GET | `/api/series/{slug}` | opt (muallif draft'larni ham ko'radi) |
| PATCH / DELETE | `/api/series/{slug}` | muallif / `post.update` |
| PUT | `/api/series/{slug}/posts` | `{post_ids}` o'qish tartibida |
| GET | `/api/users/{username}/series` | — |
| POST | `/api/lists` | user — `{name, description, private}` |
| GET / PATCH / DELETE | `/api/lists/{slug}` | opt / egasi |
| GET | `/api/lists/{slug}/posts` | opt |
| PUT / DELETE | `/api/lists/{slug}/posts/{id}` | egasi |
| GET | `/api/users/{username}/lists` | opt (begonalarga faqat public) |

### 5.6. Taksonomiya

| Method | Path | Auth |
|---|---|---|
| GET | `/api/categories` | — |
| POST / DELETE | `/api/categories`, `/api/categories/{id}` | `category.write` (admin) — `{name}` |
| GET | `/api/categories/{id}/posts` | — |
| GET | `/api/labels` | — |
| POST / DELETE | `/api/labels`, `/api/labels/{id}` | `label.write` (admin) — `{name, color}` |
| GET | `/api/tags` | — (son bilan) |
| POST / DELETE | `/api/tags/{tag}/follow` | user |

### 5.7. Foydalanuvchilar

| Method | Path | Auth |
|---|---|---|
| GET | `/api/users/{username}` | opt — followers, `is_following` |
| GET | `/api/users/{username}/posts`, `/followers`, `/following` | — |
| POST / DELETE | `/api/users/{username}/follow` | user |
| POST / DELETE | `/api/users/{username}/subscribe` | user (email obuna) |
| POST | `/api/unsubscribe?s=&a=&sig=` | — (imzoli havola) |
| POST / DELETE | `/api/users/{username}/block` | user |
| POST / DELETE | `/api/users/{username}/mute` | user |

### 5.8. Publikatsiyalar

| Method | Path | Auth |
|---|---|---|
| POST | `/api/publications` | user — `{slug, name, description, avatar_url}` |
| GET | `/api/publications/{slug}` | — |
| PATCH | `/api/publications/{slug}` | owner, editor |
| DELETE | `/api/publications/{slug}` | owner |
| GET | `/api/publications/{slug}/posts`, `/members` | — |
| PUT | `/api/publications/{slug}/members/{username}` | owner (editor/writer), editor (writer) — `{role}` |
| DELETE | `/api/publications/{slug}/members/{username}` | owner, editor, o'zi |

### 5.9. Moderatsiya va admin

| Method | Path | Auth |
|---|---|---|
| POST | `/api/reports` | user — `{target_type, target_id, reason, note}` |
| GET | `/api/admin/reports?status=` | `report.moderate` |
| PUT | `/api/admin/reports/{id}` | `report.moderate` — `{status: resolved/dismissed, remove_content}` |
| GET | `/api/admin/users?q=` | `user.read` |
| GET | `/api/admin/comments` | `comment.moderate` |
| GET | `/api/admin/stats` | `stats.read` (admin) |
| GET | `/api/admin/bans` | `user.ban` |
| GET / PUT / DELETE | `/api/admin/users/{username}/ban` | `user.ban` — `PUT {reason, until?}` |
| * | `/api/guard/*` | admin — Guard API: rollar, ruxsatlar, ABAC siyosatlari, sessiyalar, API kalitlar, audit. `/api/guard/auth/login` va `/register` yopiq (404). |

### 5.10. Media, feedlar, ops

| Method | Path | Auth |
|---|---|---|
| POST | `/api/uploads` | `upload.create` — multipart `file` |
| GET | `/api/uploads/{key...}` | — |
| GET | `/api/feed.xml`, `/api/users/{username}/feed.xml` | — RSS |
| GET | `/api/sitemap.xml` | — |
| GET | `/api/healthz` | — `{postgres, redis, minio}` yoki 503 |
| GET | `/metrics` | — Prometheus (ichki `METRICS_ADDR` port; public portda faqat `METRICS_TOKEN` bearer bilan) |
| GET | `/api/docs/` | Spector konsol (`DOCS_KEY` bilan himoyalash mumkin), `/api/docs/openapi.json` |

---

## 6. Ishga tushirish va konfiguratsiya

```bash
cd Backend/monolith/golang
docker compose up -d postgres redis minio mailpit   # pg :5433, redis :6380, minio :9000/:9001, mailpit :8025
cp .env.example .env
go run ./cmd/app                                    # :8080, migratsiyalar avtomatik (advisory lock bilan)
go run ./cmd/worker                                 # ixtiyoriy: fon vazifalari alohida (API'da WORKER=false)
go run ./cmd/migrate                                # ixtiyoriy: faqat migratsiya (release job)
# yoki butun stek:
docker compose up -d --build
```

Startda: errorx kodlar reestri tekshiriladi → Postgres + migratsiya → Redis + kesh reset → Guard + migratsiya + seed (rollar/ruxsatlar/siyosatlar) → MinIO → super admin (`ADMIN_*`) → worker.

### Muhim env o'zgaruvchilar

| O'zgaruvchi | Default | Izoh |
|---|---|---|
| `APP_ENV` | `production` | `dev` — dev kalitlarga ruxsat; `production` — zaif/bo'sh maxfiy qiymatlar bilan ishga tushmaydi |
| `PORT` | `8080` | |
| `METRICS_ADDR` | `:9090` | `/metrics` uchun ichki listener |
| `DB_MAX_CONNS`, `DB_MIN_CONNS`, `DB_MAX_CONN_LIFETIME`, `DB_STATEMENT_TIMEOUT` | `20`, `2`, `30m`, `5s` | pool va so'rov limiti |
| `MIGRATE_ON_START` | `true` | `false` — `cmd/migrate` alohida ishlatilsa |
| `CORS_ORIGINS` | `SITE_URL`, `http://localhost:8082` | vergul bilan |
| `TRUSTED_PROXIES` | xususiy tarmoqlar + loopback | `X-Real-IP` qabul qilinadigan peer'lar |
| `DATABASE_URL` | `postgres://blog:blog@localhost:5433/blog?sslmode=disable` | |
| `REDIS_URL` | `redis://localhost:6380/0` | |
| `ADMIN_USERNAME/EMAIL/PASSWORD` | — | super admin seed |
| `S3_ENDPOINT/ACCESS_KEY/SECRET_KEY/BUCKET/USE_SSL` | `localhost:9000`, `minio`, `minio12345`, `uploads`, `false` | |
| `SMTP_ADDR`, `MAIL_FROM` | —, `no-reply@iblog.local` | bo'sh SMTP → xotirada |
| `SITE_URL` | `http://localhost:8081` | email, RSS, sitemap havolalari |
| `PUBLIC_URL` | `http://localhost:8080` | unsubscribe havolalari, docs |
| `REQUIRE_VERIFIED_EMAIL` | `true` | |
| `MFA_KEY` | — (dev'da avtomatik) | **production'da majburiy**, ≥ 32 belgi (`openssl rand -hex 32`); keyin o'zgartirish 2FA'ni buzadi |
| `UNSUBSCRIBE_KEY` | — (dev'da avtomatik) | unsubscribe havolalari imzosi, ≥ 32 belgi |
| `AUDIT_EMAIL_KEY` | — | hex ≥ 32 bayt, audit'da keyed `email_hmac` |
| `PASSWORD_HASH_*` | `65536`, `3`, `2` | argon2id; o'zgarsa keyingi loginda rehash |
| `TRUST_PROXY` | `false` | `X-Real-IP` |
| `WORKER` | `true` | fon vazifalari shu jarayonda; compose'da `false`, alohida `worker` servisi |
| `IMPORT_ALLOW_PRIVATE` | `false` | faqat testlar uchun |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | — | tracing |
| `DOCS_DIR/KEY/PRODUCTION` | `.`, —, `false` | Spector |

### Testlar

```bash
go test -race -short ./...   # unit
go test -race ./...          # + integratsiya (testcontainers: Postgres, Redis, MinIO — Docker kerak)
```

### Production checklist

- `APP_ENV=production` (default). `MFA_KEY`, `UNSUBSCRIBE_KEY`, `AUDIT_EMAIL_KEY`, `ADMIN_PASSWORD`, S3, DB kalitlarini o'rnating — zaif qiymatlar bilan ilova ishga tushmaydi.
- Proksi ortida `TRUST_PROXY=true`, `TRUSTED_PROXIES`ga proksi manzili, proksi `X-Real-IP`ni o'rnatsin.
- `METRICS_ADDR` portini tashqariga ochmang.
- Worker'ni API'dan ajrating (`cmd/worker`), migratsiyani release job sifatida (`cmd/migrate`, `MIGRATE_ON_START=false`).
- `DOCS_KEY` / `DOCS_PRODUCTION` bilan API konsolni yoping.
- Bir nechta replika bo'lsa: worker'ni bitta jarayonda qoldiring yoki asynq'ga ishoning (task ID'lar idempotent), sweep `Unique(1m)`.
- `IMPORT_ALLOW_PRIVATE=false` bo'lishi shart.
