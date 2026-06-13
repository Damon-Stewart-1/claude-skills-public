# Productive.io Project Wiki

Last updated: 2026-05-04
Update cadence: weekly (manually, or via /sync-context-w-productive plugin debrief)

Use this as a first-pass lookup before fetching from the API. Always confirm with the user before logging time.

## Active Projects

| Client | Project Name | productive_id | Notes |
|--------|-------------|---------------|-------|
| Earned Impact (Internal) | EI Founders | 854085 | Damon's internal strategy, ops, tooling |
| Earned Impact (Internal) | Earned Impact: Launch 2026 | 859192 | Website, brand, new client pipeline |
| Zenith | Zenith Group Advisors | 592339 | HubSpot, outbound, GTM. NOT 917213. |
| CPI | Chicago Psychoanalytic Institute | 491251 | Events, sponsor packets. NOT 784504. |
| ICSW | Institute for Clinical Social Work | (lookup) | Enrollment dashboard, ads management |
| Synchrony | Synchrony Behavioral Health / Yellowbrick | (lookup) | GTM, ads, CRO |
| Kamari | Kamari Coffee | (lookup) | SF coffee catering. Always "Kamari Coffee." |
| Pinx | Pinx Catering | (lookup) | Brand guide, dashboard |
| Dr. Adam | Dr. Adam / Sexual Genius | (lookup) | PR plan, media training |
| TryChad | TryChad / SuFen | (lookup) | Command center, outbound |
| AND | AND Group | (lookup) | B2B MSP, AI outbound |

## Task List Notes

Task list IDs change frequently and must always be fetched via API. Do not hardcode them.
Use: `GET /api/v2/task_lists?filter[project_id]={PROJECT_ID}`

Common task list names across projects:
- "Claude-Code-Team-Setup" -- AI tooling and Claude Code work
- "Marketing" -- campaigns, content, ads
- "Strategy" -- positioning, GTM, planning
- "Operations" -- admin, reporting, internal
- "Development" -- web builds, dashboards, integrations

## Budget (EI Founder Work)

deal_id: 3709281 (attach to all EI Founders tasks)

## Known ID Corrections

| Wrong ID | Correct ID | Client |
|----------|-----------|--------|
| 917213 | 592339 | Zenith Group Advisors |
| 784504 | 491251 | Chicago Psychoanalytic Institute |

## How to Look Up a Missing Project ID

```bash
printf 'header = "Content-Type: application/vnd.api+json"\nheader = "X-Auth-Token: %s"\nheader = "X-Organization-Id: 31234"\n' "${TOKEN}" | \
  curl -s --globoff --config - -X GET \
  "https://api.productive.io/api/v2/projects?filter[status]=1&sort=-updated_at&page[size]=25"
```

Find the project by name, copy its `id`, and update this wiki.
