---
name: ms-email-domain-setup
description: Set up a new custom domain for MS365 email with full DNS automation via Porkbun API. Handles verification TXT, MX, SPF, autodiscover, DKIM selector1/2, and DMARC. Triggers on: "ms domain setup", "add email domain", "ms365 domain", "new cold email domain", "/ms-email-domain-setup".
user_invocable: true
---

# MS365 Email Domain Setup

Set up a new custom domain for MS365 email with full DNS automation via Porkbun API.

## Inputs (collect from user before running)

1. **Domain name** (e.g., earnedimpactgrowth.com)
2. **MS365 verification code** (e.g., MS=ms55934851) - user gets from admin.microsoft.com > Settings > Domains > + Add domain
3. **DKIM selector1 value** - user expands "Advanced options > DKIM" in the MS365 DNS records screen
4. **DKIM selector2 value** - same screen as above

## Invocation

```bash
~/bin/ms-domain-setup.sh <domain> <ms-verification-code> <dkim1-value> <dkim2-value>
```

For a dry-run (prints all planned records, makes no network calls):

```bash
~/bin/ms-domain-setup.sh <domain> <ms-verification-code> <dkim1-value> <dkim2-value> --dry-run
```

Step-by-step mode (if user wants to verify in between steps):

```bash
~/bin/ms-domain-setup.sh <domain> <ms-code> <dkim1> <dkim2> --step verify-txt
# user verifies in MS365 admin center
~/bin/ms-domain-setup.sh <domain> <ms-code> <dkim1> <dkim2> --step full-records
```

## Credentials

Read from macOS Keychain:
- `porkbun_api_key` - API key
- `porkbun_secret_key` - Secret key

STOP-AND-ASK before running without --dry-run (this makes live DNS changes).

## What the script does (3 steps)

1. **verify-txt**: Push the MS365 verification TXT record. Tell user to click Verify in MS365 admin center.
2. **clean-defaults**: Retrieve all records, delete Porkbun default MX and SPF records that conflict.
3. **full-records** (default, includes all): Add 6 MS365 DNS records:
   - MX: {domain-dashes}.mail.protection.outlook.com (prio 0)
   - CNAME: autodiscover -> autodiscover.outlook.com
   - TXT: v=spf1 include:spf.protection.outlook.com -all
   - CNAME: selector1._domainkey -> user-provided value
   - CNAME: selector2._domainkey -> user-provided value
   - TXT _dmarc: v=DMARC1; p=none; rua=mailto:damon@earnedimpact.org

## Post-setup reminders

- Create mailboxes BEFORE sending any email (Users > Active users > + Add a user)
- Enable IMAP + Authenticated SMTP per mailbox (Users > click user > Mail > Manage email apps)
- Use real human names, not role accounts (sales@, info@)
- Connect to Instantly via OAuth, not manual SMTP
- Warmup 14+ days before any cold sends
