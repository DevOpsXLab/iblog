# iBlog — Ma'lumotlar bazasi diagrammasi

> PostgreSQL 18. Manba: `Backend/monolith/golang/migrations/00001`–`00022` (goose, startda avtomatik). Guard o'z `guard_*` jadvallarini (akkaunt, parol xeshi, sessiya, rol, ruxsat, siyosat, audit) alohida migratsiya qiladi; ular `users.id` ga bog'lanadi va bu yerda ko'rsatilmagan.
>
> Diagrammalar Mermaid'da — GitHub, VS Code (Markdown Preview Mermaid) va GitLab o'zi chizadi.

## 1. Umumiy ER diagramma

```mermaid
erDiagram
    users ||--o{ posts : "yozadi"
    users ||--o{ comments : "yozadi"
    categories |o--o{ posts : "kategoriya"
    publications |o--o{ posts : "ichida"
    users |o--o| posts : "pinned_post_id"

    posts ||--o{ comments : "ega"
    comments |o--o{ comments : "parent_id (reply)"

    users ||--o{ likes : ""
    posts ||--o{ likes : "clap"
    users ||--o{ comment_likes : ""
    comments ||--o{ comment_likes : ""
    users ||--o{ bookmarks : ""
    posts ||--o{ bookmarks : ""
    users ||--o{ highlights : ""
    posts ||--o{ highlights : ""
    posts ||--o{ post_reads : ""
    users |o--o{ post_reads : ""

    posts ||--o{ post_labels : ""
    labels ||--o{ post_labels : ""
    posts ||--o{ post_revisions : "versiyalar"
    users |o--o{ post_revisions : "editor_id"

    users ||--o{ series : "muallif"
    series ||--o{ series_posts : ""
    posts ||--o| series_posts : "max 1 seriya"

    users ||--o{ lists : "egasi"
    lists ||--o{ list_items : ""
    posts ||--o{ list_items : ""

    publications ||--o{ publication_members : ""
    users ||--o{ publication_members : ""

    users ||--o{ follows : "follower_id"
    users ||--o{ follows : "followee_id"
    users ||--o{ tag_follows : ""
    users ||--o{ user_relations : "user_id"
    users ||--o{ user_relations : "target_id"
    users ||--o{ email_subscriptions : "subscriber_id"
    users ||--o{ email_subscriptions : "author_id"
    users ||--o{ feed_hides : ""

    users ||--o{ notifications : "qabul qiladi"
    users |o--o{ notifications : "actor_id"
    posts |o--o{ notifications : ""
    comments |o--o{ notifications : ""

    users ||--o{ reports : "reporter_id"
    users |o--o{ reports : "resolved_by"

    users ||--o| user_mfa : "2FA"
    users ||--o{ user_backup_codes : ""
    users ||--o| user_sanctions : "ban/suspend"
    users |o--o{ user_sanctions : "actor_id"
```

## 2. Kontent yadrosi

```mermaid
erDiagram
    users {
        serial id PK
        text username UK "lower() unique"
        text email UK "lower() unique"
        timestamptz email_verified_at
        timestamptz deleted_at "30 kun grace"
        text display_name
        text bio
        text avatar_url
        int pinned_post_id FK
        timestamptz created_at
    }
    posts {
        serial id PK
        text title
        text subtitle
        text slug UK
        text status "draft|scheduled|published|unlisted"
        text body "Markdown"
        int reading_time
        timestamptz publish_at "scheduled"
        timestamptz published_at
        text author
        int user_id FK
        int category_id FK
        int publication_id FK
        text cover_url
        text canonical_url
        text_arr tags "GIN"
        int likes "clap qilganlar soni"
        int claps "jami"
        tsvector search "GENERATED, GIN"
        timestamptz created_at
        timestamptz updated_at
    }
    comments {
        serial id PK
        int post_id FK
        int parent_id FK
        int user_id FK
        text author
        text text
        int likes
        timestamptz edited_at
        timestamptz created_at
    }
    categories {
        serial id PK
        text name UK
    }
    labels {
        serial id PK
        text name UK
        text color "#rrggbb"
    }
    post_labels {
        int post_id PK,FK
        int label_id PK,FK
    }
    post_revisions {
        serial id PK
        int post_id FK
        int version "UNIQUE(post_id,version)"
        text title
        text subtitle
        text body
        int editor_id FK
        timestamptz created_at
    }
    series {
        serial id PK
        int user_id FK
        text slug UK
        text title
        text description
    }
    series_posts {
        int series_id PK,FK
        int post_id PK,FK "UNIQUE"
        int position
    }
    publications {
        serial id PK
        text slug UK
        text name
        text description
        text avatar_url
    }
    publication_members {
        int publication_id PK,FK
        int user_id PK,FK
        text role "owner|editor|writer"
    }

    users ||--o{ posts : ""
    categories |o--o{ posts : ""
    publications |o--o{ posts : ""
    posts ||--o{ comments : ""
    comments |o--o{ comments : "reply"
    posts ||--o{ post_labels : ""
    labels ||--o{ post_labels : ""
    posts ||--o{ post_revisions : ""
    series ||--o{ series_posts : ""
    posts ||--o| series_posts : ""
    publications ||--o{ publication_members : ""
    users ||--o{ publication_members : ""
```

## 3. Engagement va ijtimoiy

