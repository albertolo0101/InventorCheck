# InventorCheck

A shared toolbox of **iLogic rules for grading Autodesk Inventor homework**.

Each tool is a single self-contained `.iLogicVb` file. You install it once as an
*external rule*, then run it on a student file (or a folder of them) and get a
report — no add-in to install, nothing to compile, nothing to license.

The repo is meant to grow: professors and auxiliary professors add the checks
they find themselves doing by hand. See [Adding a tool](#adding-a-tool).

---

## Tools

| Rule | Runs on | What it answers |
|---|---|---|
| [`Check_Fully_Constrained`](rules/Check_Fully_Constrained.iLogicVb) | `.ipt` `.iam` | Which sketches are not fully constrained? |
| [`Check_Sketch_Constraints`](rules/Check_Sketch_Constraints.iLogicVb) | `.ipt` | Same question, minimal version — good starting point for writing your own |
| [`Compare_Documents`](rules/Compare_Documents.iLogicVb) | `.ipt` `.iam` | Which submissions in this batch look like copies of each other? |

---

### Check_Fully_Constrained

The one to use for day-to-day grading. Walks every sketch in the document and
lists the ones that are not fully constrained.

- Handles **parts and assemblies**, **2D and 3D** sketches.
- **Skips empty sketches** (nothing to constrain) and reports how many it skipped.
- Says *why* each sketch failed: under-constrained, over-constrained, and how
  many entities are still free (`3 of 11 entities still free`).
- Offers to **select the offending sketches in the model browser**, so the
  student can be shown the problem directly.
- Falls back to entity-level status when Inventor will not report a status for
  the sketch itself, instead of silently passing it.

Options at the top of the file:

| Option | Default | Effect |
|---|---|---|
| `CHECK_3D_SKETCHES` | `True` | Also evaluate 3D sketches |
| `CHECK_REFERENCED_DOCS` | `False` | On an assembly, also dive into every part and sub-assembly (Content Center parts are skipped) |
| `OFFER_SELECTION` | `True` | Offer to select the offenders in the browser |
| `MAX_LINES` | `40` | Cap on how many sketches are listed in the dialog |

> Turn `CHECK_REFERENCED_DOCS` on to grade a whole assembly submission in one
> pass. It opens every referenced document, so it is slower.

### Check_Sketch_Constraints

Deliberately minimal: parts only, 2D sketches only, no options, ~90 lines of
straight-line code. It counts every sketch, empty ones included, so it is
stricter (and noisier) than the full version.

Keep it as the **teaching example** — it is the shortest complete iLogic rule in
the repo and the easiest one to read before writing your own. For actual grading
prefer `Check_Fully_Constrained`.

### Compare_Documents

Plagiarism triage for a batch of submissions. Pick two or more `.ipt` / `.iam`
files in the dialog; each one is opened invisibly, fingerprinted, and closed
again without saving. Files you already have open are read in place and left
alone.

It then scores every **pair** from 0 to 100 and writes an HTML report to your
temp folder, opening it automatically.

What goes into the score:

| Evidence | Points | Notes |
|---|---:|---|
| Same **internal document ID** | 100 | The GUID Inventor stamps at creation. Survives copy, rename and Save As. Not a coincidence. |
| Same **creation timestamp** | 55 | Same origin file — but a class-wide starter file or template does this too |
| Same Author / Designer | 12 / 10 | |
| Same **feature type sequence** | 15 | Two people rarely reach the same part through the same order of feature kinds |
| Same **parameter values** | 10 | |
| Matching **sketch fingerprints** | up to 35 | Proportional to the share of sketches that match; name- and order-independent |
| Same Company / Part Number | 3 / 3 | |
| Same volume | 8 | Expected when everyone models the same part — weak on its own |

Rows are shaded **red at 80+** and **amber at 45+**. The report also lists every
sketch fingerprint that appears in more than one document, and closes with a
"how to read this" note.

Options at the top of the file: `DIGITS` (rounding for lengths and dimensions),
`OPEN_REPORT`, `MIN_SCORE` (hide pairs below this score).

> **Read the score as a reason to look, never as a verdict.** Identical volume,
> dimensions and sketch fingerprints are exactly what you expect when the whole
> class models the same part from the same drawing. They only become evidence
> when they line up with metadata matches, or when the fingerprints cover things
> the assignment never dictated — the same stray unconstrained line, the same odd
> construction geometry. Confirm the starter file and template you handed out
> before drawing any conclusion.

---

## Installing

Once per machine. Inventor calls these **external rules**.

1. Clone or download this repo somewhere permanent, e.g. `D:\InventorCheck`.
2. In Inventor: **Manage** tab → **iLogic** panel → **iLogic Browser**.
3. In the iLogic Browser, open the **External Rules** tab.
4. Right-click in the empty area → **Add External Rule Directory** (or *Options*
   → *Rule Directory*) and point it at the `rules` folder of your clone.
5. Every `.iLogicVb` file in there now shows up in the External Rules tab.

To run a tool: open a student file, then **double-click the rule** in the
External Rules tab. `Compare_Documents` does not need a document open — it asks
you for the files.

Pull the repo occasionally to pick up new tools; no reinstall needed, the
directory is already registered.

**Requirements:** Autodesk Inventor 2020 or newer (any edition with iLogic —
that is all of them). Nothing else.

---

## Adding a tool

The point of this repo is that it grows. If you catch yourself checking
something by hand for the third time, it belongs here.

1. Copy [`rules/_Template.iLogicVb`](rules/_Template.iLogicVb) to
   `rules/Your_Rule_Name.iLogicVb`.
2. Fill in the header block: what it checks, which document types, who wrote it,
   when.
3. Put every tweakable value in the `OPTIONS` block at the top, with a comment.
   Someone else will want different thresholds than you.
4. Add a row to the table in [Tools](#tools) and a short section describing it.
5. Commit on a branch and open a pull request so someone can try it on their own
   files before it reaches everybody.

Conventions worth keeping:

- **One file, no dependencies.** A tool must run after being copied into a
  folder, with nothing else present.
- **Never modify or save the student's document.** These are read-only checks.
  If a tool must open files, it closes them without saving — see
  `FindOpenDoc` in `Compare_Documents` for how to avoid touching documents the
  user already has open.
- **Wrap Inventor API calls in `Try` / `Catch`.** One malformed submission must
  not abort a run over a whole class.
- **Report what was checked, not only what failed.** "0 problems in 14 sketches"
  and "0 problems in 0 sketches" must not look the same.
- **Cap the output.** A dialog with 300 lines helps nobody; list the first N and
  say how many more there are.
- **File names are the rule names Inventor shows.** Use `Underscores_Like_This`,
  no spaces.

## Repo layout

```
InventorCheck/
├── README.md
├── .gitignore                 # keeps student files and generated reports out
└── rules/
    ├── _Template.iLogicVb     # starting point for a new tool
    ├── Check_Fully_Constrained.iLogicVb
    ├── Check_Sketch_Constraints.iLogicVb
    └── Compare_Documents.iLogicVb
```

Student files (`.ipt`, `.iam`, `.idw`, …) and generated reports are
git-ignored on purpose — **do not commit student work to this repo.**
