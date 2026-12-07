---
name: linkedin-profile-edit
description: "Edit a user's LinkedIn profile in the browser: read all sections via detail pages, fix the Headline and About (both contenteditable, not textarea), update Experience Highlights, Skills and Featured, following software-engineer LinkedIn best practice."
x-omp-provenance:
  generator: manage_skill
  created: 2026-12-07T22:16:48.526Z
  updated: 2026-12-07T23:07:30.296Z
  sessions:
    - 01a2523c-a5d1-7278-9f04-911eb5c62af8
  projects:
    - /Users/ahmed.rezk/dotfiles/agents/skills/pr
---

# LinkedIn profile editing via omp browser

Use when asked to audit, suggest changes to, or edit a user's LinkedIn profile in their browser.

## Setup
- The user must sign in first. If `linkedin.com/in/me/` redirects to the auth wall, ask the user to log in in the visible browser window and wait for confirmation.
- Never navigate a borrowed tab without the user's explicit authorization.
- The `browser` tab persists across turns with `persist: true`.

## Reading the profile
A profile's main page only renders the About, Activity feed and suggestions. Use the detail pages to read each section:
- Experience: `/details/experience/`
- Education: `/details/education/`
- Skills: `/details/skills/`
- Certifications: `/details/certifications/`
- Projects: `/details/projects/`
- Courses: `/details/courses/`
- Volunteer: `/details/volunteering/`
- Recommendations: `/details/recommendations/`

Each detail page loads lazily; wait 3–4 seconds after `goto` and use `tab.text()` or `tab.ariaSnapshot()`.

## Intro card (Headline) — critical gotcha
The Edit intro dialog's Headline field is a **contenteditable div** (role textbox, aria-multiline=true), NOT a textarea or input. Standard `tab.fill`, `tab.type` and `tab.value` do NOT work.

Working pattern:
1. `tab.observe()` or `tab.ariaSnapshot()` to find the Headline textbox ref (e.g. `e72`).
2. `tab.ref("e72").click()` to focus.
3. To replace content, run evaluate code that sets `el.textContent = newText` and dispatches `InputEvent('input', …)` and `Event('change', …)`. Use `document.querySelector('[aria-multiline="true"]')` as the selector.
4. Verify with `ariaSnapshot` looking for "N out of 220 characters" and no "Exceeded maximum length" line.
5. Save with `tab.ref("eSave").click()` (the ref from the snapshot, not a string selector).
6. Reload the profile page and read the new headline from the rendered text.

Limit: 220 characters.

## About section
- Edit link: `role/link[name="Edit about"]`.
- The About editor is a **contenteditable div**, NOT a textarea. `tab.fill` does NOT work.
- Use the same pattern as Headline: find ref, click, `evaluate` to set `textContent` and dispatch `InputEvent('input')` + `Event('change')`.
- Max 2,600 characters. Median engineer About is ~170 words; 150–220 words is a sweet spot.
- Verify with ariaSnapshot looking for "N out of a maximum of 2,600 characters".

## Role edit dialog (Experience)
- Edit link: `role/link[name="Edit Lead Software Engineer at Method"]` (role + company name).
- The description field is called **"Highlights"** in the dialog, NOT "Description". It is a **contenteditable div** with aria-label "Highlights, maximum 2,000 characters".
- Use the same pattern as Headline: find ref via ariaSnapshot, `evaluate` to set `textContent` and dispatch events.
- Limit: 2,000 characters.
- Save with the Save button ref from the snapshot.

## Education, Skills, Certifications
- Detail pages show current state. Use `tab.goto(url)` and wait.
- Edit buttons are `role/link[name="Edit …"]` on the profile page.
- Skills list: reorder by dragging; pin top 5. Use `ariaSnapshot` to find refs.

## Style guide for LinkedIn content
- Headline: `[Level/role] · [specialty, 2–3 keywords] · [scope or evidence]`. First tokens must be searchable (the title a recruiter searches).
- About: open with a specific claim, prove it with 2–3 items showing scope and result, one sentence on how you work, one sentence on what you want next. No "passionate", "rockstar", "ninja", "lifelong learner".
- Experience Highlights: 3–4 lines per role, each showing ownership, scope and a result (or scope sentence if no number). Never "worked on X", "participated in", "collaborated with".
- Skills: pin the 5 that match the next role; remove anything you'd rather not defend in an interview.
- Featured: 2–3 proof items (write-ups, open-source, case studies). Empty is better than a weak certificate.
- Open to work: recruiter-only for employed engineers; the public green frame weakens negotiation.
- Education and certifications: only real, defendable ones.

## Reference articles
- Salari, "LinkedIn profile optimisation for software engineers" https://salari.dev/writing/linkedin-profile-optimization-for-software-engineers/
- HookTide, "LinkedIn Profile for Software Engineers That Gets Recruiter Replies" https://li.hooktide.io/blog/linkedin-profile-for-software-engineers
