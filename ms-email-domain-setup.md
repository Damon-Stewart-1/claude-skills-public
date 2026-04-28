---
name: MS-Email-Domain-Setup
description: Add a custom domain to MS365 Business Basic and push all DNS records via Porkbun API. Handles verification TXT, MX, SPF, autodiscover, DKIM, and DMARC.
user_invocable: true
trigger: "ms domain setup, add email domain, ms365 domain, new cold email domain"
---

# MS365 Email Domain Setup via Porkbun API

Set up a new custom domain for MS365 email with full DNS automation via Porkbun API.

## Required inputs (ask user for these)

1. **Domain name** (e.g., earnedimpactgrowth.com)
2. **MS365 verification code** (e.g., MS=ms55934851) - user gets this from admin.microsoft.com > Settings > Domains > + Add domain
3. **DKIM selector1 value** - user expands "Advanced options > DKIM" in the MS365 DNS records screen
4. **DKIM selector2 value** - same screen as above

## Credentials

Read from `~/.instantly.env`:
- `PORKBUN_API_KEY`
- `PORKBUN_SECRET_KEY`

## Steps

### 1. Push verification TXT record
```
POST https://api.porkbun.com/api/json/v3/dns/create/{domain}
type: TXT, name: "", content: "{MS verification code}", ttl: 600
```
Tell user to click Verify in MS365, then select "Add your own DNS records" > Continue, expand DKIM, and share all values.

### 2. Find and delete conflicting Porkbun default records
Retrieve all records for the domain:
```
POST https://api.porkbun.com/api/json/v3/dns/retrieve/{domain}
```
Delete any existing:
- MX records pointing to `fwd1.porkbun.com` / `fwd2.porkbun.com`
- TXT record with `v=spf1 include:_spf.porkbun.com`

```
POST https://api.porkbun.com/api/json/v3/dns/delete/{domain}/{record_id}
```

### 3. Add all MS365 DNS records (6 records)

**MX record:**
- type: MX, name: "", content: "{domain-with-dashes}.mail.protection.outlook.com", ttl: 3600, prio: 0
- Pattern: dots in domain become dashes (e.g., earnedimpactgrowth-com)

**Autodiscover CNAME:**
- type: CNAME, name: "autodiscover", content: "autodiscover.outlook.com", ttl: 3600

**SPF TXT:**
- type: TXT, name: "", content: "v=spf1 include:spf.protection.outlook.com -all", ttl: 3600

**DKIM selector1 CNAME:**
- type: CNAME, name: "selector1._domainkey", content: "{value from user}", ttl: 3600

**DKIM selector2 CNAME:**
- type: CNAME, name: "selector2._domainkey", content: "{value from user}", ttl: 3600

**DMARC TXT:**
- type: TXT, name: "_dmarc", content: "v=DMARC1; p=none; rua=mailto:damon@earnedimpact.org", ttl: 3600

### 4. Confirm
Tell user to click Continue in MS365 admin center to verify all records. Remind them that DKIM can take up to 48 hours to show as verified.

## Post-setup reminders
- Create mailboxes BEFORE sending any email (Users > Active users > + Add a user)
- Enable IMAP + Authenticated SMTP per mailbox (Users > click user > Mail > Manage email apps)
- Use real human names, not role accounts (sales@, info@)
- Connect to Instantly via OAuth, not manual SMTP
- Warmup 14+ days before any cold sends
