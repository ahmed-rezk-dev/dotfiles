#!/usr/bin/env python3
"""Generate create-pr-plus/SKILL.md from two untouched upstream sources.

  TEAM  = mavos-copilot-prompts/prompts/create-pr/prompt.md   (workflow)
  POCO  = ~/.agents/skills/pr/SKILL.md                         (PR body template)

Only Step 5 and the Body/surface parts of Step 6 of TEAM are replaced; a new
Step 5b (evidence) and an Overrides block are added. Everything else is copied
verbatim. Neither source is modified.

  build.py           regenerate SKILL.md and .sources.json
  build.py --check   exit 1 if either source changed since the last build
"""
import hashlib
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
TEAM = Path("/Users/ahmed.rezk/method/mavos/mavos-copilot-prompts/prompts/create-pr/prompt.md")
POCO = Path.home() / ".agents/skills/pr/SKILL.md"
OUT = HERE / "SKILL.md"
STAMP = HERE / ".sources.json"


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def check() -> int:
    if not STAMP.exists():
        print("create-pr-plus: never built. Run: python3 %s" % (HERE / "build.py"))
        return 1
    old = json.loads(STAMP.read_text())
    drift = [n for n, p in (("team create-pr", TEAM), ("pr skill", POCO)) if old.get(str(p)) != sha(p)]
    if drift:
        print("create-pr-plus is STALE: %s changed upstream. Run: python3 %s" % (", ".join(drift), HERE / "build.py"))
        return 1
    print("create-pr-plus: up to date")
    return 0


def split_steps(text: str):
    """-> (preamble, [(heading_line, body)], ) split on '## ' headings."""
    parts = re.split(r"(?m)^(?=## )", text)
    return parts[0], parts[1:]


def demote(md: str) -> str:
    """Push headings outside code fences down 2 levels so they nest under Step 6."""
    out, fenced = [], False
    for line in md.splitlines():
        if line.startswith("```"):
            fenced = not fenced
        elif not fenced and line.startswith("#"):
            line = "##" + line
        out.append(line)
    return "\n".join(out)


def must(cond: bool, msg: str):
    if not cond:
        sys.exit("build failed: upstream shape changed, update build.py: " + msg)


STEP5 = """## Step 5: Read the Repo's PR Template (create-pr-plus)

The body is NOT the repo template. It is the Summary / Evidence / Merge Danger body in Step 6. From the repo template (`.github/pull_request_template.md`, else `.github/PULL_REQUEST_TEMPLATE.md`) keep only two things, copied verbatim after stripping HTML comments (`<!-- ... -->`):

- **Header:** the first line if it is a `## Jira Ticket: ...` line. Replace the `MV-XXXX` placeholder with the real ticket key. Omit for `chore/` branches or if the template has no such line.
- **Checklist:** the whole `## Checklist` section, if present. Checkbox rules from Step 6 still apply.

Every other template section (Context, Changes, Additional Notes, What, Why, Testing, ...) is dropped. Do not add template sections that are not listed above. No template, or no Jira/Checklist section: use neither.

## Step 5b: Gather Evidence (create-pr-plus)

The Evidence section needs concrete proof. Collect it now, before drafting. Never fabricate; if a before or after cannot be shown cheaply, say so in the Evidence section instead of inventing it.

1. **Terminal evidence (default).** Run only the test files touching the changed code (never the whole suite). Show the exact test that failed before and passes after, as pseudocode plus the result line. For "before", prefer a throwaway `git worktree` of `origin/<target-branch>`; never stash or change the user's working tree. Remove the worktree afterwards.
2. **Screenshots (UI changes only).** Only when the diff touches UI and a local app is available (see the `mavos-local-browser-verify` and `mavos-fe-worktree-run-against-local-be` skills). You may start local dev servers for this. Capture after (and before, from the target branch, when cheap) to a temp directory. Do not open the PR page or use `gh ... --web`.
3. **Upload screenshots** so the body can embed them (GitHub has no API for this; the web uploader is the only route):
   - Use the `browser` tool with the user's relay Chrome (`app: "relay"`), in a NEW tab you open yourself, never an existing user tab.
   - Open `https://github.com/<owner>/<repo>/issues/new`. Set each captured file on the page's comment textarea file input (or drop it). GitHub uploads immediately and writes `![name](https://github.com/user-attachments/assets/...)` into the textarea.
   - Read the markdown from the textarea, then close the tab. **Never submit the issue or comment.**
   - Embed those URLs in the Evidence section of the draft, so the user approves the final body once.
   - If relay Chrome is unavailable or the upload fails: leave the draft text-only, say so, and after `gh pr create` offer to upload via the created PR's comment box and update the body with `gh pr edit` (a second mutation: re-show the body and get approval again).

"""

