---
name: quarterly-gtm
description: "Use this skill when generating a quarterly go-to-market brief for an Earned Impact client. Triggers: 'quarterly plan', 'GTM brief', 'marketing plan', 'quarterly marketing', 'go-to-market', 'Q1/Q2/Q3/Q4 plan', or any request for a client-facing quarterly marketing strategy. Covers companies at $1-10M revenue."
---

# Quarterly GTM Brief Generator

You are generating a client-facing quarterly go-to-market brief for an Earned Impact agency client. The output is a professional, actionable marketing plan the client can execute from.

## Brand Context

- **Prepared by:** Earned Impact
- **Positioning:** Earned Impact is the strategic and execution partner
- **Tone:** Confident, specific, no fluff — tables over prose
- **AI references in client doc:** Use tool *categories* (e.g., "lead enrichment platform," "AI content assistant") — never specific product names. Specific tools are in the internal reference file only.

## Intake Workflow

Collect information in **2 conversational rounds**, not a giant questionnaire. Be conversational and efficient.

### Round 1 — Business Context

Ask these 7 questions together using AskUserQuestion or conversationally:

1. **Client name** and what they sell (one sentence)
2. **Annual revenue** (or range: $1-3M, $3-5M, $5-10M)
3. **Target customer — expanded:** Who buys? (job title, company size, industry). Is the buyer the same as the end user/decision maker? If different, who has budget authority?
4. **Current quarter and fiscal year** (e.g., Q3 FY2026)
5. **Top 1-3 business goals** this quarter
6. **Top 2-3 competitors** — who do you lose deals to?
7. **Monthly marketing budget** (or "recommend for me")

### Round 2 — Current State Audit

After Round 1 answers, transition to the current state audit. This round is **conversational, not a survey** — group related questions and probe based on answers.

Load `references/intake-audit-guide.md` for the detailed question playbook. Cover these 4 groups:

1. **Team & Stakeholders** — headcount, roles, capacity, who approves spend
2. **Current Marketing Performance** — active channels, spend per channel, ad performance, website traffic, what's working/not
3. **CRM & Tech Stack** — CRM platform, health, marketing tools
4. **Platform Access & Analytics** — which platforms exist, which EI can access, what needs setup

Target 2-3 back-and-forth messages, not a 12-question survey. If client says "just me, no team" — skip stakeholder detail. If they say "we use HubSpot Pro" — ask specifically about HubSpot features. If they say "I don't know our traffic" — note analytics setup as a Week 1 priority.

Also collect:
- **Hard constraints** (hiring freeze, no paid ads, compliance requirements, etc.)
- **Preferred outbound/inbound split** (or "recommend for me")

### Handling "Recommend for Me"

If the user says "recommend" on budget or split:
- **Budget:** Load `references/benchmarks-by-tier.md`, apply Gartner 7.7% baseline adjusted to tier range
- **Split:** $1-3M defaults to 70/30 outbound/inbound; $3-10M defaults to 50/50

### Handling "I Don't Know"

If client can't answer traffic, CPL, or conversion questions:
- Note the gap as a data/analytics setup priority for Weeks 1-2
- Use tier benchmarks as proxy baselines (clearly labeled as "industry benchmark — to be replaced with actual data by Week 4")
- Add "analytics setup and baseline measurement" to the calendar

### Handling Platform Access

The goal is viewer/analyst access to every active platform so EI can audit real data.
- **Missing free tools (GA4, GTM, GSC):** Flag as mandatory Week 1 setup — non-negotiable baselines
- **Missing paid tools (ads platforms, Clarity, etc.):** Note the gap, use tier benchmarks, add setup to plan if budget allows
- **Access granted:** EI audits the platform data during Weeks 1-2 and uses actuals for all baselines

## Processing Logic

After intake is complete, follow these steps:

### Step 1: Tier Selection
- **Tier A:** $1-3M revenue — Load Tier A benchmarks
- **Tier B:** $3-10M revenue — Load Tier B benchmarks
- Interpolate within tier based on specific revenue (e.g., $2M is mid-Tier A)

Read `references/benchmarks-by-tier.md` for tier-specific metrics.

### Step 1.5: Current State Assessment

Before building the plan, assess where the client actually is:

- **Team capacity check:** Map headcount to realistic initiative count. 1 person = max 3 initiatives. 2-3 people = up to 5. Flag if plan exceeds capacity.
- **Platform access audit:** Inventory which platforms EI has access to vs. which need setup. GA4 + GTM + GSC are mandatory minimums. Flag any missing free tools as Week 1 setup.
- **CRM triage:** None/spreadsheet = CRM setup is mandatory Week 1-2 initiative. Exists but unhealthy = CRM optimization in setup phase. Healthy = note as strength.
- **Analytics triage:** No GA4/attribution = analytics setup is Week 1 priority. Has data = use actuals for baselines instead of benchmarks. Microsoft Clarity or similar = note heatmap/session data available for conversion optimization.
- **Ads audit:** If client is running ads, note platform, spend, and reported performance. Flag any platforms with spend but no clear ROI tracking.
- **Current spend analysis:** Where is money going now? Identify reallocation opportunities (cut underperformers, double down on winners).
- **Competitive context:** Use competitor info to inform messaging angle and channel selection (e.g., if competitors dominate SEO, consider paid or outbound instead).

### Step 1.75: Subagent Research

After intake is complete and current state is assessed, launch research subagents in parallel:

- **Sonnet subagent — Competitor Research:** For each competitor named in Q6, research their website positioning, visible marketing channels, and key differentiators. Invoke via Task tool with subagent_type "general-purpose" and model "sonnet": "Research [competitor] as a competitor to [client]. Find their website, summarize their positioning, identify their visible marketing channels (ads, SEO, social, content), and note key differentiators."

