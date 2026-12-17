# iBlog Go services (workspace)

This folder is not a repository. Each subfolder is its own Git repository:
`contracts`, `api-gateway`, `identity-service`, `content-service`,
`publication-service`, `media-service`, `engagement-service`, `social-service`, `notification-service`, `moderation-service`, `analytics-service`, `importer`. See `contracts/docs/PLAN.md`.

There is no shared Go library: each repo owns its `internal/platform/`. Contracts are copied in with `contracts/scripts/sync-proto.sh <repo>`. The old `platform-go` is kept, read-only, in `../_archive/platform-go`.

`go.work` here is for local editing across repos only; it is not committed anywhere.
