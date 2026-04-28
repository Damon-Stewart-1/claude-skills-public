# Earned Impact Logo File Inventory

## MANDATORY: Never generate, draw, or approximate the logo
Do not create SVG paths, text-based "EI" marks, rectangles with text overlays, emoji substitutes, or any other fabricated logo. Always reference or embed the actual logo file.

## SVG Exports (primary)

| Variant | Use case | File path |
|---------|----------|-----------|
| Mark (dark on light bg) | Favicons, small UI, app icons | `~/Claude-Stuff/ei-logo-exports/svg/ei-mark-dark.svg` |
| Mark (light on dark bg) | Dark headers, footers | `~/Claude-Stuff/ei-logo-exports/svg/ei-mark-light.svg` |
| Mark (pink) | Accent/brand moments | `~/Claude-Stuff/ei-logo-exports/svg/ei-mark-pink.svg` |
| Horizontal dark | Nav bars, headers (light bg) | `~/Claude-Stuff/ei-logo-exports/svg/ei-logo-horizontal-dark.svg` |
| Horizontal light | Nav bars, headers (dark bg) | `~/Claude-Stuff/ei-logo-exports/svg/ei-logo-horizontal-light.svg` |
| Favicon 32 | Browser tab | `~/Claude-Stuff/ei-logo-exports/svg/ei-favicon-32.svg` |
| Favicon 180 | Apple touch icon | `~/Claude-Stuff/ei-logo-exports/svg/ei-favicon-180.svg` |
| Favicon 512 | PWA, large icon | `~/Claude-Stuff/ei-logo-exports/svg/ei-favicon-512.svg` |

## PNG Exports

| Resolution | Use case | Directory |
|------------|----------|-----------|
| @1x | Docs, email signatures | `~/Claude-Stuff/ei-logo-exports/png-1x/` |
| @2x | Retina web, social media | `~/Claude-Stuff/ei-logo-exports/png-2x/` |
| @4x | Print | `~/Claude-Stuff/ei-logo-exports/png-4x/` |

## Original Export Location
- Mark SVG: `/Users/damon/Documents/Earned Impact Brand Assets/ei-mark.svg`
- Wordmark SVG: `/Users/damon/Documents/Earned Impact Brand Assets/ei-wordmark.svg`
- White rectangle: `/Users/damon/Documents/Earned Impact Brand Assets/EarnedImpactLogoWhiteRectangle.jpeg`

## Usage Rules
1. **HTML/React/Vercel apps:** Use an `<img>` tag pointing to the SVG file, OR use the inline SVG from `references/inline-svg.md`. Never create a substitute.
2. **Figma `use_figma` calls:** Clone from existing instance on the Cover page (node `103:4689`). Never create rectangles + text.
3. **Documents (PDF, DOCX, PPTX):** Embed the PNG file at the appropriate resolution.
4. **Aspect ratio:** Mark is ~1:1 (95x95). Horizontal logo is 354x110 (~3.2:1). Do not distort.
5. **Minimum size:** Mark: 24px. Horizontal: 80px wide.
6. **Clear space:** Maintain at least 50% of mark height as padding on all sides.
