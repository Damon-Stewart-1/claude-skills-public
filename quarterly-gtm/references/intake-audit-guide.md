# Round 2: Current State Audit — Detailed Question Guide

This is the conversational playbook for Round 2 of the quarterly GTM intake. Load this after Round 1 is complete. The goal is 2-3 back-and-forth messages covering 4 topic groups — not a 12-question survey.

## Conversational Approach

- Group related questions together naturally
- Adapt based on answers — skip irrelevant questions, dig deeper on important ones
- Use the client's language back to them
- "I don't know" is a valid answer — note it and move on
- Target 2-3 exchanges to cover everything

## Group 1: Team & Stakeholders

**Q8. Who's on the marketing team?**
- Headcount and roles (e.g., "1 marketing manager + 1 contractor for content")
- Capacity — full-time on marketing or split with other responsibilities?
- If "just me" — acknowledge this shapes the plan (max 3 initiatives, heavier reliance on AI tooling and EI execution)

**Q9. Who are the stakeholders for this plan?**
- Who approves marketing spend?
- Who reviews results / gets reports?
- Who has veto power on strategy decisions?
- If it's a one-person shop, this may be "just me" — that's fine, note it and move on

**Adaptive behavior:**
- If client says "just me, I do everything" — combine Q8+Q9 into one acknowledgment, skip stakeholder detail
- If client has a team of 3+ — ask about division of responsibilities and who owns which channels

## Group 2: Current Marketing Performance

**Q10. Which channels are currently active + approximate monthly spend per channel?**
- List all active channels: SEO, content, email, paid search, paid social, LinkedIn organic, events, partnerships, outbound/cold email, etc.
- Get approximate monthly spend for each (even rough numbers help)
- If they don't track spend by channel, note total spend and which channels exist

**Q11. Running ads? What platforms, monthly ad spend, and results?**
- Platforms: Google Ads, Meta Ads, LinkedIn Ads, Microsoft/Bing Ads, other
- Monthly ad spend (total or per platform)
- Results they're seeing: CPL (cost per lead), ROAS (return on ad spend), conversion rate
- "Not sure about results" is common — note it as an audit priority

**Q12. Website traffic baseline**
- Approximate monthly sessions (even a rough range: "a few hundred" vs. "thousands")
- Top traffic sources (organic search, direct, social, paid, referral)
- Current conversion rate (form fills, demo requests, purchases — whatever matters)
- "Don't know" = analytics setup is Week 1 priority

