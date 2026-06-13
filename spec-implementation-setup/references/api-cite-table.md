# API citation table

One canonical doc URL per vendor endpoint this skill calls. Phase 0.5.3 deliverable. Refreshed at the next plan revision; treat any link older than 12 months as suspect and re-verify before changing the calling script.

## Endpoints

| Vendor | Purpose | HTTP verb + path | Auth | Doc URL | Status |
|---|---|---|---|---|---|
| FullEnrich | Key validation probe | `GET https://app.fullenrich.com/api/v2/account/keys/verify` | `Authorization: Bearer ${KEY}` | https://docs.fullenrich.com/api/v2/account/keys/verify/get.md | verified-via-docs |
| FullEnrich | Bulk contact enrichment | `POST https://app.fullenrich.com/api/v2/contact/enrich/bulk` | `Authorization: Bearer ${KEY}` | https://docs.fullenrich.com/api/v2/contact/enrich/bulk/post.md | verified-via-docs |
| FullEnrich | Authentication pattern | n/a | `Authorization: Bearer YOUR_API_KEY` | https://docs.fullenrich.com/api/v2/general/authentication.md | verified-via-docs |
| n8n | Create workflow | `POST ${N8N_BASE}/api/v1/workflows` | `X-N8N-API-KEY: ${TOKEN}` | https://docs.n8n.io/api/api-reference/ | partial |
| n8n | Activate workflow | `POST ${N8N_BASE}/api/v1/workflows/:id/activate` | `X-N8N-API-KEY: ${TOKEN}` | https://docs.n8n.io/api/api-reference/ | partial |
| HubSpot | Owners probe (auth + scope test) | `GET https://api.hubapi.com/crm/v3/owners` | `Authorization: Bearer ${TOKEN}`, scope `crm.objects.owners.read` | https://developers.hubspot.com/docs/api/crm/owners | verified-via-docs |
| HubSpot | Create custom property on contacts | `POST https://api.hubapi.com/crm/v3/properties/contacts` | `Authorization: Bearer ${TOKEN}`, scope `crm.schemas.contacts.write` | https://developers.hubspot.com/docs/api/crm/properties | verified-via-docs |
| HubSpot | Create custom property on deals | `POST https://api.hubapi.com/crm/v3/properties/deals` | `Authorization: Bearer ${TOKEN}`, scope `crm.schemas.deals.write` | https://developers.hubspot.com/docs/api/crm/properties | verified-via-docs |
| Pipedrive | Users probe (auth test) | `GET ${PIPEDRIVE_BASE}/api/v1/users/me` | `api_token=${TOKEN}` query OR `Authorization: Bearer ${TOKEN}` | https://developers.pipedrive.com/docs/api/v1/Users#getCurrentUser | verified-via-docs |
| Pipedrive | Create person field | `POST ${PIPEDRIVE_BASE}/api/v2/personFields` | same as above | https://developers.pipedrive.com/docs/api/v1/PersonFields | verified-via-docs |
| Pipedrive | Create deal field | `POST ${PIPEDRIVE_BASE}/api/v2/dealFields` | same as above | https://developers.pipedrive.com/docs/api/v1/DealFields | verified-via-docs |

## Divergences surfaced during Phase 0.5

1. **Pipedrive v1 vs v2 split.** The probe endpoint (`/users/me`) is v1; the field-creation endpoints (`/personFields`, `/dealFields`) are v2. The plan body originally cited v1 for both. `setup-crm.sh` uses v1 for the probe and v2 for the writes. Document this in the script header so a future reader does not "normalize" the version and break the writes.

2. **FullEnrich host is `app.fullenrich.com`, not `api.fullenrich.com`.** Plan body had `api.fullenrich.com` in one place. Use the documented host.

3. **n8n doc pages returned navigation-only content on WebFetch.** The endpoints in the table are widely cited in the n8n community and in the existing TryChad pipeline; the `X-N8N-API-KEY` header is the documented convention. Marked `partial` in the status column. If a future change to n8n's API ages the create + activate flow, the failure will surface as a non-200 in `setup-orchestrator.sh`'s post-create verify step. Re-fetch the docs and update this row.

## Status legend

- `verified-via-docs`: WebFetch returned the URL, the endpoint path, and either the auth pattern or the request shape verbatim from the doc page.
- `partial`: WebFetch returned the URL and partial info (e.g., navigation only). Cross-checked against well-known external sources or the existing TryChad implementation.
- `unverified`: doc URL could not be found OR could not be fetched. Block Phase 4 commit until resolved or until the slot is downgraded to "manual setup needed" stub.

No row currently sits at `unverified`. If a row drops to `unverified` in a future revision, surface to user before continuing Phase 4 work.

## How to extend this table

When v2.x adds a new vendor (Apollo via the `apollo-enrich` sub-skill upgrade, Clay, Customer.io, Zapier as more than stubs), append a row per endpoint. Status column is required. Block the v2.x phase on row reaching `verified-via-docs` OR explicit user sign-off to ship `partial`.
