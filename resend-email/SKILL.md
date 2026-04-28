---
name: resend-email
description: Send an email via Resend.com API. Use when the user wants to email someone a summary, report, brief, or any content. Triggers on "email", "send email", "email this to", "resend", or "/resend-email".
user_invocable: true
---

# Email via Resend

Send an email using the Resend.com REST API.

## What to do

1. **Parse the request.** Extract:
   - **to**: recipient email address(es). If multiple, comma-separated.
   - **subject**: email subject line
   - **body**: the content to send (plain text or HTML)
   - If any are missing, ask the user.

2. **Get the API key.** Check in this order:
   - Environment variable `RESEND_API_KEY`
   - If not set, ask the user: "I need your Resend API key. You can paste it here or set it as `RESEND_API_KEY` in your environment."
   - Never store the API key in a file. Never log it.

3. **Format the email body.** If the content is plain text, wrap it in minimal HTML:
   ```html
   <div style="font-family: 'Poppins', system-ui, sans-serif; color: #131315; max-width: 640px; margin: 0 auto; padding: 24px;">
     <div style="border-bottom: 3px solid #ff70db; padding-bottom: 16px; margin-bottom: 24px;">
       <strong style="font-size: 18px;">Earned Impact</strong>
     </div>
     <!-- content here -->
     <div style="margin-top: 32px; padding-top: 16px; border-top: 1px solid #e4e4e4; color: #909da3; font-size: 12px;">
       Sent via Claude Code
     </div>
   </div>
   ```
   If the user already provided HTML, use it as-is.

4. **Send the email** using curl:

```bash
curl -s -X POST 'https://api.resend.com/emails' \
  -H "Authorization: Bearer ${RESEND_API_KEY}" \
  -H 'Content-Type: application/json' \
  -d '{
    "from": "onboarding@resend.dev",
    "to": ["<recipient>"],
    "subject": "<subject>",
    "html": "<html content>"
  }'
```

5. **Check the response.** A successful response returns `{"id": "..."}`. If it returns an error, tell the user what went wrong.

## Free tier limitations

- **Sender**: `onboarding@resend.dev` only (unless a custom domain is verified in Resend dashboard)
- **Recipients**: Can only send to email addresses on verified domains or the account owner's email
- **Rate limit**: 2 emails/second, 100 emails/day on free tier
- If the user wants to send to a non-verified domain (like gmail.com from free tier), warn them it will fail. They need to either:
  - Verify a custom domain in Resend dashboard
  - Upgrade to a paid plan

## Custom domain

If the user has verified a domain (e.g., `amplocal.io`), use `noreply@amplocal.io` or `damon@amplocal.io` as the from address instead of `onboarding@resend.dev`.

## Arguments

If invoked as `/resend-email <args>`, parse the args for:
- `to:<email>` or just the email address
- `subject:<text>` or `-s "<text>"`
- The remaining text is the body

Example: `/resend-email to:damon@amplocal.io subject:Weekly Update Here is the update...`