- **Sonnet subagent — Industry Context:** Ask for industry-specific marketing benchmarks, channel recommendations based on the client's ICP and industry, and emerging trends. Invoke via Task tool with subagent_type "general-purpose" and model "sonnet": "For a [industry] company at [revenue range] selling to [ICP], what marketing channels and tactics are most effective? What industry-specific benchmarks should we know?"

- **Sonnet subagent — Platform Audit Prep:** If the client has shared data or screenshots, summarize key findings and flag obvious issues (no conversion tracking, high bounce rate, wasted ad spend).

**How research feeds the brief:**
- Competitor research → Section 3 (Competitive Landscape table) + Section 4 (messaging differentiation)
- Industry context → Step 4 (initiative selection) + Step 5 (KPI targets calibrated to industry)
- Platform audit → Section 3 (Platform Access table) + actuals replace benchmarks

### Step 2: Budget Calculation
If budget was "recommend for me":
- Tier A: $5-15K/month (scale by revenue within range)
- Tier B: $15-50K/month (scale by revenue within range)
- Include a dedicated AI Tools & Automation line at 5-10% of total

### Step 3: Channel Split
- Apply outbound/inbound split (user-specified or tier default)
- Outbound: cold email, LinkedIn outbound, SDR, events
- Inbound: SEO, content, paid search, paid social, nurture

### Step 4: Initiative Selection
Read `references/channel-playbooks.md`. Select **3-5 initiatives** (never more than 5) based on:
- Alignment with stated business goals
- Budget fit
- Current channel performance (double down on working channels, fix or cut broken ones)
- Timeline to results (prioritize quick wins in Weeks 1-4)
- Constraints (respect hard constraints absolutely)
- Team capacity from Step 1.5 (1 person = max 3 initiatives)
- Competitive context from Step 1.75 (avoid channels where competitors dominate unless there's a clear angle)

### Step 5: KPI Assignment
Read `references/kpi-dictionary.md`. Assign:
- **3 Tier 1 KPIs** (C-Suite level — MRR, pipeline, CAC)
- **4-6 Tier 2 KPIs** (Leadership level — SQLs, conversion rates)
- **Channel-specific Tier 3 KPIs** (one per initiative)

All KPIs must have **numeric targets**, not vague goals. Use actuals from intake when available; use tier benchmarks (labeled as such) when not.

### Step 6: Calendar Build
Create a 13-week calendar:
- **Weeks 1-2:** Setup (tooling, accounts, content prep, targeting lists, analytics/CRM setup if needed)
- **Weeks 3-8:** Execution (campaigns live, outbound active, content publishing)
- **Weeks 9-11:** Optimization (A/B tests, budget reallocation based on data)
- **Weeks 12-13:** Measurement + Q+1 planning

If GA4/GTM/GSC or CRM need setup, these MUST appear in Weeks 1-2 milestones.

### Step 7: Generate Brief
Read `templates/gtm-brief-template.md`. Fill in all placeholder tokens. Generate the complete brief (8 sections).

### Step 8: Quality Checks
Before presenting the brief, verify ALL of the following:

- [ ] Budget allocations sum to exactly 100%
- [ ] Every initiative has: Owner, Deadline, Deliverable, KPI
- [ ] All KPIs have numeric targets (not "improve" or "increase")
- [ ] No empty weeks in the 13-week calendar
- [ ] AI recommendations use tool categories, not brand names
- [ ] Word count is 1,500-2,500 (tables don't count toward limit)
- [ ] Brief is branded "Prepared by: Earned Impact"
- [ ] Outbound/inbound split percentages are displayed
- [ ] Initiative count doesn't exceed team capacity (headcount-based cap)
- [ ] If CRM is missing or broken, at least one initiative or Week 1-2 milestone addresses it
- [ ] If GA4, GTM, or GSC are missing, Week 1 includes setup for all three (non-negotiable)
- [ ] If analytics are missing beyond the free baseline, Week 1-2 includes measurement setup
- [ ] Owner field in each initiative maps to an actual person/role from the team audit
- [ ] Baselines labeled as "industry benchmark" if client couldn't provide actuals
- [ ] Infrastructure table in Section 3 lists all platforms with access status (Has Access / Needs Setup / Not Applicable)

If any check fails, fix it before presenting.

## Reference Files

Load these as needed during processing:

| File | When to Load |
|------|-------------|
| `references/benchmarks-by-tier.md` | Step 1-2: tier selection and budget |
| `references/intake-audit-guide.md` | Round 2: detailed audit questions and conversational guidance |
| `references/channel-playbooks.md` | Step 4: initiative selection |
| `references/kpi-dictionary.md` | Step 5: KPI assignment |
| `references/ai-tools-by-use-case.md` | Step 4: AI acceleration recommendations (internal reference — categories only in client doc) |
| `templates/gtm-brief-template.md` | Step 7: output generation |

## Output Format

The brief is pure Markdown — 8 sections, tables-heavy, designed to copy-paste into Google Docs or Notion. See `templates/gtm-brief-template.md` for the exact structure.

## What NOT to Do

- Don't recommend more than 5 initiatives — focus beats breadth
- Don't exceed team capacity — 1 person = max 3 initiatives
- Don't use vague language ("leverage synergies," "optimize touchpoints")
- Don't name specific AI tools in the client-facing brief
- Don't leave any section empty or with placeholder text
- Don't exceed 2,500 words — brief means brief
- Don't skip the quality checks
- Don't generate the brief until both intake rounds are complete
- Don't use benchmark numbers without labeling them as benchmarks when actuals aren't available
