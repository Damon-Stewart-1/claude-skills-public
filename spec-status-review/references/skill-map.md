# Spec & BQ skill family map

Where `spec-status-review` fits in the broader skill set.

```
Spec front matter (interview -> live infra)
  |-- specbuild/                    (interview -> locked markdown spec)
  |-- spec-to-github-vercel/        (markdown -> private repo + Vercel + JSON trace)
  |-- spec-implementation-setup/    (JSON trace -> live infrastructure)
  `-- spec-status-review/           (live infra -> dated status md + EI HTML)

Path 1 - greenfield BQ (no dataset yet)
  `-- bigquery-outbound-setup/      (zero -> full outbound dataset;
                                     sub-skill, called by spec-implementation-setup)

Path 2 - existing BQ (additive extension)
  |-- bq-discover/                  (Phase A: read-only audit
                                     -> 7-section markdown + State Dump)
  `-- bq-propose/                   (Phase B: audit + user answers
                                     -> tiered DDL proposal)
```

`spec-status-review` is read-only and runs after deploy. It reconciles the locked spec against GitHub, Productive, and any live systems the spec names (BigQuery, HubSpot, Vercel). Produces a dated status markdown plus an EI-branded HTML render. Never writes to client systems or edits the spec.
