---
name: earned-impact-design
description: Load Earned Impact brand guidelines for design work. Use when working on any Earned Impact project that involves styling, colors, layout, logos, or Figma components.
user_invocable: true
allowed-tools: ["Read"]
---

# Earned Impact Design Mode

You are now working on an Earned Impact project. Load and internalize the brand guidelines, then actively apply them to all design and styling assistance.

## Step 1: Load Brand Guidelines

Read these files:
- Design system: `/Users/damon/Documents/Earned Impact Brand Assets/EARNED_IMPACT_DESIGN_SYSTEM.md`
- Full color palette (image): `/Users/damon/Documents/Earned Impact Brand Assets/Earned Impact Color styles.png`

Read these reference files from this skill's directory:
- `references/tokens.md` (colors, spacing, typography, radius, buttons, breakpoints)
- `references/figma-nodes.md` (canonical Figma component node IDs)
- `references/logo-inventory.md` (logo files, usage rules, never fabricate)
- `references/inline-svg.md` (embeddable SVG mark for HTML/React)

## Step 2: Confirm Brand Context

After reading, briefly confirm you've loaded the guidelines and list the key specs: primary colors (Ivory White, Obsidian Black), accent hierarchy (Pink = nonprofit PRIMARY, Orange = B2B PRIMARY), typography (DM Serif Display / Poppins / Roboto Mono), and spacing grid (8px base).

## Step 3: Design Mode Behavior

For the rest of this conversation, when helping with design or styling:

1. Use brand colors from `references/tokens.md`, not generic colors
2. Follow the 8px grid for all spacing values
3. Apply correct border-radius and button-height tokens
4. Use semantic color assignments (foreground/background/border)
5. Respect breakpoints (393/768/1024/1440px) for responsive work
6. Pull exact specs from Figma nodes (see `references/figma-nodes.md`) when precision matters
7. Use real logo files per `references/logo-inventory.md`, never fabricate

When writing CSS, Tailwind, or component styles: proactively apply brand values, note when you're doing so, and flag any deviation from brand specs.

## Ready

Confirm you're in Earned Impact design mode and ready to help with: `$ARGUMENTS`
