===FILE: README.md===
# ${CLIENT_SLUG} spec

Private spec render for ${CLIENT_SLUG}. Source markdown lives in `docs/spec.md`. Rendered HTML lives at `pages/index.js` (served as `/` after Vercel auth).

## Live render

The Vercel deploy URL and password are documented separately (passwords app or shared note). The site is password-gated via edge middleware. There is no public anonymous access.

## Updating the spec

1. Edit `docs/spec.md`.
2. Run the renderer to produce the updated HTML: invoke the `/render` skill in Claude Code on the markdown source.
3. Commit both files (markdown and rendered HTML) in the same commit so they do not drift.

The `pre-push` git hook warns at push time if `docs/spec.md` is newer than the rendered HTML. The warning does not block the push.

## Adding a client collaborator

Client invites are NOT automated. Use:

```
gh api -X PUT /repos/Earned-Impact/${REPO_NAME}/collaborators/<github-username> \
  -f permission=read
```

If the invite is pending and the permission level needs to change, delete the invite and re-invite. PUT on a pending invite does not change the permission.

## Repo structure

- `docs/` source markdown for the spec.
- `pages/` Next.js pages (auto-detected by Vercel).
- `middleware.js` edge middleware password gate.
- `pages/api/auth.js` cookie-issuing endpoint.

===FILE: .gitignore===
node_modules/
.next/
.vercel/
.env
.env.local
.env.*.local
.DS_Store
*.log
===FILE: docs/.gitkeep===
===FILE: docs/spec.md===
# ${CLIENT_SLUG} spec

Spec content goes here. Replace this file with the locked spec markdown before deploying.
