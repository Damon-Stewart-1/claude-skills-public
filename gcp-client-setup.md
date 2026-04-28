---
name: gcp-client-setup
description: "Use this skill when setting up a new GCP project for a client analytics pipeline, BigQuery dataset, service account, or connecting data sources like Search Console, GA4, Google Ads, or Meta to BigQuery. Triggers include: mentions of 'new client project', 'GCP setup', 'BigQuery pipeline', 'client intelligence project', 'connect Search Console to BigQuery', 'bulk data export', 'analytics pipeline', or any request to stand up infrastructure for a new Earned Impact client. Also use when troubleshooting GCP permission errors, billing quota issues, or Search Console export failures."
---

# GCP Client Intelligence Project Setup

## Reference Documents

- **Technical Guide:** `/Users/damon/Earned Impact Rebrand/gcp-client-setup-guide.md` — Commands and step-by-step instructions
- **SOP:** `/Users/damon/Earned Impact Rebrand/sop-gcp-client-onboarding.md` — Roles, checklists, security, and handoff process

Read both files first, then walk the user through the process phase by phase. Use the SOP for the operational workflow and the technical guide for specific commands.

## Workflow Summary

1. **Project Creation** — Ask for client slug + display name, then `gcloud projects create`
2. **Billing** — Link billing account, troubleshoot quota if needed
3. **Enable APIs** — BigQuery + data source APIs
4. **BigQuery Dataset** — `bq mk --dataset`, naming convention: `clientname_intel`
5. **Service Account** — Create `intel-pipeline` SA with correct IAM roles, export key
6. **Data Source Connections** — Search Console, GA4, Google Ads, Meta (browser steps)

## Key Reminders

- **Search Console**: Grant IAM bindings to `search-console-data-export@system.gserviceaccount.com` BEFORE configuring the export in the browser
- **Google Ads**: Developer token takes 2-5 business days — start this early
- **Service account keys**: Store securely at `~/CLIENT_SLUG-key.json`, never commit to version control

## Post-Setup: Collect from Client

- Dashboard passwords (client + master)
- Google Ads Customer ID (CID)
- Meta Ad Account ID
