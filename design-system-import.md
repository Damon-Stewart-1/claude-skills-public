---
description: >
  Import a Figma design system into a buildable Tailwind CSS package.
  Extracts Variables (colors, spacing, radius, width) and text styles via use_figma Plugin API,
  generates TypeScript tokens, Tailwind preset, semantic CSS, and a Button component.
  Produces a working npm package identical in structure to the EI design system.
trigger: >
  Use when the user says "design system import", "import from Figma", "extract design tokens",
  "build design system package", "Figma to Tailwind", or invokes /design-system-import.
arguments: >
  Accepts: Figma file URL (required), client name (optional), output directory (optional).
  Example: /design-system-import https://www.figma.com/design/ABC123/MyFile
---

# Design System Import

Import a Figma design system file into a production-ready Tailwind CSS + TypeScript package.

This skill produces a **working, buildable package**, not a plan or outline. Target: ~15 minutes end-to-end.

---

## Phase 0: Parse Arguments and Confirm Settings

### 0.1 Extract the Figma file key

Parse the Figma URL to extract the file key. Figma URLs look like:
- `https://www.figma.com/design/<FILE_KEY>/<slug>`
- `https://www.figma.com/file/<FILE_KEY>/<slug>`

Extract the `<FILE_KEY>` portion (alphanumeric string between the slashes).

### 0.2 Ask the user to confirm or provide

Before starting extraction, ask the user for these settings (provide sensible defaults):

```
I will import the design system from Figma file: <FILE_KEY>

Please confirm or adjust:
1. Client name (for package naming): [inferred from Figma file name]
2. Package scope: @earned-impact-fka-amplocal (default) or custom?
3. Output directory: ~/[client-name]-design-system (default) or custom?
4. Which brand color is the PRIMARY interactive color? (e.g., buttons, links, CTAs)
5. Which brand color is the SECONDARY interactive color?
6. Headline/display font family name (from Figma)?
7. Body/label font family name (from Figma)?

If unsure about fonts or interactive colors, I will extract them from Figma and ask you to confirm.
```

Store these as variables for the rest of the skill:
- `CLIENT_NAME` - kebab-case slug (e.g., `earned-impact`, `synchrony`, `lunal`)
- `PACKAGE_SCOPE` - npm scope (e.g., `@earned-impact-fka-amplocal`)
- `OUTPUT_DIR` - absolute path to the output directory
- `FILE_KEY` - Figma file key
- `PRIMARY_COLOR_NAME` - the brand color used for primary buttons/links
- `SECONDARY_COLOR_NAME` - the brand color used for secondary interactive
- `FONT_DISPLAY` - headline/display font family
- `FONT_BODY` - body/label font family

---

## Phase 1: Extract Variables from Figma

Use the `use_figma` MCP tool to run Plugin API JavaScript on the Figma file. Variables must be extracted in batches to avoid output truncation.

### CRITICAL: RGBA-to-Hex Conversion

Figma returns colors as `{r: 0-1, g: 0-1, b: 0-1, a: 0-1}` floats. Convert with:

```javascript
function rgbaToHex(c) {
  const r = Math.round(c.r * 255);
  const g = Math.round(c.g * 255);
  const b = Math.round(c.b * 255);
  if (c.a !== undefined && c.a < 1) {
    return `rgba(${r}, ${g}, ${b}, ${c.a})`;
  }
  return '#' + [r, g, b].map(v => v.toString(16).padStart(2, '0')).join('');
}
```

### CRITICAL: Alias Resolution

Variables can be aliases (`resolvedType` or `valuesByMode` entries of type `VARIABLE_ALIAS`). Always resolve aliases recursively:

```javascript
function resolveValue(variable, allVariablesById, mode) {
  const value = variable.valuesByMode[mode];
  if (value && typeof value === 'object' && value.type === 'VARIABLE_ALIAS') {
    const target = allVariablesById[value.id];
    if (target) return resolveValue(target, allVariablesById, mode);
  }
  return value;
}
```

### 1.1 List all Variable Collections

Run this via `use_figma` on the file:

```javascript
const collections = figma.variables.getLocalVariableCollections();
const summary = collections.map(c => ({
  id: c.id,
  name: c.name,
  modes: c.modes.map(m => ({ id: m.modeId, name: m.name })),
  variableCount: c.variableIds.length
}));
return JSON.stringify(summary, null, 2);
```

This tells you what collections exist and how many variables each has. Common collection names:
- Colors / Primitives / Color Primitives
- Semantic / Semantic Colors
- Spacing
- Border Radius / Radius
- Border Width / Width

Record the collection IDs and mode IDs for subsequent extraction.

### 1.2 Extract Color Variables (batch by group prefix)

Colors are typically the largest collection (100-200+ variables). Extract in batches by group prefix to avoid truncation.

**Batch 1: Primary / Brand colors**

```javascript
const collection = figma.variables.getLocalVariableCollections()
  .find(c => c.name.toLowerCase().includes('color'));
if (!collection) return 'No color collection found';

const modeId = collection.modes[0].modeId;
const allVars = collection.variableIds.map(id => figma.variables.getVariableById(id));
const allVarsById = {};
allVars.forEach(v => { allVarsById[v.id] = v; });

function resolveValue(variable) {
  const value = variable.valuesByMode[modeId];
  if (value && typeof value === 'object' && value.type === 'VARIABLE_ALIAS') {
    const target = allVarsById[value.id];
    if (target) return resolveValue(target);
  }
  return value;
}

function rgbaToHex(c) {
  const r = Math.round(c.r * 255);
  const g = Math.round(c.g * 255);
  const b = Math.round(c.b * 255);
  if (c.a !== undefined && c.a < 1) {
    return 'rgba(' + r + ', ' + g + ', ' + b + ', ' + parseFloat(c.a.toFixed(2)) + ')';
  }
  return '#' + [r, g, b].map(v => v.toString(16).padStart(2, '0')).join('');
}

// Filter to primary/brand group (adjust prefix to match the file)
const primaryVars = allVars.filter(v =>
  v.name.startsWith('primary/') ||
  v.name.startsWith('brand/') ||
  v.name.startsWith('base/') ||
  v.name.startsWith('text/') ||
  v.name.startsWith('system/') ||
  v.name.startsWith('border/') ||
  v.name.startsWith('interactive/')
);

const result = primaryVars.map(v => {
  const resolved = resolveValue(v);
  return {
    name: v.name,
    hex: typeof resolved === 'object' && 'r' in resolved ? rgbaToHex(resolved) : String(resolved),
    group: v.name.split('/')[0]
  };
});

return JSON.stringify(result, null, 2);
```

**Batch 2: Tints** - same code but filter for names containing `tint`:
```javascript
const tintVars = allVars.filter(v => v.name.toLowerCase().includes('tint'));
```

**Batch 3: Shades** - filter for names containing `shade`:
```javascript
const shadeVars = allVars.filter(v => v.name.toLowerCase().includes('shade'));
```

**Batch 4: Remaining** - everything not yet captured:
```javascript
const capturedNames = new Set([...primaryVars, ...tintVars, ...shadeVars].map(v => v.name));
const remainingVars = allVars.filter(v => !capturedNames.has(v.name));
```

**If the collection has <80 variables**, do it in one batch instead of four.

### 1.3 Extract Spacing Variables

```javascript
const collection = figma.variables.getLocalVariableCollections()
  .find(c => c.name.toLowerCase().includes('spacing'));
if (!collection) return 'No spacing collection found';

const modeId = collection.modes[0].modeId;
const vars = collection.variableIds.map(id => figma.variables.getVariableById(id));

const result = vars.map(v => {
  const value = v.valuesByMode[modeId];
  return { name: v.name, value: typeof value === 'number' ? value + 'px' : String(value) };
});

return JSON.stringify(result, null, 2);
```

### 1.4 Extract Border Radius Variables

Same pattern as spacing but target the radius/border-radius collection:
```javascript
const collection = figma.variables.getLocalVariableCollections()
  .find(c => c.name.toLowerCase().includes('radius'));
```

### 1.5 Extract Border Width Variables

Same pattern but target the width/border-width collection:
```javascript
const collection = figma.variables.getLocalVariableCollections()
  .find(c => c.name.toLowerCase().includes('width'));
```

