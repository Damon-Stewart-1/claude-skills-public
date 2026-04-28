# Quarterly GTM Skill — How-To Guide for EI Team

## What This Skill Does

This skill generates a quarterly go-to-market brief for any Earned Impact client at $1-10M revenue. It handles all the analysis, benchmarking, and formatting — your job is to run the intake conversation with the client (or fill in answers yourself if you already know them).

The output is an 8-section brief with tables, timelines, and numeric targets — ready to share with the client as their quarterly marketing plan.

## How to Use It

### Step-by-Step

1. **Start a Claude Code session**
2. **Type `/quarterly-gtm`** or just say "create a quarterly plan for [client name]"
3. **Answer Round 1 questions** — business context (~2 minutes)
   - Client name, revenue, who they sell to, goals, competitors, budget
4. **Answer Round 2 questions** — current state audit (~5-10 minutes, conversational)
   - Team size, current marketing channels, CRM, analytics, platform access
5. **Claude runs competitor research and generates the brief** (~2-3 minutes)
6. **Review the output** — request revisions if anything needs adjusting

### Total time: 10-15 minutes

## Preparing for a Client Intake Call

Before the call, have these ready:

- **Revenue range** — even approximate ($1-3M, $3-5M, $5-10M)
- **Their top 1-3 goals** this quarter
- **Who's on their marketing team** — headcount and roles
- **Their top 2-3 competitors** — who do they lose deals to?
- **Platform access** — ask the client BEFORE the call to grant EI viewer access to:
  - Google Analytics (GA4)
  - Google Ads (if running)
  - Their CRM (HubSpot, Salesforce, etc.)
  - Any other ad platforms (Meta, LinkedIn)

Getting platform access beforehand means the brief can use real data instead of industry benchmarks.

## What to Expect in the Output

The brief has **8 sections**:

1. **60-Second Briefing** — one paragraph + 3 headline KPIs
2. **Quarterly OKRs** — objective + 3 key results with numeric targets
3. **Current State Summary** — where the client is RIGHT NOW
   - Active channels and what's working/not
   - Platform access inventory (what EI can audit)
   - Infrastructure (CRM, team, key gaps)
   - Competitive landscape
4. **Target Audience & Messaging** — buyer, decision maker, messaging by segment
5. **Action Plan** — 3-5 specific initiatives with owner, budget, KPI, deadline
6. **13-Week Calendar** — weekly milestones for the full quarter
7. **Budget Allocation** — table that sums to 100%
8. **KPIs & Reporting** — 3-tier KPI framework with reporting cadence

## Tips & Shortcuts

### "Recommend for me"
If the client doesn't know their budget or preferred outbound/inbound split, just say "recommend for me" — Claude will use industry benchmarks for their revenue tier.

### "I don't know"
Say this for any metric the client can't answer (traffic, CPL, conversion rate). Claude will:
- Use an industry benchmark (clearly labeled)
- Add analytics setup to the Week 1-2 calendar so you get real numbers fast

### Initiative caps
- **1-person team** — max 3 initiatives (focus beats breadth)
- **2-3 person team** — up to 5 initiatives
- Never more than 5 regardless of team size

### Must-haves
If the client is missing GA4, Google Tag Manager, or Google Search Console, the brief will automatically include setting these up in Week 1. These are free and non-negotiable — every client should have them.

Same for CRM — if they're using a spreadsheet or nothing, CRM setup goes into the plan.

### Competitor research
Claude will automatically research the 2-3 competitors named during intake. This fills in the Competitive Landscape table with real positioning data, not guesses.

## After the Brief is Generated

- **Review it** — make sure the initiatives match what the client actually needs
- **Request revisions** — say "change initiative 2 to focus on LinkedIn instead of SEO" or "lower the budget for paid ads"
- **Share with the client** — copy-paste into Google Docs or Notion
- **Use it as the execution roadmap** — the 13-week calendar tells you exactly what to do each week

## Common Questions

**Q: Can I run this without a client call?**
Yes — if you already know the answers, just type them in. You don't need the client on the line.

**Q: What if the client changes their mind mid-quarter?**
Re-run the skill with updated inputs. It takes 10-15 minutes to generate a fresh brief.

**Q: Does this replace the strategy conversation?**
No — this is the output OF the strategy conversation. Use it to structure the discussion, then generate the brief with what you agreed on.

**Q: What revenue range does this cover?**
$1M to $10M annual revenue. Below $1M or above $10M would need different assumptions.

**Q: Where do the benchmark numbers come from?**
Industry benchmarks from Gartner, HubSpot, and channel-specific sources. They're stored in the reference files and updated periodically. When the brief uses a benchmark instead of actual client data, it's clearly labeled.
