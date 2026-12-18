---
name: pharmacy-ce-assist
description: "Read a pharmacy CE exam from the user's browser; answer it."
version: 1.0.0
author: Jonathan Almanzar (via Hermes Agent)
license: MIT
platforms: [windows]
metadata:
  hermes:
    tags: [pharmacy, continuing-education, CE, CPE, ui-automation, chrome]
    category: productivity
    related_skills: [computer-use]
---

# Pharmacy CE Assist

Use when the user has a pharmacy CE/CPE course or exam open in THEIR Chrome
window on THEIR Windows PC and asks for help ("I'm doing a CE, help me",
"another one on my screen"). You read the page, reason over the course
material, and hand back answers. The user clicks.

Seen platforms: Health Mart University (healthmartuniversity.ceimpact.com,
CEimpact LMS, Vimeo video + PDF handout + exam) and Articulate Rise 360
(share.articulate.com lessons with inline knowledge checks).

## Hard rules

1. NEVER select a radio button, type into the exam, or click Submit. The user
   enters answers. End every answer report with "Nothing selected or submitted."
2. Ground answers in the course's own material (handout PDF, lesson text,
   video transcript) before falling back to general pharmacy knowledge — CE
   exams test what THE PRESENTATION said, which can differ from textbook phrasing.
3. Only answer knowledge questions. Evaluation/survey items ("rate the
   presenter", NABP e-Profile ID, practice setting, DOB) are the user's
   personal data — point them out and leave them alone.
4. Don't touch other Chrome windows/tabs (mail, calendar, Slack) you see in
   list_windows. Target only the CE window.

## Workflow

### 1. Find the CE window

```
computer_use(action="list_windows")
```

Pick the chrome.exe entry whose title names the course/LMS. Note BOTH `pid`
and `window_id` — `capture` refuses one without the other.

### 2. Dump the page text (preferred: PowerShell UI Automation)

Use `scripts/read_ce_page.ps1` (in this skill dir) with the window handle:

```
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<skill_dir>/scripts/read_ce_page.ps1" -Hwnd <window_id> -Out "$LOCALAPPDATA/hermes/cache/scratch/ce_latest.txt"
```

It walks the window's `Document` element, prints the full `TextPattern`
text, then prints every `RadioButton` name as `OPTION N: ...`, then the
address-bar URL. The OPTION list matters: on CEimpact exam pages the
document text shows answer choices as `a. ?` / `b. ?` — the real option
wording only lives on the radio buttons. Options are listed in page order,
so group them by the question's choice count (4 for MC, 2 for True/False).

Why not `computer_use capture`? Chrome's AX tree truncates long text labels
and caps element count; the TextPattern dump is complete and ~1 call.
`capture mode=ax` is still fine for orientation (which lesson, progress %,
button names).

### 3. Get the course material

- **PDF handout (CEimpact "Course Materials" tab):** the handout link opens
  the PDF in a new tab at `prodceilms.blob.core.windows.net/attachments/...pdf`.
  Clicking via computer_use works but returns `effect: unverifiable`; read
  the address bar afterwards (the script prints it), then
  `Invoke-WebRequest` the URL to scratch and `read_file` it (PDF text layer
  extracts fine).
- **Rise 360 lesson:** the share link (`share.articulate.com/<id>`) is public.
  Open it in the headless browser (`browser_exec` → `new_tab(url)`;
  `js('document.body.innerText')`) and read the whole lesson — no need to
  scroll the user's window.
- **Video-only course:** ask the user whether a transcript/CC exists; otherwise
  answer from pharmacy knowledge and say so.

### 4. Answer

Format per question: `N. LETTER — short restatement of the choice`, then a
one-line `Sequence: C, D, A, ...` the user can key in quickly. Add a one-
sentence rationale only where the choice is non-obvious or where the
handout wording decides between two plausible options. Flag evaluation
questions separately. Close with "Nothing selected or submitted."

### 5. Repeat

User says "next one" / "another one on my screen" → go back to step 1.
Window handles DO NOT survive a Chrome restart; see pitfalls.

## Pitfalls

- `FromHandle` throws "Unrecognized error" / ElementNotAvailable → stale
  hwnd. Re-run `list_windows` and use the new `window_id`.
- `capture` returns `<capture targeting requires both pid and window_id>` →
  you passed only one of them.
- Document text is full of `?` glyphs — those are icon-font characters
  (FontAwesome) and radio placeholders, not missing data.
- Clicking a handout link may spawn an `Untitled` tab that is still loading;
  wait ~1s then read the address bar, or re-list windows.
- The exam Submit button is often enabled before every question is answered.
  Doesn't matter — you don't click it.
- Rise 360 lessons expose nothing useful in the user's window beyond the
  current scroll position; always use the public share link instead.

## Zero-dependency fallback

If `computer_use` is not installed, get the hwnd with PowerShell:

```
powershell.exe -NoProfile -Command "Get-Process chrome | ? MainWindowTitle | select Id,MainWindowHandle,MainWindowTitle"
```

Then run `read_ce_page.ps1` with that handle. Everything else (PDF download,
read_file) is plain terminal + file tools.
