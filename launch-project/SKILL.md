---
name: launch-project
description: Extract structured project data from a Statement of Work for Productive.io setup. Use when the user says "launch project", "extract SoW", "set up project", or "/launch-project". Takes a SoW (pasted text or Google Drive link) and produces JSON that goes into the Project Launcher web app.
user_invocable: true
---

# Launch Project — SoW Extraction

Extract structured project data from a Statement of Work using Gemini (free tier), producing JSON for the Project Launcher app.

## Steps

1. **Get the SoW text.** The user will either:
   - Paste the SoW text directly
   - Provide a Google Drive link (fetch it with `curl -sL "https://docs.google.com/document/d/{id}/export?format=txt"`)

2. **Send to Gemini for extraction.** Use the `/gemini` skill with this prompt:

```
Extract structured project data from this Statement of Work. Return ONLY valid JSON matching this exact schema — no markdown, no explanation:

{
  "client_name": "Company/brand name",
  "client_contact": "Primary contact person name",
  "company_name": "Legal entity name (e.g., 'Company, LLC')",
  "project_name": "Short name like 'Contact/Brand — Service Type'",
  "service_type": "Type of service",
  "start_date": "YYYY-MM-DD",
  "end_date": "YYYY-MM-DD",
  "total_value": 34109,
  "monthly_retainer": 11370,
  "term_months": 3,
  "phases": [
    {
      "name": "Month 1 — Phase Name",
      "month_number": 1,
      "task_lists": [
        {
          "name": "Category Name",
          "tasks": [
            { "name": "Task description", "description": "Details if any", "due_date": "YYYY-MM-DD", "is_milestone": false }
          ]
        }
      ]
    }
  ],
  "placements": [
    { "publication": "Name", "domain_authority": 95, "format": "Article Type", "target_month": 2 }
  ],
  "deliverables": ["Deliverable 1", "Deliverable 2"],
  "milestones": [
    { "name": "Milestone Name", "due_date": "YYYY-MM-DD", "description": "What it means" }
  ]
}

Rules:
- Extract ALL deliverables, tasks, and milestones from the SoW
- Group tasks into phases/months as described
- For placements, extract every publication with DA and format
- Calculate dates from the contract start date
- project_name format: "Contact/Brand — Service Type"

--- SOW TEXT ---
{SOW_TEXT_HERE}
```

3. **Validate the JSON.** Parse it and check:
   - Has `project_name`, `client_name`, `phases` (required)
   - `phases` has at least 1 entry with `task_lists`
   - `total_value` and `monthly_retainer` are numbers

4. **Output the JSON.** Print the validated JSON so the user can copy it into the Project Launcher web app at the `/review` page.

5. **Tell the user what to do next:**
   - Copy the JSON above
   - Open the Project Launcher app
   - Paste it in and review before creating in Productive.io
