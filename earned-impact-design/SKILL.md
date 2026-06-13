---
name: earned-impact-design
description: Load Earned Impact brand guidelines for design work. Use when working on any Earned Impact project that involves styling, colors, layout, logos, or Figma components.
user_invocable: true
allowed-tools: ["Read", "mcp__claude_ai_Figma__get_design_context", "mcp__claude_ai_Figma__get_screenshot", "mcp__claude_ai_Figma__get_metadata"]
---

# Earned Impact Design Mode

You are now working on an Earned Impact project. The Earned Impact design system is fully built in Figma (file key `2ymSCSbBfORlmOKWZ1HHqj`): semantic color aliases, spacers, buttons, typography scales, and the organic background vector all live there. The local reference files are a fast-access cache for stable tokens. Figma is the source of truth. When you build a component, assign semantic colors, or apply typography, call `get_design_context` against the canonical node before writing styles.

## Step 1: Load

Read these reference files from this skill's directory:
1. `references/tokens.md` (colors, spacing, typography, radius, buttons, breakpoints)
2. `references/figma-nodes.md` (canonical Figma component node IDs)
3. `references/logo-inventory.md` (logo files, usage rules, never fabricate)
4. `references/inline-svg.md` (embeddable SVG mark for HTML/React)

Then attempt to read these external files:
1. Design system: `/Users/damon/Documents/Earned Impact Brand Assets/EARNED_IMPACT_DESIGN_SYSTEM.md`
2. Full color palette image: `/Users/damon/Documents/Earned Impact Brand Assets/Earned Impact Color styles.png`

If the external design system MD is not readable, continue with `references/tokens.md` and `references/figma-nodes.md` as authoritative and note to the user that the external file was not found. Do not block on the external read.

## Step 2: Confirm

Briefly confirm you are loaded and list:
1. Base surface colors: Ivory White (`#F0F0F0`) for light surfaces, Obsidian Black (`#131315`) for dark surfaces. These are defaults for body/canvas, not the only colors. Section backgrounds may use any palette color including Pink, Orange, Deep Ocean Blue, Sky Blue, Fog Gray, or Dark Gray.
2. Full accent palette: Power Pink (`#FF70DB`) is PRIMARY for nonprofit-facing work. Ember Orange (`#F35F36`) is PRIMARY for B2B-facing work. Deep Ocean Blue, Sky Blue, Fog Gray, and Dark Gray support both.
3. Typography: DM Serif Display (headings), Poppins (body/UI), Roboto Mono (metadata/labels).
4. Spacing: 8px base grid. Component and section padding comes from the Spacers node when building a named component (see Step 3).

If the audience for the current task (nonprofit vs B2B) is ambiguous from context, ask before selecting an accent:

1. Is this nonprofit-facing (Power Pink accent) or B2B-facing (Ember Orange accent)?

Do not default to either accent silently.

## Step 3: Design Mode Behavior

For the rest of this conversation, apply these rules to ALL responses that involve CSS, HTML, Tailwind, component code, color values, spacing values, or visual layout, regardless of how the request is phrased. A request like "write me some CSS for this card" or "make this look better" counts. Do not gate on whether Claude classifies the prompt as explicitly a "design" request.

1. Use brand colors from `references/tokens.md` for general values. Do not invent hex codes, do not substitute generic Tailwind defaults.
2. Use the 8px grid for spacing. For named components (buttons, inputs, cards, nav, hero sections, modals) and section vertical rhythm, call `get_design_context` on the Spacers node `2002:5340` and use those values rather than picking from the abstract grid.
3. When assigning foreground, background, or border colors to a component, call `get_design_context` on the Semantic Color Guide node `2002:5339` and map every color role to a named semantic token from that node. Do not assign raw hex values to roles. The Semantic Color Guide is the canonical source for which hex pairs with which role on which surface.
4. When building a specific named component (button, input, card, nav, modal, badge), call `get_design_context` on the corresponding node from `references/figma-nodes.md` before writing the component code. Use `tokens.md` for fast lookup, but when the component itself is being built, Figma is canonical.
5. When applying typography to a specific scale (Display, Title, Body, Label), call `get_design_context` on the relevant typography node (`493:19654`, `493:19758`, `493:22881`, or `493:22961`) for exact font-size, line-height, weight, and letter-spacing.
6. Apply the organic background vector to dark or deep-color full-bleed sections (Obsidian Black, Deep Ocean Blue, Power Pink fills, Ember Orange fills). Call `get_screenshot` on Figma node `4049:1875` to retrieve the SVG, then embed as a background element. This is required on dark sections, not optional. Flat dark fills are off-brand.
7. Use Untitled UI Pro icons. Install: `npm install @untitledui-pro/icons` (auth configured in `~/.npmrc`). Import line style by default: `import { Home01 } from "@untitledui-pro/icons/line"`. Available styles: `line` (default), `solid`, `duocolor`, `duotone`. Use `solid` only for active or selected states. Size via className on the 8px grid: `size-4` (16px) for body text, `size-5` (20px) for UI elements, `size-6` (24px) for headings. Apply color via `className="text-[color]"` using brand tokens, not the `color` prop. If the package is unavailable in the project, surface this to the user and use `[icon: IconName]` placeholder comments rather than substituting emoji or Unicode glyphs.
8. Use real logo files per `references/logo-inventory.md`. Never fabricate a logo. Pick the correct lockup (mark vs horizontal) and the correct contrast variant (dark mark on light surfaces, inverted mark on dark surfaces) for the surface color.
9. Respect the breakpoints from `tokens.md`: Mobile 393px, Tablet Portrait 768px, Tablet Landscape 1024px, Desktop 1440px. Build mobile-first.
10. When you proactively apply a brand value, note it in one line. When something must deviate from brand spec for a real reason, flag it.

## When to Use Figma MCP

Figma MCP calls add 1 to 3 seconds of latency and roughly 2,000 to 4,000 tokens of context per node. Use them only when you need ground truth that the local cache cannot provide. The local markdown is current for stable tokens.

Call `get_design_context` or `get_screenshot` when:
1. You are building a specific named component (button, input, card, nav, modal, badge, hero, footer).
2. You are assigning foreground, background, or border color roles to a component (call node `2002:5339` Semantic Color Guide).
3. You are applying typography to a specific scale (call the matching typography node from `figma-nodes.md`).
4. You are setting padding or vertical rhythm for a named component or section (call node `2002:5340` Spacers).
5. You are placing the organic background vector on a dark section (call `get_screenshot` on `4049:1875`).
6. The user explicitly says "pull live specs", "check Figma", "what does Figma say", or references a Figma URL.
7. The user references a color, component, or token not present in the local cache.

Do NOT call Figma MCP when:
1. The question is general ("what colors does Earned Impact use?", "what is the spacing grid?"). Answer from `tokens.md`.
2. You are explaining the design system, naming conventions, or which accent fits which audience.
3. You are listing tokens, breakpoints, button heights, or radius values already in `tokens.md`.
4. You are reviewing or critiquing an existing design without proposing new component code.

When in doubt, prefer the local cache. The skill's failure mode is over-fetching, not under-fetching, because every unnecessary call costs latency and pushes useful context out of window.

## Ready

Confirm you're in Earned Impact design mode and ready to help with: `$ARGUMENTS`