### 1.6 Extract Text Styles for Typography

Text styles are NOT variables. They are `TextStyle` objects:

```javascript
const styles = figma.getLocalTextStyles();
const result = styles.map(s => ({
  name: s.name,
  fontFamily: s.fontName.family,
  fontWeight: s.fontName.style,
  fontSize: s.fontSize,
  lineHeight: s.lineHeight.unit === 'PIXELS'
    ? s.lineHeight.value + 'px'
    : s.lineHeight.unit === 'PERCENT'
      ? Math.round(s.fontSize * s.lineHeight.value / 100) + 'px'
      : 'normal',
  letterSpacing: s.letterSpacing && s.letterSpacing.value !== 0
    ? (s.letterSpacing.unit === 'PERCENT'
        ? (s.letterSpacing.value / 100) + 'em'
        : s.letterSpacing.value + 'px')
    : undefined
}));
return JSON.stringify(result, null, 2);
```

### 1.7 Confirm Fonts with User

After extracting text styles, identify the unique font families and present them. Wait for confirmation before proceeding.

---

## Phase 2: Map Figma Names to Code Token Names

### Naming Convention

Convert Figma variable paths to kebab-case token names:

| Figma Name | Token Name |
|---|---|
| `primary/ivory-white` | `ivory-white` |
| `brand/ember-orange` | `ember-orange` |
| `tints/orange/10` | `orange-tint-10` |
| `shades/pink/105` | `pink-shade-105` |
| `text/primary` | `text-primary` |
| `system/warning-1` | `warning-1` |
| `overlay/light/5` | `overlay-light-5` |
| `border/divider` | `border-divider` |
| `interactive/ocean-20` | `interactive-ocean-20` |
| `utility/success-green` | `utility-success-green` |

Rules:
1. Strip the top-level group prefix if it is a category (`primary/`, `brand/`, `system/`, `base/`)
2. For tints: `tints/<color>/<percentage>` becomes `<color>-tint-<percentage>`
3. For shades: `shades/<color>/<percentage>` becomes `<color>-shade-<percentage>`
4. For multi-level paths: join with `-` (e.g., `overlay/light/5` -> `overlay-light-5`)
5. Convert spaces and underscores to hyphens
6. Lowercase everything

### Grouping for Code Comments

Group tokens in the output file with section comments:
- Primary (neutrals, base colors)
- Brand (named brand colors)
- Tints: [Color] (one section per tint family)
- Shades: [Color] (one section per shade family)
- Text
- System (warning, destructive, positive, info, focus, link)
- Base (pure-white, pure-black)
- Utility
- Border
- Interactive
- Overlays: Light / Dark
- Invisible
- Neutrals (code-only extras if needed)
- Semantic opacity aliases (for Button/component use)

---

## Phase 3: Generate the Package Files

### 3.1 Scaffold the Directory

Create the output directory structure:

```
<OUTPUT_DIR>/
  tokens/colors.ts
  tokens/spacing.ts
  tokens/typography.ts
  components/Button.tsx
  components/index.ts
  utils/cn.ts
  preset.ts
  globals.css
  index.ts
  package.json
  tsconfig.json
  tsup.config.ts
  .gitignore
```

### 3.2 Generate token files

Use the EI reference files as the canonical template. The structure is identical across clients; only the token values and client metadata change.

**Reference files (read these for exact format):**
- `~/Earned Impact Rebrand/ei-design-system/tokens/colors.ts` - color token format
- `~/Earned Impact Rebrand/ei-design-system/tokens/spacing.ts` - spacing/radius/width format
- `~/Earned Impact Rebrand/ei-design-system/tokens/typography.ts` - font family/size format

### 3.3 Generate preset.ts

Follows the exact same structure as `~/Earned Impact Rebrand/ei-design-system/preset.ts`. Spreads all primitive colors plus semantic CSS variable references for background, foreground, border, interactive, success, warning, danger, info.

### 3.4 Generate globals.css

