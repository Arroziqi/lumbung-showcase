# Security and authentication

[← Back to the README](../README.md) · [Architecture](architecture.md) · [Data model](data-model.md)

Security is "default on" in the project constitution: hashed passwords, hashed tokens,
parameterized queries, least privilege, no secrets in code or logs. The baseline follows
OWASP ASVS level 1.

## Sessions: short access tokens, rotating refresh tokens

| Item | Decision |
| ---- | -------- |
| Password hashing | Argon2id (64 MiB memory, 3 iterations, parallelism 2); parameters stored in the hash so they can be raised later |
| Access token | JWT signed with **EdDSA (Ed25519)**, valid **15 minutes**; no household or role claims (resolved on every request) |
| Refresh token | 32 random bytes, valid **30 days sliding**, **rotated on every use**, stored only as a SHA-256 hash |
| Refresh cookie | `Secure; HttpOnly; SameSite=Lax; Path=/api/v1/auth`, first-party because the web proxies the API |
| Reuse detection | Presenting an already-rotated refresh token **revokes the whole session family** |
| Key rotation | Keys have a `kid`; the verifier accepts the current and the previous key |
| CSRF | Refresh and logout also require a custom request header; every other endpoint uses a Bearer token, not cookies |

```mermaid
sequenceDiagram
  autonumber
  actor U as User
  participant W as Web app
  participant A as API: identity
  participant DB as identity.sessions
  U->>W: email + password
  W->>A: POST /auth/login
  A->>A: Argon2id verify, rate limit 5/min per email+IP
  A->>DB: new session (family F, hash of refresh token R1)
  A-->>W: access JWT (15 min) + Set-Cookie R1 (HttpOnly)
  Note over W: the access token lives in memory only
  W->>A: API calls with Authorization: Bearer JWT
  Note over W,A: 15 minutes later the JWT expires
  W->>A: POST /auth/refresh (cookie R1 + custom header)
  A->>DB: find hash(R1): valid, not rotated?
  A->>DB: mark R1 rotated, store hash(R2) in family F
  A-->>W: new JWT + Set-Cookie R2
  rect rgba(220, 38, 38, 0.08)
    Note over U,DB: An attacker replays the stolen, already-rotated R1
    W->>A: POST /auth/refresh (cookie R1)
    A->>DB: R1 already rotated → token reuse!
    A->>DB: revoke every session in family F
    A-->>W: 401: everyone on that family signs in again
  end
```

```mermaid
stateDiagram-v2
  [*] --> active: login
  active --> rotated: refresh (a new token replaces it)
  rotated --> [*]
  active --> revoked: logout, password reset,<br/>or reuse detected in the family
  rotated --> revoked: reuse detected
  active --> expired: 30 days without use
  revoked --> [*]
  expired --> [*]
```

## Password reset and invitations

- Reset tokens: 32 random bytes, SHA-256 at rest, valid 60 minutes, single use; a newer
  request invalidates an older one; a successful reset **signs out every session**.
- Invitation and reset tokens travel in the URL **fragment** (`/invite#t=…`), so they never
  reach server logs or `Referer` headers.
- Accepting an invitation locks its row, so a link is used once even when two people accept
  at the same moment (tested with concurrent requests).

## Authorization and tenant isolation

The household is the tenant. Every household-scoped row has `household_id`, every query
filters by it, and every endpoint checks membership first (404 for non-members, so IDs of
other households cannot be probed).

| Role | Can |
| ---- | --- |
| Owner | everything a member can, plus budgets, categories, members, invitations, the family group, and editing anyone's entries |
| Member | record, edit and cancel **their own** entries, read everything in the household |

The authorization suite enumerates **every operation in the OpenAPI contract** and runs it as
anonymous (401), non-member (404), member and owner, plus creator vs non-creator for edits. A
static test fails if a new operation has no rows. The chat has its own matrix for every chat
path.

## Other controls

| Area | Control |
| ---- | ------- |
| SQL | Parameterized queries only (pgx, sqlc) |
| Input | 1 MiB request limit; validation in the HTTP adapter, the domain and database constraints |
| Rate limits | Login 5/min per email+IP, register 5/hour per IP, password reset 3/hour per email, invitation accept 10/hour per IP, chat 30 messages/min |
| Client IP | Read from `X-Forwarded-For` using only the configured number of trusted proxy hops |
| Secrets | Environment variables validated at startup; the Telegram token is never logged and never returned in errors (tested) |
| Logs | Structured JSON with request ID; emails masked (`a***@mail.com`); no tokens or passwords |
| Photos | Receipt images and OCR text are never stored or logged |
| Profile photos | Re-encoded on the server (pure-Go WebP, metadata stripped), max 256×256 and 200 KB |
| Dependencies | `govulncheck` and `pnpm audit` (high/critical) on every pull request |
| Test-only features | The test clock, fake Telegram and fake OCR refuse to start unless `APP_ENV=test` |
