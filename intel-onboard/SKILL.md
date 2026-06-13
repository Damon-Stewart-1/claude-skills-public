---
name: intel-onboard
description: Onboard a new client to the Intel Dashboard conversion tracking audit. Discovers GA4/GTM IDs, configures env vars, grants service account access, runs the audit, and generates a fix list.
trigger: onboard client to intel, set up conversion audit, intel onboard, /intel-onboard
---

# Intel Dashboard — Client Conversion Audit Onboarding

Walk through the full conversion tracking setup for a new Intel Dashboard client. This complements the `/gcp-client-setup` command (BigQuery/GCP infra) by covering the tracking + audit layer.

## Prerequisites

Before running this skill, ensure:
- The client's BigQuery dataset (`{client_id}_intel`) already exists
- Google Ads credentials are configured (MCC access, developer token, refresh token)
- The Intel Dashboard project is at `/Users/damon/Earned Impact Rebrand/intel-dashboard/`

## Steps

### 1. Discover Tracking IDs

Run the discovery script to find the client's GA4 property and GTM container:

```bash
cd "/Users/damon/Earned Impact Rebrand/intel-dashboard"
node scripts/discover-tracking-ids.js
```

This searches across all accessible GA4 properties and GTM containers. Note the output values:
- **GA4 Property ID** (numeric, e.g., `123456789`)
- **GTM Account ID** (numeric)
- **GTM Container ID** (numeric)

### 2. Add IDs to Environment

Add to `.env.local`:
```
GA4_PROPERTY_ID={discovered_value}
GTM_ACCOUNT_ID={discovered_value}
GTM_CONTAINER_ID={discovered_value}
```

Push to Vercel (all environments):
```bash
printf '%s' '{value}' | vercel env add GA4_PROPERTY_ID production --scope earned-impact-fka-amp-local
printf '%s' '{value}' | vercel env add GTM_ACCOUNT_ID production --scope earned-impact-fka-amp-local
printf '%s' '{value}' | vercel env add GTM_CONTAINER_ID production --scope earned-impact-fka-amp-local
```

Repeat for `preview` and `development` environments.

### 3. Grant Service Account Access

The service account `intel-pipeline@earned-impact-intel.iam.gserviceaccount.com` needs:

**GA4 (Google Analytics):**
1. Go to GA4 Admin → Property Access Management
2. Add the service account email with **Viewer** role

**GTM (Google Tag Manager):**
1. Go to GTM → Admin → Container Settings → User Management
2. Add the service account email with **Read** permission

### 4. Run the Conversion Audit

```bash
curl -H "Authorization: Bearer $CRON_SECRET" \
  "http://localhost:3000/api/audit/conversions?client={client_id}"
```

Or against production:
```bash
curl -H "Authorization: Bearer $CRON_SECRET" \
  "https://intel-dashboard-nine.vercel.app/api/audit/conversions?client={client_id}"
```

### 5. Interpret Results

The audit returns:
- **`gaps`**: What's missing or misconfigured (e.g., "no GA4 key events", "GTM has no GA4 config tag")
- **`recommendations`**: Specific steps to fix each gap
- **`errors`**: API access issues (permissions, missing config)
- **`google_ads`**: Conversion actions and whether GA4 imports exist
- **`ga4`**: Key events and data streams
- **`gtm`**: Tags, triggers, and published version status

Generate a numbered fix list from the gaps and recommendations. Prioritize:
1. Data flow issues (no data streams, no GTM config tag)
2. Missing conversion events (no GA4 key events)
3. Cross-reference gaps (GA4 events not imported to Ads)
4. Publishing issues (GTM draft not published)

### 6. Update SOP

After onboarding, update `SOP.md` section 1 with:
- The client's specific env var values (redacted — reference passwords app, not inline values)
- Any client-specific notes about their tracking setup