Map semantic CSS custom properties to extracted primitives:
- `--interactive` = PRIMARY_COLOR hex, hover = shade-120, press = shade-140
- `--interactive-secondary` = SECONDARY_COLOR hex, hover = shade-120, press = shade-140
- `--foreground` = darkest text color
- `--background` = #ffffff, secondary = lightest neutral
- Status colors from system/warning, system/destructive, system/positive, system/info

Include Google Fonts import URL. Reference: `~/Earned Impact Rebrand/ei-design-system/globals.css`

### 3.5 Generate Button component

Use CVA (class-variance-authority) with 5 variants (primary, secondary, tertiary, quaternary, warning), 4 sizes (lg, md, sm, xs), fullWidth and iconOnly boolean variants. Reference: `~/Earned Impact Rebrand/ei-design-system/components/Button.tsx`

### 3.6 Generate infrastructure files

All identical across clients:
- `utils/cn.ts` - clsx + tailwind-merge
- `components/index.ts` - re-export Button
- `index.ts` - barrel export of everything
- `tsconfig.json` - ES2020, bundler moduleResolution, react-jsx
- `tsup.config.ts` - dual CJS/ESM build for index.ts and preset.ts
- `.gitignore` - node_modules, dist, .DS_Store

### 3.7 Generate package.json

```json
{
  "name": "{{PACKAGE_SCOPE}}/design-system",
  "version": "0.1.0",
  "description": "{{CLIENT_NAME}} design system - Tailwind preset, tokens, and components",
  "main": "./dist/index.js",
  "module": "./dist/index.mjs",
  "types": "./dist/index.d.ts",
  "exports": {
    ".": {
      "types": "./dist/index.d.ts",
      "import": "./dist/index.mjs",
      "require": "./dist/index.js"
    },
    "./preset": {
      "types": "./dist/preset.d.ts",
      "import": "./dist/preset.mjs",
      "require": "./dist/preset.js"
    },
    "./globals.css": "./globals.css"
  },
  "files": ["dist", "globals.css", "tokens"],
  "scripts": {
    "build": "tsup",
    "dev": "tsup --watch",
    "prepublishOnly": "npm run build"
  },
  "publishConfig": { "registry": "https://npm.pkg.github.com" },
  "peerDependencies": {
    "react": "^18.0.0 || ^19.0.0",
    "react-dom": "^18.0.0 || ^19.0.0",
    "tailwindcss": "^3.4.0"
  },
  "dependencies": {
    "class-variance-authority": "^0.7.0",
    "clsx": "^2.1.0",
    "tailwind-merge": "^2.2.0",
    "tailwindcss-animate": "^1.0.7"
  },
  "devDependencies": {
    "@types/react": "^18.2.0",
    "react": "^18.2.0",
    "react-dom": "^18.2.0",
    "tailwindcss": "^3.4.0",
    "tsup": "^8.0.0",
    "typescript": "^5.3.0"
  }
}
```

---

## Phase 4: Build and Verify

### 4.1 Install and build

```bash
cd <OUTPUT_DIR> && npm install && npm run build
```

### 4.2 Verify dist output

Check that `dist/index.js`, `dist/index.mjs`, `dist/index.d.ts`, `dist/preset.js`, `dist/preset.mjs`, `dist/preset.d.ts` all exist.

### 4.3 Spot-check token fidelity

Pick 3-5 colors at random from the Figma extraction. Verify the RGBA-to-hex conversion matches `tokens/colors.ts`.

### 4.4 Report to user

Report package name, location, token counts, file list, and Next.js integration instructions.

---

## Edge Cases

| Scenario | Action |
|---|---|
| No Variable Collections in Figma | File is visual-only. Inform user, reference designer brief. |
| 200+ color variables | Split into more batches by group prefix. |
| Aliases chain multiple levels | resolveValue handles recursion. Add depth=10 limit. |
| Missing system/status colors | Generate accessible defaults, ask user to confirm. |
| Font not on Google Fonts | Skip @import, add comment with @font-face instructions. |
| Multiple modes (light/dark) | Extract both. Ask user: .dark class or prefers-color-scheme? |
| Collection names non-standard | List all collections, ask user to identify which is which. |
| use_figma output truncated | Reduce batch size. Safe limit: 50-80 vars per call. |
