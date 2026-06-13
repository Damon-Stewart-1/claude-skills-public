# FullEnrich API contract

FullEnrich is the locked primary waterfall enrichment vendor for v2. Per-client subaccounts use the agency model: each client has its own API key, its own credits, its own billing. Keychain naming `${client_slug}-fullenrich-key`. The optional `earned-impact-fullenrich-key` is for shared exploratory queries not billed to a specific client.

## Base URL

```
https://app.fullenrich.com/api/v2
```

Documented at `https://docs.fullenrich.com/api/v2/contact/enrich/bulk/post.md`. The host is `app.fullenrich.com`, NOT `api.fullenrich.com`. Easy to miss; the plan's pseudo-detection logic uses `api.fullenrich.com` in one place. Treat the docs as canonical.

## Authentication

Bearer token in the `Authorization` header.

```
Authorization: Bearer YOUR_API_KEY
```

Documented at `https://docs.fullenrich.com/api/v2/general/authentication.md`. The API key is per-account (per-client under the agency model). Retrieved from FullEnrich's dashboard.

## Request shape: key validation probe

```
GET https://app.fullenrich.com/api/v2/account/keys/verify
```

Docs: `https://docs.fullenrich.com/api/v2/account/keys/verify/get.md`. Returns 200 on a valid key, non-200 on invalid. Used by `detect-stack.sh` to confirm a Keychain entry has a live key behind it, and by `setup-fullenrich.sh` to fail fast on a rotated or revoked key before attempting any waterfall write.

```bash
curl --max-time 5 \
  -H "Authorization: Bearer ${API_KEY}" \
  https://app.fullenrich.com/api/v2/account/keys/verify
```

## Response shape: key validation probe

200 status with a JSON body confirming the key is valid. The exact body fields are not load-bearing for v2; `setup-fullenrich.sh` only checks the HTTP status. If the body shape is needed later (e.g., to surface plan tier or remaining credits), capture it on the first real run and update this reference.

## Request shape: bulk contact enrichment

```
POST https://app.fullenrich.com/api/v2/contact/enrich/bulk
```

Docs: `https://docs.fullenrich.com/api/v2/contact/enrich/bulk/post.md`.

```bash
curl --max-time 10 \
  -X POST \
  -H "Authorization: Bearer ${API_KEY}" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "<readable name visible in dashboard>",
    "providers": [<provider config>],
    "data": [<array of contact objects to enrich>]
  }' \
  https://app.fullenrich.com/api/v2/contact/enrich/bulk
```

Three required fields per the docs:
- `name`: a readable label shown in the FullEnrich dashboard.
- `providers`: provider configuration. Schema not fully visible in the public docs; capture on first real run.
- `data`: array of contact objects.

## Response shape: bulk contact enrichment

```json
{ "enrichment_id": "2db5ea61-1752-42cf-8ea1-ab1da060cd0a" }
```

A UUID for tracking the enrichment batch. Polling for completion status is via a separate endpoint not yet captured in this reference; v1 of `setup-fullenrich.sh` does not poll, it fires-and-forgets after recording the enrichment_id to the dispatch log.

## Idempotency note (load-bearing for setup-fullenrich.sh)

The bulk enrichment endpoint is NOT idempotent. Re-POSTing the same payload creates a second batch and consumes credits again. Before the first POST per client, `setup-fullenrich.sh` SHOULD probe for an existing waterfall configuration if FullEnrich exposes one (the docs reference account-level waterfall settings but the endpoint shape is not yet captured). v1 ships with the safer behavior: never re-POST if a `${slug}-fullenrich-key` Keychain entry already exists AND the verify endpoint returns 200 (interpreted as "already provisioned"). The user can force a re-POST in v2.x via a `--force` flag.

## Live probe deferred

Phase 0.5.2 captured the contract from public docs. No live curl was run because no `earned-impact-fullenrich-key` exists in Keychain yet. The first real client run (production validation, NOT smoke) will exercise the contract end-to-end. If the live response shape diverges from what is captured here, update this reference and re-cite from the responding payload.

## Failure modes

- 401 Unauthorized: key invalid, rotated, or revoked. `setup-fullenrich.sh` exits non-zero with "key invalid; re-run Phase 3 to re-confirm Keychain write."
- 429 Too Many Requests: account rate limit. Surface to user via stdout; do not retry inside the script.
- 5xx from FullEnrich side: surface to user; do not retry inside the script. The user re-runs the slot manually.
