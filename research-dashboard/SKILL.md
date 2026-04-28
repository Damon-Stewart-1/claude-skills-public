---
name: research-dashboard
description: Build an interactive EI-branded HTML research dashboard from agent team findings, dispatch results, or manual research input. Use this skill whenever Damon wants to visualize research results, present findings from a multi-agent review, create an interactive report from analysis output, or says "build me a dashboard" after receiving research data. Also trigger when Damon references reviewing, presenting, or sharing research findings as an HTML artifact.
user_invocable: true
---

# research-dashboard

Build a self-contained, interactive HTML research dashboard styled with Earned Impact brand tokens. Takes structured or unstructured research input and produces a polished, tabbed dashboard with visualizations, tier-ranked findings, and executive summary.

## When to use

- After a multi-agent review returns findings (like the /clear-prep 5-agent review)
- After /dispatch jobs complete with research output
- When Damon has raw analysis and wants it presented visually
- When research needs to be shared or archived as an artifact

## Reference

The quality bar is `~/Claude-Stuff/claude-architecture-research-dashboard.html`. Study it before generating output. It demonstrates the expected component vocabulary: stat cards, tree views, collapsible sections, kanban boards, waterfall charts, comparison grids, finding cards, callout boxes, tab navigation, and responsive + print layouts.

---

## Execution Order

### Step 1: Load brand tokens

Run `/earned-impact-design` to load the EI design system. Extract these CSS custom properties for the dashboard:

```css
:root {
  --power-pink: #ff70db;
  --ivory-white: #f0f0f0;
  --obsidian-black: #131315;
  --storm-blue: #3f5863;
  --fog-grey: #909da3;
  --ember-orange: #f35f36;
  --green: #4caf50;
  --yellow: #ffc107;
  --red: #f35f36;
  --radius-s: 8px;
  --radius-m: 12px;
  --radius-l: 16px;
  --space-1: 8px;
  --space-2: 16px;
  --space-3: 24px;
  --space-4: 32px;
  --space-5: 40px;
  --space-6: 48px;
  --card-bg: #1a2a30;
  --card-border: #2a3f48;
  --hover-lift: translateY(-2px);
}
```

Typography (mandatory, import via Google Fonts):
- **Headings/titles:** DM Serif Display (400 weight). Apply to h1, section-title, finding-headline.
- **Body/labels:** Poppins (300-700). Base font on body at 12px.
- **Metadata/eyebrows:** Roboto Mono (300, 400, 700). Apply to stat-label, callout-label, wf-section-label, section-subtitle, header-meta, footer, agent card headers.

```css
@import url('https://fonts.googleapis.com/css2?family=DM+Serif+Display&family=Poppins:wght@300;400;500;600;700&family=Roboto+Mono:wght@300;400;700&display=swap');
```

### Step 2: Structure the research data

Use the `/data:analyze` pattern to transform raw input into structured data:

1. **Identify the research topic and scope** from the input
2. **Extract discrete findings** and classify each by:
   - Severity/priority tier (Tier 1: critical, Tier 2: important, Tier 3: nice-to-have)
   - Category/theme (group related findings)
   - Source (which agent, dispatch, or analysis produced it)
   - Actionability (fix now, plan for later, informational)
3. **Compute summary statistics** relevant to the research:
   - Total findings by tier
   - Coverage by category
   - Consensus items (flagged by multiple sources)
   - Any quantitative metrics from the raw data
4. **Identify the narrative arc**: What's the executive summary? What's the single most important takeaway?

If the input is already structured (e.g., a consolidated report with tiers), preserve that structure. Don't re-analyze what's already been synthesized.

### Step 3: Design the dashboard layout

Choose components from this vocabulary based on the data shape. Not every dashboard needs every component. Pick what serves the content.

**Always include:**
- Header with title, date, and pink accent on key word
- Tab navigation (minimum 2 tabs, maximum 6)
- Executive Summary tab with stat cards for key metrics
- Findings tab with tier-ranked finding cards
- Print styles (mandatory, see Step 5)

