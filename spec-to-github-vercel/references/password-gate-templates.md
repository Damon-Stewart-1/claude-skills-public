# Password Gate Templates

How the four Next.js templates fit together to produce the password-gated render. The flow has three pieces: middleware, login form, cookie-issuing API endpoint.

## Request flow

1. A browser hits `https://<deploy>.vercel.app/`. Vercel routes the request through `middleware.js` (edge runtime).
2. The middleware looks for an `auth` cookie. If the cookie value equals `process.env.SITE_PASSWORD`, the request passes through to the page (`pages/index.js` reads `docs/spec.md` and renders it).
3. If the cookie is missing or wrong, the middleware checks the `Accept` header. For HTML requests, it 302-redirects to `/login`. For everything else (API calls, asset requests not already excluded, machine traffic), it returns 401.
4. The login page (`pages/login.js`) renders a single password input with a Power Pink (`#ff70db`) submit button per Earned Impact brand spec.
5. The form POSTs to `/api/auth` with `{ password: "..." }`. The API endpoint (`pages/api/auth.js`) compares the value against `process.env.SITE_PASSWORD`. On match, it issues a 30-day cookie (`HttpOnly`, `Secure`, `SameSite=Lax`) and returns 200. The form sets `window.location.href = '/'` and the next request passes the middleware check.

The cookie value in v1 is the password itself. This is fine for an internal-only spec render with a strong password (8+ chars), HTTPS-only delivery, and HttpOnly + Secure flags. v2 should HMAC-sign the cookie value with a `SESSION_SECRET` env var so a stolen cookie does not equal a stolen password. v1 keeps it simple.

## Templates

### middleware.js.tpl

Single file, no placeholders. The matcher pattern excludes `_next/static`, `_next/image`, and `favicon.ico` so static assets do not get gated (otherwise the login page itself fails to load its CSS and fonts). The middleware body explicitly passes through `/login`, `/_next`, `/favicon`, and `/api/auth` (the auth endpoint must be reachable without a cookie or you can never log in).

The HTML-vs-other branch matters because some browsers prefetch with `Accept: */*` and you want those to get 401, not a redirect that pollutes their history.

### pages-bundle.tpl

Three files in one bundle, separated by `===FILE: path===` markers:

- `pages/index.js` reads `docs/spec.md` at build time via `getStaticProps`, then renders the raw text inside a `<pre>` block with system fonts and a max-width container. This is the simplest possible render; if the user passed a pre-rendered HTML file via `/render`, the build can be modified to serve that instead.
- `pages/login.js` the login form. Single password input, single button. Power Pink button per brand spec. Error message in Ember Orange (`#F35F36`) if the password is wrong.
- `pages/api/auth.js` the cookie issuer. POST only (405 on other methods). Compares the body's password against the env var. On match, sets the cookie with a 30-day Max-Age. The cookie name is `auth`; the middleware reads it under the same name.

### package.json.tpl

Next.js 14.2.5, React 18.3.1, React-DOM 18.3.1. No dev dependencies (Vercel installs the build deps server-side). Scripts: `dev`, `build`, `start`.

The `${CLIENT_SLUG}` placeholder fills the `name` field. This is purely cosmetic; Vercel uses the repo name, not the package name, for the project.

### repo-root-files.tpl

README, gitignore, and the docs/ placeholders. Not a Next.js file, but bundled with the others for one-shot scaffolding. The README documents the manual `/render` regen command and the client-invite gh api one-liner. See `github-setup-and-gotchas.md` for the invite gotcha.

## Substitution mechanism

`stage-vercel-files.sh` expands each template via bash heredoc with `${VAR}` substitution. The variables passed in are `CLIENT_SLUG`, `PASSWORD`, and `PASSWORD_JSON` (the password pre-escaped via `jq -Rs .` for safe interpolation into a JSON literal if any template needs it).

The `pages-bundle.tpl` expansion is followed by an awk pass that splits on `===FILE:` markers and writes each section to its destination path inside the staging dir. Empty parent directories are created on the fly.

## Brand notes

- Primary CTA color: Power Pink `#ff70db`. Used on the login submit button.
- Body text: Obsidian Black `#131315`.
- Error text: Ember Orange `#F35F36` (used for nonprofit contexts elsewhere; here it doubles as the error accent).
- Fonts: system stack (`system-ui, -apple-system, sans-serif`). No font CDN; keeps the page weightless.

If a future client repo needs a fuller brand treatment (logo lockup, custom font, header band), extend the `pages/login.js` template. The login page is the only client-visible surface other than the rendered spec itself.
