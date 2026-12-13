# The Labour Market Consequences of Intimate Partner Violence

Chapman, Dearden and Taylor. Master copy of the paper, edited on Overleaf.

## Files

| File | What it is |
|---|---|
| `paper.tex` | The paper. Edit this (on Overleaf). |
| `numbers.tex` | Every estimate quoted in the paper, written by Stata. **Do not edit by hand.** |
| `media/` | Figures. |
| `word/reference.docx` | Word style template for the Word version. |
| `stata/23_latex.do` | Copy of the do-file that writes `numbers.tex` and the Word version (the live copy is in `Dofiles`). |
| `tools/` | One-off scripts used to convert the Markdown draft to LaTeX. |

## How numbers work

In `paper.tex` every estimate is written as `\val{key}`, for example `\val{s01_ftemp}` gives the full-time estimate with stars and SE, `\val{s01_ftemp:abs}` its absolute value, `\val{s01_ftemp:se}` the SE. Keys are those in `Reports\numbers.csv`. A key with no value shows as orange `??key`.

Drafting notes are `\drafting{...}` and print in orange. To hide them all, swap the two `\drafting` lines near the top of `paper.tex`.

## Never commit data

The `.gitignore` blocks `.dta`, `.csv`, `.log` and `.xlsx` files. Only the paper, figures and `numbers.tex` belong here.

## Day to day

1. Edit `paper.tex` on Overleaf.
2. After a Stata re-run (`5_final.do`), run `Dofiles\23_latex.do`: it rewrites `numbers.tex` in the local clone and builds `Paper\PV_paper_latex.docx`.
3. In GitHub Desktop: pull first (to get the Overleaf edits), then commit and push `numbers.tex`.
4. On Overleaf: Menu > GitHub > Pull GitHub changes into Overleaf.