**Use when the data calls for it:**
- **Stat cards** (`.stat-grid`): 3-6 key metrics with color-coded severity indicators (green/yellow/red right-edge bars)
- **Finding cards** (`.finding-grid`): headline + description, pink headline color, hover lift
- **Tree view** (`.tree`): hierarchical data with collapsible details, click to expand
- **Comparison grid** (`.comparison`): before/after or side-by-side analysis
- **Kanban board** (`.kanban`): items by status/priority with urgency-colored headers
- **Waterfall chart** (`.waterfall`): bar charts with green/yellow/red fills and percentage widths
- **Callout boxes** (`.callout`): key insights with colored left border (pink for emphasis, green for resolution, storm-blue for reference)
- **Matrix table** (`.matrix-table`): feature comparison or multi-criteria grids
- **Architecture diagrams** (`.arch-layer`): layered box diagrams for system overviews
- **Extensibility grid** (`.ext-grid`): card grid for categorized lists

**Tab organization principle:** Each tab should have a clear purpose. Common patterns:
- Overview / Detail / Recommendations / Next Steps
- Executive Summary / By Category / Comparison / Action Plan
- Current State / Analysis / Findings / Implementation

### Step 4: Build the HTML

Use `/data:create-viz` for any chart or visualization components and `/data:build-dashboard` for the overall assembly. Apply `/document-skills:web-artifacts-builder` patterns for interactive elements.

**Structural requirements:**
- Single self-contained HTML file (all CSS inline in `<style>`, all JS inline in `<script>`)
- No external dependencies (no CDNs, no fetch calls, no images unless base64)
- Tab switching via vanilla JS (data-tab attributes, classList toggle)
- Collapsible sections via `onclick="this.classList.toggle('open')"`
- Responsive grid with mobile breakpoint at 768px
- Smooth transitions: `transition: transform 0.15s, box-shadow 0.15s`
- Hover lift effect on interactive cards: `transform: translateY(-2px)`
- Fade-in animation on tab switch

**Visual rules:**
- Background: obsidian black (#131315)
- Cards: dark teal (#1a2a30) with subtle border (#2a3f48)
- Accent: power pink (#ff70db) for headlines, active tabs, emphasis labels
- Status colors: green (#4caf50) good, yellow (#ffc107) warning, red (#f35f36) critical
- Text: ivory white (#f0f0f0) primary, fog grey (#909da3) secondary
- Font sizes: stat values 1.4rem bold, body 0.85rem, labels 0.72-0.75rem uppercase with letter-spacing
- Border radius: 8-16px depending on component size
- Spacing: 8px base grid

**Footer:** Include generation date and "Generated by Claude Code" credit.

### Step 5: Add print styles

This is mandatory. The dashboard must print cleanly. Include these print rules:

```css
@media print {
  * { print-color-adjust: exact; -webkit-print-color-adjust: exact; }
  body { background: #fff; color: #131315; }
  .tab-bar { display: none; }
  .tab-content { display: block !important; page-break-before: always; overflow: visible; }
  .tab-content:first-of-type { page-break-before: avoid; }
  /* break-inside: avoid on all cards, collapsibles, callouts */
  /* Force-show all collapsed content */
  /* Remove hover transforms */
}
```

### Step 6: Output and open

1. Write the file to `~/Claude-Stuff/[topic-slug]-research-dashboard.html`
2. Open it with `open ~/Claude-Stuff/[topic-slug]-research-dashboard.html`
3. Report the file path and a 2-3 line summary of what's in the dashboard

---

## Input formats

The skill handles these input shapes:

**Consolidated report** (most common): A numbered or tiered list of findings with descriptions. Example: the 12-finding synthesis from a 5-agent review.

**Raw agent outputs**: Multiple agent messages with overlapping findings. The skill deduplicates and synthesizes before visualizing.

**Dispatch job results**: One or more job output files. Read them, extract findings, structure, and visualize.

**Manual data**: Damon pastes or describes research. Structure it, confirm the interpretation, then build.

If the input is ambiguous or insufficient for a meaningful dashboard, ask one clarifying question before proceeding. Don't build a dashboard with placeholder data.

---

## Quality checklist

Before declaring the dashboard complete:

- [ ] All tabs navigate correctly
- [ ] All collapsible sections expand/collapse
- [ ] Stat card colors match severity (green/yellow/red)
- [ ] Finding cards are tier-ranked (Tier 1 first)
- [ ] Print preview shows all content, no clipping
- [ ] Mobile responsive (check 768px breakpoint)
- [ ] No placeholder text or "Lorem ipsum"
- [ ] Footer has generation date
- [ ] File opened in browser for Damon to review
