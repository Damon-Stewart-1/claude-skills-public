---
name: resend-email
description: Send an email via Resend.com API. Use when the user wants to email someone a summary, report, brief, or any content. Triggers on "send email", "email this to", "resend", or "/resend-email". Does NOT trigger on bare "email" (too broad; collides with /email and morning-briefing).
user_invocable: true
---

# Email via Resend

Send an email using the Resend.com REST API via `~/bin/resend-email.sh`.

## What to do

1. **Parse the request.** Extract:
   - **to**: recipient email address(es)
   - **subject**: email subject line
   - **body**: the content to send (plain text or HTML file path)
   - If any are missing, ask the user.

2. **Invoke the script:**

```bash
~/bin/resend-email.sh <to> <subject> [body-file|-]
# Optional: --from sender@domain (default: damon@earnedimpact.org)
```

The script reads the API key from macOS Keychain (`RESEND_API_KEY`) with env var fallback, wraps the body in the EI HTML template, and POSTs to Resend.

3. **Check the response.** A successful response prints `resend-email: sent, id=<id>`. Errors print to stderr.

## From address

Default sender: `damon@earnedimpact.org`. Override with `--from <address>` if the user specifies a different sender (must be from a verified domain in Resend dashboard).

## Free tier limitations

- Recipients limited to verified domains or the account owner's email on free tier
- Rate limit: 2 emails/second, 100 emails/day on free tier
- If sending to a non-verified domain fails, the user needs to verify the domain in Resend dashboard or upgrade to paid plan

## Arguments (if invoked as /resend-email)

Parse args for:
- `to:<email>` or just the email address
- `subject:<text>` or `-s "<text>"`
- The remaining text is the body

Example: `/resend-email damon@earnedimpact.org subject:Weekly Update Here is the update...`
