# AI Tools by Use Case — Internal Reference

> **INTERNAL USE ONLY — Earned Impact team reference.**
> The client-facing brief uses tool *categories* (e.g., "lead enrichment platform"), never specific product names. This file maps categories to specific tools for EI team execution.

---

## 1. Email Personalization & Outbound

**Client-facing category:** "AI-powered email personalization platform"

| Tool | What It Does | Expected Impact | Approx. Cost |
|------|-------------|----------------|--------------|
| Clay | Enrichment + personalized email variables at scale | 2-3x reply rate vs. generic templates | $149-$349/mo |
| Claude | Write personalized first lines, value props per persona | 2-3x reply rate when combined with enrichment | API usage (~$50-200/mo) |
| Smartlead / Instantly | Sending infrastructure, warmup, rotation | Deliverability + scale | $39-$97/mo |

**Workflow:** Clay enriches contacts → Claude writes personalized sequences → Smartlead/Instantly sends with rotation and warmup.

---

## 2. SEO Content Production

**Client-facing category:** "AI content assistant + SEO optimization tool"

| Tool | What It Does | Expected Impact | Approx. Cost |
|------|-------------|----------------|--------------|
| Claude | Draft long-form content, outlines, briefs | 4x content velocity | API usage (~$50-200/mo) |
| Surfer SEO | On-page optimization, keyword clustering, SERP analysis | +30-50% organic traffic in 6 months | $89-$219/mo |
| Clearscope | Content optimization scoring | Alternative to Surfer | $170+/mo |

**Workflow:** Surfer identifies keyword clusters → Claude drafts content from briefs → Surfer scores and optimizes → Human editor reviews and publishes.

---

## 3. Lead Enrichment & Scoring

**Client-facing category:** "AI lead enrichment and scoring platform"

| Tool | What It Does | Expected Impact | Approx. Cost |
|------|-------------|----------------|--------------|
| Clay | Multi-source enrichment, waterfall data | MQL-to-SQL from 13% toward 30% | $149-$349/mo |
| Apollo.io | Contact database + enrichment + sequences | 50M+ contacts, intent signals | $49-$119/mo |
| 6sense | Intent data, account identification | Prioritize in-market accounts | Enterprise pricing |
| ZoomInfo | Enterprise contact + company data | Most comprehensive B2B database | $15K+/year |

**Workflow:** Apollo/ZoomInfo for base data → Clay for waterfall enrichment → 6sense for intent signals → Score and route to sales.

**Note:** 6sense and ZoomInfo are Tier B only (cost prohibitive for Tier A). Tier A should use Clay + Apollo.

---

## 4. Creative & Design

**Client-facing category:** "AI creative suite"

| Tool | What It Does | Expected Impact | Approx. Cost |
|------|-------------|----------------|--------------|
| Midjourney | Image generation for ads, social, blog headers | 10x creative variants for testing | $10-$60/mo |
| Canva AI (Magic Studio) | Design templates + AI generation + brand kit | Faster production, brand consistency | $13-$30/mo/user |
| Adobe Firefly | Enterprise-grade image generation | Commercial-safe imagery | Included in CC |
| Figma AI | UI/layout generation | Faster landing page mockups | Included in Figma |

**Workflow:** Midjourney generates concepts → Canva applies brand templates → Export for campaigns. Use Adobe Firefly when commercial licensing is critical.

---

## 5. Analytics & Reporting

**Client-facing category:** "AI-powered marketing analytics platform"

| Tool | What It Does | Expected Impact | Approx. Cost |
|------|-------------|----------------|--------------|
| HockeyStack | Multi-touch attribution, pipeline analytics | 80% reduction in reporting time | $500+/mo |
| Dreamdata | B2B revenue attribution | Full funnel visibility | $999+/mo |
| Google Analytics 4 | Web analytics, conversion tracking | Free baseline analytics | Free |
| Looker Studio | Dashboard building, data visualization | Custom reporting | Free |

**Workflow:** GA4 for web data → HockeyStack/Dreamdata for attribution → Looker Studio for exec dashboards.

**Note:** HockeyStack/Dreamdata are Tier B. Tier A should use GA4 + Looker Studio + manual tracking.

---

## 6. Social Content Repurposing

**Client-facing category:** "AI content repurposing tool"

| Tool | What It Does | Expected Impact | Approx. Cost |
|------|-------------|----------------|--------------|
| Opus Clip | Auto-clips from long video → short-form | 1 piece → 8-12 social assets | $19-$49/mo |
| Repurpose.io | Cross-platform content distribution | Automated multi-channel posting | $25-$49/mo |
| Descript | Video/podcast editing with AI | Transcription + clip creation | $24-$33/mo |
| Claude | Rewrite content for different formats/platforms | Blog → LinkedIn → email → social | API usage |

**Workflow:** Record long-form (webinar/podcast) → Opus Clip creates shorts → Claude rewrites for each platform → Repurpose.io distributes.

---

## 7. SDR Automation & AI Calling

**Client-facing category:** "AI sales development platform"

| Tool | What It Does | Expected Impact | Approx. Cost |
|------|-------------|----------------|--------------|
| 11x (Alice) | AI SDR — automated prospecting + outreach | 2-3x meeting booking rate | $5K+/mo |
| Artisan (Ava) | AI BDR — end-to-end outbound automation | 2-3x booking rate | Custom pricing |
| Regie.ai | AI-assisted sequence writing + personalization | 40% faster sequence creation | $50+/mo |

**Workflow:** AI SDR handles initial outreach → Qualified responses routed to human sales → Human handles discovery + close.

**Note:** Full AI SDR tools (11x, Artisan) are Tier B only. Tier A should use Clay + Claude for semi-automated outbound.

---

## 8. Ad Copy & Creative Testing

**Client-facing category:** "AI ad copy generator"

| Tool | What It Does | Expected Impact | Approx. Cost |
|------|-------------|----------------|--------------|
| Claude | Ad copy variants, landing page copy, headlines | 3-5x draft speed | API usage |
| Copy.ai | Marketing-specific copy generation | Template-based, fast iteration | $49-$249/mo |
| AdCreative.ai | AI-generated ad creatives + copy | 14x improvement in CTR (claimed) | $29-$149/mo |

**Workflow:** Claude generates copy variants → AdCreative.ai generates visual creatives → A/B test in ad platform → Scale winners.

---

## AI Budget Recommendation

| Revenue Tier | AI Budget (% of Marketing) | Monthly Range |
|-------------|---------------------------|---------------|
| Tier A ($1-3M) | 5-8% | $250-$1,200 |
| Tier B ($3-10M) | 8-10% | $1,200-$5,000 |

### Priority Stack (What to Buy First)
1. **Clay** — enrichment is the foundation (both tiers)
2. **Claude API** — content + personalization (both tiers)
3. **Surfer SEO** — if SEO is an active channel (both tiers)
4. **Analytics upgrade** — HockeyStack/Dreamdata (Tier B only)
5. **AI SDR** — 11x/Artisan (Tier B only, $5M+ revenue)
