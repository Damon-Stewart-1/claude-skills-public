---
name: ap-bio-study-guide
description: "Use this skill when building a study guide from a student's textbook and teacher worksheets. Triggers: 'study guide', 'build study guide', 'test prep', 'make flashcards', 'AP Bio study', 'exam review', or any request to create study materials from textbook PDFs and worksheet photos. Produces markdown reference, interactive HTML with tabs/checkboxes, and Quizlet-ready flashcard CSVs."
---

# Study Guide Builder

Build comprehensive, teacher-test-focused study guides from textbook PDFs and teacher worksheet photos.

## What This Skill Produces (per chapter)

1. **Markdown study guide** (`.md`) — 5-section reference document
2. **Interactive HTML** (`.html`) — Tabbed, collapsible, checkboxes with localStorage, print-friendly
3. **Flashcard CSV** (`.csv`) — Tab-separated term|definition for Quizlet import

## Intake — Gather These Before Starting

Ask the user for:

1. **Student name** — for personalizing file names
2. **Course and unit** — e.g., "AP Bio Unit 5"
3. **Textbook PDF path** — local path to the PDF
4. **Worksheet photos** — paths to teacher worksheet/study guide images
5. **Chapter list** — which chapters are covered, with page ranges
6. **Output location** — where to save files (Google Drive folder, local directory, etc.)
7. **Deploy?** — whether to deploy the HTML to Vercel

## Pre-Flight Checklist

Before starting content extraction:

- [ ] Create output directory
- [ ] Create working context directory at `/tmp/study_context/`
- [ ] Initialize `progress.md` with phase tracker
- [ ] Verify `pdftoppm` works: `eval "$(/opt/homebrew/bin/brew shellenv)" && which pdftoppm`
- [ ] Test PDF conversion on one page to confirm offset (PDF page vs. book page)
- [ ] Verify all worksheet photos are readable
- [ ] Determine correct page offset: read first and last PDF pages, note book page numbers

## Phase 1: Extract Worksheet Questions

1. Read ALL worksheet photos using the Read tool
2. Transcribe every question, topic, and vocabulary term
3. Save to `/tmp/study_context/worksheet_questions.md`
4. Note which questions map to which chapters

## Phase 2: Extract Textbook Content (Per Chapter)

For each chapter:

1. **Convert PDF pages to JPEG** (batch of 5-7 pages at a time):
   ```bash
   eval "$(/opt/homebrew/bin/brew shellenv)" && pdftoppm -jpeg -r 120 -f [START] -l [END] "[PDF_PATH]" /tmp/study_imgs/ch[N]
   ```

2. **Read every page** using the Read tool on the JPEG files

3. **Extract bold terms** with definitions and page numbers → save to `/tmp/study_context/chapter[N]_terms.md`

4. **Extract figure references** (number, page, description) → save to `/tmp/study_context/chapter[N]_figures.md`

5. **Generate predicted test questions** based on worksheet patterns → append to `/tmp/study_context/predicted_test_questions.md`

## Phase 3: Build Output Files (Per Chapter)

### Markdown Study Guide Structure (5 sections)

```markdown
# [Student]'s [Course] Study Guide — Chapter [N]: [Title]
**[Textbook], [Edition] | Pages [X]–[Y]**

## Section 1: Key Terms
Table: Term | Definition | Page | flagged if on worksheet

## Section 2: Key Figures
Table: Figure # | Page | Description | Worksheet relevance

## Section 3: Concept Summaries
One subsection per textbook concept (e.g., 10.1, 10.2, 10.3, 10.4)
Include comparison tables for high-value topics

## Section 4: Predicted Test Questions with Worked Answers
Based on worksheet patterns; include point values if known
Use nested details/summary for hide/show answers

## Section 5: Quick-Review Checklist
Checkboxes organized by:
- Test study guide topics
- Chapter worksheet topics
- Must-know vocabulary
```

### Interactive HTML Structure

- **Tabbed navigation** at top — one tab per chapter, defaults to first chapter
- **Download bar** — CSV download buttons for each chapter's flashcards
- **Per-chapter content:**
  - Collapsible `<details>` sections matching the 5 markdown sections
  - `<input type="checkbox">` elements for the checklist
  - Progress bar showing checklist completion percentage
- **localStorage persistence** — checkbox state saves per browser
- **Print CSS** — clean printing with all sections expanded
- **Self-contained** — no external dependencies, inline CSS/JS
- **Color coding:**
  - Blue = terms/figures headers
  - Green = concept summaries and checklists
  - Orange = predicted test questions
  - Red = critical/high-value items (with point badges if applicable)
  - Yellow highlight = teacher vocabulary list terms

### Flashcard CSV Format

- Tab-separated (for Quizlet import)
- Column 1 = term or question
- Column 2 = definition or answer (include page reference)
- Include both vocabulary terms AND concept questions (e.g., "What separates in Meiosis I?" → "Homologous chromosomes")
- No header row

## Phase 4: Deploy (if requested)

1. Create project directory: `~/[project-name]/`
2. Copy HTML as `index.html` and CSVs to project directory
3. Deploy to Vercel pro team:
   ```bash
   cd ~/[project-name] && eval "$(/opt/homebrew/bin/brew shellenv)" && export NVM_DIR="$HOME/.nvm" && . "/opt/homebrew/opt/nvm/nvm.sh" && unset VERCEL_ORG_ID && unset VERCEL_PROJECT_ID && vercel --yes --prod --scope earned-impact-fka-amp-local
   ```

## Phase 5: Quizlet Import Instructions (provide to user)

1. Download a CSV file from the deployed site
2. Go to quizlet.com → Create Set
3. Click "Import" (top right)
4. Set "Between term and definition" to **Tab**
5. Set "Between rows" to **New line**
6. Paste CSV contents → Import
7. Repeat for each chapter

## Quality Checks (per chapter)

Before marking a chapter complete, verify:

- [ ] Every bold term from textbook pages is in the study guide
- [ ] Every question/topic from teacher worksheets is addressed
- [ ] Figure references have correct page numbers
- [ ] High-value items (worth extra points) are flagged with point badges
- [ ] Predicted test questions cover all worksheet question types
- [ ] CSV has no formatting errors (clean tab separation, no stray quotes)
- [ ] HTML tabs switch correctly
- [ ] Checkboxes persist state across page reloads
- [ ] Progress bar updates when checking boxes

## Context Persistence

Save working files to `/tmp/study_context/` so content survives between iterations:
- `progress.md` — phase tracker
- `worksheet_questions.md` — all transcribed teacher questions
- `chapter[N]_terms.md` — extracted terms per chapter
- `chapter[N]_figures.md` — figure inventory per chapter
- `predicted_test_questions.md` — predicted test Qs with worked answers