```mermaid
erDiagram
    likes {
        int user_id PK,FK
        int post_id PK,FK
        int claps "1-50"
        timestamptz created_at
    }
    comment_likes {
        int user_id PK,FK
        int comment_id PK,FK
    }
    bookmarks {
        int user_id PK,FK
        int post_id PK,FK
    }
    highlights {
        serial id PK
        int user_id FK
        int post_id FK
        text text
        int start_offset "rune"
        int end_offset "> start"
    }
    post_reads {
        int post_id PK,FK
        text reader PK "user:id | ip:addr"
        int user_id FK
        timestamptz read_at
    }
    lists {
        serial id PK
        int user_id FK
        text slug UK
        text name
        bool private
    }
    list_items {
        int list_id PK,FK
        int post_id PK,FK
        timestamptz added_at
    }
    follows {
        int follower_id PK,FK
        int followee_id PK,FK "CHECK != follower"
        timestamptz created_at
    }
    tag_follows {
        int user_id PK,FK
        text tag PK
    }
    user_relations {
        int user_id PK,FK
        text kind PK "block|mute"
        int target_id PK,FK
    }
    feed_hides {
        int user_id PK,FK
        text kind PK "post|author|tag"
        text target PK
    }
    email_subscriptions {
        int subscriber_id PK,FK
        int author_id PK,FK
    }
    notifications {
        bigserial id PK
        int user_id FK
        text type
        int actor_id FK
        int post_id FK
        int comment_id FK
        timestamptz read_at
        timestamptz created_at
    }

    lists ||--o{ list_items : ""
```

## 4. Xavfsizlik va moderatsiya

```mermaid
erDiagram
    user_mfa {
        int user_id PK,FK
        text secret "MFA_KEY bilan shifrlangan"
        timestamptz enabled_at "NULL = setup kutilmoqda"
        bigint last_step "TOTP replay himoyasi"
    }
    user_backup_codes {
        int user_id PK,FK
        text code_hash PK "SHA-256"
        timestamptz used_at
    }
    user_sanctions {
        int user_id PK,FK
        text reason
        timestamptz until "NULL = ban"
        int actor_id FK
    }
    reports {
        serial id PK
        int reporter_id FK
        text target_type "post|comment|user"
        int target_id "polimorf, FK yo'q"
        text reason "spam|abuse|harassment|off_topic|other"
        text note
        text status "open|resolved|dismissed"
        int resolved_by FK
        timestamptz resolved_at
    }
    users ||--o| user_mfa : ""
    users ||--o{ user_backup_codes : ""
    users ||--o| user_sanctions : ""
    users ||--o{ reports : ""
```

## 5. O'chirish qoidalari (ON DELETE)

| Bog'lanish | Qoida |
|---|---|
| `users` o'chirilsa | `posts.user_id`, `comments.user_id`, `post_revisions.editor_id`, `reports.resolved_by`, `user_sanctions.actor_id`, `post_reads.user_id` → `SET NULL`; qolgan barcha bog'liq qatorlar → `CASCADE` |
| `posts` o'chirilsa | comments, likes, bookmarks, highlights, post_labels, post_revisions, series_posts, list_items, post_reads, notifications → `CASCADE`; `users.pinned_post_id` → `SET NULL` |
| `comments` o'chirilsa | javoblar (`parent_id`), comment_likes, notifications → `CASCADE` |
| `categories` / `publications` o'chirilsa | `posts.category_id` / `posts.publication_id` → `SET NULL` |
| `reports.target_id` | FK yo'q (polimorf) — target o'chsa report qoladi |

## 6. Indekslar

| Jadval | Indeks | Maqsad |
|---|---|---|
| posts | `posts_slug_idx` UNIQUE | slug orqali o'qish |
| posts | `posts_sort_key_idx` (`COALESCE(published_at, publish_at, updated_at) DESC, id DESC`) | keyset pagination |
| posts | `posts_published_idx` WHERE status='published' | ro'yxatlar |
| posts | `posts_scheduled_idx` (publish_at) WHERE status='scheduled' | sweep |
| posts | `posts_search_idx` GIN, `posts_tags_idx` GIN | qidiruv, teg filtri |
| posts | `user_id`, `category_id`, `publication_id` | filtrlar |
| comments | `(post_id, id)`, `parent_id`, `user_id` | pagination, replylar |
| follows | `(follower_id, created_at DESC)`, `(followee_id, created_at DESC)` | followers/following |
| notifications | `(user_id, id DESC)` | inbox |
| reports | UNIQUE `(reporter_id, target_type, target_id)` WHERE status='open' | bitta ochiq report |
| reports | `(status, id DESC)`, `(target_type, target_id)` | moderatsiya navbati |
| user_sanctions | `until` WHERE until IS NOT NULL | muddati tugaganlarni ochish |
| users, categories, labels | `lower(...)` UNIQUE | registrdan qat'i nazar unikal |

## 7. Redis (DB tashqarisidagi holat)

| Kalit | Tur | TTL | Maqsad |
|---|---|---|---|
| `views:post:{id}` | HyperLogLog | — | unikal ko'rishlar |
| `trending:YYYYMMDD` | ZSET | 31 kun | kunlik trending |
| `cache:ver`, `cache:{ver}:{uri}` | string | 5 daqiqa | anonim GET kesh |
| `mfa:{sha256(token)}` | hash | 5 daqiqa | 2FA challenge (≤ 5 urinish) |
| `mfa:user:{id}` | counter | 15 daqiqa | ≤ 10 urinish / user |
| reset / `verify` tokenlar | string | 1 soat / 48 soat | parol reset, email tasdiqlash |
| `notifications:{userId}`, `comments:{postId}` | Pub/Sub | — | SSE |
| `asynq:*` | — | — | fon vazifalari |