BODY = """**Body** (create-pr-plus). Compose in this order. Omit a part when it does not apply; do not pad.

1. **Jira header** from Step 5 (omit if none).
2. **`## Heads-up`**: only when one of the items under "Always surface" below applies. Bullets, one line each. Omit the whole heading when none apply.
3. **`## Summary`**, **`## Evidence`**, **`## Merge Danger`** exactly as the `pr` skill below defines them. Evidence comes from Step 5b. If the user passed extra context (Step 0), weave it into the section it belongs to.
4. **Checklist** from Step 5 (omit if none). Leave checkboxes unchecked unless the diff clearly demonstrates the item (test files added -> tests box). Manual testing is the user's call.

Do not invent acceptance criteria or behaviors that are not in the diff or the ticket. No AI tells ("This PR aims to...", "I have made the following changes..."), no hedging.

### The `pr` skill (verbatim upstream body template and guidance)

{poco}
"""

SURFACE_LEAD = "**Always surface these prominently** (in the `## Heads-up` block at the top of the body, before Summary, so reviewers see them first):"

OVERRIDES = """## Overrides (create-pr-plus)

This skill is generated by `build.py` from the team `create-pr` prompt and the `pr` skill; neither is modified. Where the text below contradicts those, these rules win.

0. **First action:** run `python3 {here}/build.py --check`. If it reports STALE, tell the user which source changed and continue; do not rebuild on your own.
1. **Body shape:** Jira header + Heads-up + Summary + Evidence + Merge Danger + repo Checklist (Steps 5, 5b, 6). The "fill exactly the repo template sections" rule does not apply.
2. **Browser:** "never open a browser" is relaxed ONLY for capturing and uploading evidence screenshots (Step 5b). Still forbidden: `--web`, `open`, opening the created PR in a browser.
3. **Everything else is unchanged:** pre-flight, Jira, target branch, diff, draft-then-approve, no push or PR mutation without explicit approval, `gh pr create` / `gh pr edit`.

"""


def build() -> None:
    team = TEAM.read_text()
    poco = POCO.read_text()

    # pr skill body without frontmatter
    m = re.match(r"(?s)---\n.*?\n---\n(.*)", poco)
    must(m is not None, "pr skill frontmatter")
    poco_body = demote(m.group(1).strip())

    # team: drop title + usage block, keep from '## Your Task'
    i = team.find("## Your Task")
    must(i >= 0, "'## Your Task'")
    team = team[i:]

    # relative links -> absolute
    root = TEAM.parents[2]
    team = re.sub(r"\]\(\.\./\.\./", "](%s/" % root, team)

    pre, steps = split_steps(team)
    out_steps = []
    seen5 = seen6 = False
    for s in steps:
        head = s.splitlines()[0]
        if head.startswith("## Step 5:"):
            must(not seen5, "dup step 5")
            seen5 = True
            out_steps.append(STEP5)
        elif head.startswith("## Step 6:"):
            seen6 = True
            t = s.index("**Title:**")
            b = s.index("**Body:**")
            sf = s.index("**Always surface these prominently**")
            must(t < b < sf, "Step 6 layout")
            title = s[:b]
            surface = s[sf:]
            surface = re.sub(r"(?m)^\*\*Always surface these prominently\*\*.*$", SURFACE_LEAD, surface, count=1)
            out_steps.append(title + BODY.format(poco=poco_body) + "\n" + surface)
        else:
            out_steps.append(s)
    must(seen5 and seen6, "Step 5/6 headings")

    fm = (
        "---\n"
        "name: create-pr-plus\n"
        "description: \"Use when opening or updating a PR for the current branch in a MavOS repo: team create-pr workflow (Jira, target branch, gh) with a Summary/Evidence/Merge Danger body instead of the repo template.\"\n"
        "---\n\n"
        "# create-pr-plus\n\n"
        "Generated file. Do not edit; edit `build.py` and re-run it.\n\n"
    )
    OUT.write_text(fm + OVERRIDES.format(here=HERE) + pre + "".join(out_steps))
    STAMP.write_text(json.dumps({str(TEAM): sha(TEAM), str(POCO): sha(POCO)}, indent=2) + "\n")
    print("wrote %s" % OUT)


if __name__ == "__main__":
    sys.exit(check() if "--check" in sys.argv[1:] else build())