**Q13. What's working well? What's been tried and abandoned or underperforming?**
- Working channels — these are candidates for doubling down
- Abandoned experiments — why did they stop? (budget, time, results, didn't know how)
- Underperformers — could be fixable or should be cut

**Adaptive behavior:**
- If client is pre-revenue or just starting marketing — skip Q10-Q12, ask "have you done any marketing yet?" and go from there
- If client has detailed data ready — great, capture specifics (exact CPL, exact sessions, etc.)
- If client runs ads but doesn't know CPL — note this as a tracking/attribution gap to fix

## Group 3: CRM & Tech Stack

**Q14. What CRM are you using?**
- Options: HubSpot (Free/Starter/Pro/Enterprise), Salesforce, Pipedrive, Zoho, spreadsheet/Airtable, none
- If spreadsheet or none — CRM setup becomes a mandatory early initiative

**Q15. CRM health check**
Only ask these if they have a CRM (not spreadsheet/none):
- Are pipeline stages defined and being used?
- Is lead scoring active?
- Is the data clean? (duplicates, outdated contacts, missing fields)
- Are any automations running? (lead assignment, follow-up sequences, deal stage triggers)

**Q18. Other marketing tools in the stack?**
- SEO tools: Ahrefs, SEMrush, Moz, none
- Design tools: Canva, Figma, Adobe, none
- Project management: Asana, Monday, Notion, ClickUp, none
- Email marketing: separate from CRM? (Mailchimp, ActiveCampaign, Klaviyo)
- Any AI tools already in use?

**Adaptive behavior:**
- If client says "HubSpot Pro" — ask specifically: "Are you using workflows? Lead scoring? Attribution reporting?"
- If client says "spreadsheet" — don't grill them on CRM health, just note it as a gap
- If client says "none" — don't ask about tools, just note the gap

## Group 4: Platform Access & Analytics

**Q16. Which platforms do you have, and can we get viewer/analyst access?**

Run through this checklist conversationally (not as a wall of text — group by what's relevant based on earlier answers):

**Ads platforms:**
- Google Ads
- Meta Ads (Facebook/Instagram)
- LinkedIn Ads
- Microsoft/Bing Ads
- Other (TikTok, programmatic, etc.)

**Analytics:**
- Google Analytics 4 (GA4)
- Google Search Console (GSC)
- Google Tag Manager (GTM)
- Bing Webmaster Tools
- Microsoft Clarity (or other heatmap/session recording tool)

**Social analytics:**
- LinkedIn Page Analytics
- Meta Business Suite
- X/Twitter Analytics
- Other

**CRM & Email:**
- HubSpot reports/dashboards
- Salesforce reports/dashboards
- Email platform analytics (Mailchimp, ActiveCampaign, etc.)

**Other:**
- Attribution tool (e.g., Triple Whale, Northbeam, HubSpot attribution)
- Call tracking (CallRail, etc.)
- Review platforms (G2, Capterra, Google Business Profile)

For each: Does it exist? Can EI get viewer access?

**Q17. For anything you don't have — are you open to us setting it up in Weeks 1-2?**
- GA4, GTM, and Search Console are free and should be non-negotiable baselines
- Microsoft Clarity is free — strong recommendation for any site doing conversion optimization
- Other tools depend on budget and priorities

**Adaptive behavior:**
- Only ask about platforms relevant to their channels (don't ask about LinkedIn Ads analytics if they're not on LinkedIn)
- If they say "I think we have GA4 but I'm not sure" — note it as "needs verification, check in Week 1"
- If they have nothing set up — don't overwhelm, just say "We'll handle analytics setup in Weeks 1-2, including GA4, GTM, and Search Console at minimum"

## Constraints & Preferences (Quick Close)

**Q19. Hard constraints?**
- Hiring freeze
- No paid ads (budget or philosophical)
- Compliance/regulatory requirements (HIPAA, financial services, etc.)
- Platform restrictions ("we can't be on TikTok")
- Timing constraints ("nothing launches before April")

**Q20. Preferred outbound/inbound split?**
- Or "recommend for me" — defaults: $1-3M = 70/30 outbound/inbound; $3-10M = 50/50

## Handling "I Don't Know" — Summary Rules

| What They Don't Know | What Claude Does |
|---------------------|-----------------|
| Website traffic | Note as Week 1 analytics setup priority. Use tier benchmark labeled "industry benchmark — to be replaced with actual data by Week 4" |
| CPL or ROAS | Note as tracking gap. Flag platform for audit if ads are running |
| Conversion rate | Use tier benchmark. Add conversion tracking to Week 1-2 setup |
| CRM health details | Note "needs audit" — EI evaluates during Week 1 |
| Which platforms they have | Note "needs verification" — EI checks during onboarding |
| Budget by channel | Use total budget for allocation. Note channel-level tracking as a goal |

## Handling Platform Access — Summary Rules

| Situation | Action |
|-----------|--------|
| **Free tool missing (GA4, GTM, GSC)** | Mandatory Week 1 setup. Non-negotiable baseline. |
| **Free tool exists, no EI access** | Request viewer access. Add to onboarding checklist. |
| **Paid tool missing, would help** | Note as recommendation. Add to plan if budget allows. |
| **Paid tool exists, no EI access** | Request analyst/viewer access. Add to onboarding checklist. |
| **Tool exists, access granted** | EI audits during Weeks 1-2. Use actuals for baselines. |
| **Tool not relevant** | Mark N/A. Don't clutter the plan. |

## Transition to Processing

Once Round 2 is complete, you have everything needed to run the processing steps. Summarize what you heard back to the client in 3-4 sentences before generating the brief:

> "Got it. Here's what I'm working with: [team size], [revenue tier], [key channels], [main gaps]. I'll now generate your quarterly brief with specific initiatives, timelines, and targets. Give me a moment."

Then proceed to Step 1 (Tier Selection) in SKILL.md.
