********************************************************************************
* 23_latex.do (13 Dec 2026). LaTeX version of the paper. The master copy is paper.tex in the GitHub repository
* ldearden61/dv, edited on Overleaf. This do-file:
*  (1) writes numbers.tex (every estimate quoted in the paper) from Reports\numbers.csv into the local clone of the
*      repository, so the numbers in paper.tex update when Overleaf pulls the new file;
*  (2) builds a Word version: it fills the numbers into a copy of paper.tex and converts it with Pandoc.
* Run after 5_final.do (which writes numbers.csv). Then commit and push numbers.tex with GitHub Desktop, and pull on
* Overleaf (Menu > GitHub > Pull GitHub changes into Overleaf). Never put HILDA data in the repository.
********************************************************************************
local reports "C:\Users\lorraine_d\Dropbox\HILDA\Reports"
* Local clone of the dv repository: the first of these folders that contains paper.tex is used.
local repo ""
foreach d in "C:\Users\lorraine_d\Dropbox\HILDA\dv" "C:\Users\lorraine_d\Documents\GitHub\dv" "C:\Users\lorraine_d\OneDrive - University College London\Documents\GitHub\dv" "C:\Users\lorraine_d\OneDrive\Documents\GitHub\dv" {
	if "`repo'" == "" {
		capture confirm file "`d'\paper.tex"
		if !_rc local repo "`d'"
	}
}
local paper   "C:\Users\lorraine_d\Dropbox\HILDA\Paper"
local pandoc  "C:\Program Files\Pandoc\pandoc.exe"
local out     "PV_paper_latex.docx"
local outc    "PV_paper_latex_clean.docx"

if "`repo'" == "" {
	display as error "Cannot find the dv repository: clone it with GitHub Desktop, then add its folder to the list at the top of this file."
	exit 601
}
display as result "Using the repository in `repo'"
capture log close latexbuild
log using "`paper'\latex_build.log", replace text name(latexbuild)

* ---- (1) numbers.tex
import delimited using "`reports'\numbers.csv", varnames(1) stringcols(_all) encoding("utf-8") bindquote(strict) clear
gen pfmt = ""
replace pfmt = "< 0.001" if real(p) < 0.001 & sefmt != "" & sefmt != "."
replace pfmt = "= " + strofreal(real(p), "%5.3f") if real(p) >= 0.001 & real(p) < . & sefmt != "" & sefmt != "."
keep key formatted est sefmt pfmt
* Numbers that are not in numbers.csv (event studies, imputation, partnership-dated, Tables 1-2, Wald, sample counts)
capture confirm file "`reports'\numbers_extra.csv"
if !_rc {
	tempfile main
	save `main'
	import delimited using "`reports'\numbers_extra.csv", varnames(1) stringcols(_all) encoding("utf-8") bindquote(strict) clear
	rename p pfmt
	keep key formatted est sefmt pfmt
	append using `main'
	duplicates drop key, force
}
else display as error "Reports\numbers_extra.csv not found: the event-study, imputation and descriptive numbers will show as ??key."
foreach v in formatted est sefmt pfmt {
	replace `v' = "" if `v' == "."
	replace `v' = usubinstr(`v', "%", "\%", .)
	replace `v' = usubinstr(`v', "&", "\&", .)
}
replace est = formatted if est == ""
gen abs = est
replace abs = usubstr(abs, 2, .) if inlist(usubstr(abs, 1, 1), "−", "-")

capture mata: mata drop writenums()
capture mata: mata drop filltex()
capture mata: mata drop stripcmd()
mata:
void writenums(string scalar fn)
{
	string colvector k, f, e, s, a, p
	real scalar fh, i
	k = st_sdata(., "key"); f = st_sdata(., "formatted"); e = st_sdata(., "est")
	s = st_sdata(., "sefmt"); a = st_sdata(., "abs"); p = st_sdata(., "pfmt")
	_unlink(fn)
	fh = fopen(fn, "w")
	fput(fh, "% numbers.tex: written by Stata (Dofiles\23_latex.do) from Reports\numbers.csv and numbers_extra.csv. Do not edit by hand.")
	for (i = 1; i <= rows(k); i++) {
		fput(fh, "\setval{" + k[i] + "}{" + f[i] + "}")
		fput(fh, "\setval{" + k[i] + ":est}{" + e[i] + "}")
		fput(fh, "\setval{" + k[i] + ":se}{" + s[i] + "}")
		fput(fh, "\setval{" + k[i] + ":abs}{" + a[i] + "}")
		fput(fh, "\setval{" + k[i] + ":p}{" + p[i] + "}")
	}
	fclose(fh)
}

// remove every \cmd{...} with its (brace-balanced) argument
string scalar stripcmd(string scalar t, string scalar cmd)
{
	real scalar j, k, d, L
	while ((j = strpos(t, cmd + "{")) > 0) {
		d = 0
		L = strlen(t)
		for (k = j + strlen(cmd); k <= L; k++) {
			if (substr(t, k, 1) == "{") d++
			else if (substr(t, k, 1) == "}") {
				d--
				if (d == 0) break
			}
		}
		t = substr(t, 1, j - 1) + substr(t, k + 1, .)
		// no stray space before punctuation that followed the note
		if (j > 1 & substr(t, j - 1, 1) == " " & substr(t, j, 1) != "") {
			if (strpos(".,;:)", substr(t, j, 1)) > 0) t = substr(t, 1, j - 2) + substr(t, j, .)
		}
	}
	return(t)
}

void filltex(string scalar texin, string scalar texout, string scalar repo, real scalar clean)
{
	string colvector k, f, e, s, a, p, L
	string scalar t, full, nm, fb, rep, rest
	real scalar fh, i, n, left, pos, q1, q2, j, j2
	k = st_sdata(., "key"); f = st_sdata(., "formatted"); e = st_sdata(., "est")
	s = st_sdata(., "sefmt"); a = st_sdata(., "abs"); p = st_sdata(., "pfmt")
	L = cat(texin)
	t = invtokens(L', char(10))
	for (i = 1; i <= rows(k); i++) {
		t = subinstr(t, "\val{" + k[i] + "}", f[i])
		t = subinstr(t, "\val{" + k[i] + ":est}", e[i])
		t = subinstr(t, "\val{" + k[i] + ":se}", s[i])
		t = subinstr(t, "\val{" + k[i] + ":abs}", a[i])
		t = subinstr(t, "\val{" + k[i] + ":p}", p[i])
		t = subinstr(t, "\sdv{" + k[i] + "}", "(" + f[i] + ")")
	}
	// drop any \sdv{} whose key was not produced
	while ((j = strpos(t, "\sdv{")) > 0) {
		j2 = strpos(substr(t, j, .), "}")
		t = substr(t, 1, j - 1) + substr(t, j + j2, .)
	}
	t = subinstr(t, "\input{numbers.tex}", "")
	// Word: number equations by hand, since pandoc ignores \label and \ref
	n = 0
	while ((j = strpos(t, "\begin{equation}\label{")) > 0) {
		n++
		rest = substr(t, j + 23, .)
		j2 = strpos(rest, "}")
		nm = substr(rest, 1, j2 - 1)
		rest = substr(rest, j2 + 1, .)
		pos = strpos(rest, "\end{equation}")
		t = substr(t, 1, j - 1) + "\[" + substr(rest, 1, pos - 1) + " \qquad (" + strofreal(n) + ")\]" + substr(rest, pos + 14, .)
		t = subinstr(t, "\ref{" + nm + "}", strofreal(n))
	}
	t = subinstr(t, "\begin{keeptable}", "")
	t = subinstr(t, "\end{keeptable}", "")
	// event-study figures: \esfig{name}{fallback} -> the new figure if it exists, else the older image
	while ((pos = strpos(t, "\esfig{")) > 0) {
		rest = substr(t, pos + 7, .)
		q1 = strpos(rest, "}{")
		nm = substr(rest, 1, q1 - 1)
		rest = substr(rest, q1 + 2, .)
		q2 = strpos(rest, "}")
		fb = substr(rest, 1, q2 - 1)
		full = "\esfig{" + nm + "}{" + fb + "}"
		if (fileexists(repo + "/figures/" + nm + ".png")) rep = "\includegraphics[width=6.2in]{figures/" + nm + ".png}"
		else rep = "\includegraphics[width=6.2in,height=3.72in]{" + fb + "}"
		t = subinstr(t, full, rep)
	}
	// clean version for circulation: drop drafting notes; otherwise show them in italics
	if (clean) t = stripcmd(t, "\drafting")
	else t = subinstr(t, "\drafting{", "\emph{")
	// references: pandoc --citeproc puts the list where the refs anchor is
	t = subinstr(t, "\bibliography{refs}", "\hypertarget{refs}{}")
	for (n = 1; n <= 9; n++) t = subinstr(t, "{@{}L" + "Y"*n + "@{}}", "{@{}l" + "c"*n + "@{}}")
	left = (strlen(t) - strlen(subinstr(t, "\val{", ""))) / 5 - 2
	if (left > 0) printf("{err}%f numbers in paper.tex have no value in numbers.csv (they will show as \val{...}).\n", left)
	_unlink(texout)
	fh = fopen(texout, "w")
	fwrite(fh, t)
	fclose(fh)
}
end

mata: writenums("`repo'\numbers.tex")
display as result "Written: `repo'\numbers.tex (" _N " estimates)"

* ---- (2) Word version via Pandoc
capture mkdir "`repo'\build"
mata: filltex("`repo'\paper.tex", "`repo'\build\paper_filled.tex", "`repo'", 0)
mata: filltex("`repo'\paper.tex", "`repo'\build\paper_filled_clean.tex", "`repo'", 1)
tempname bf
file open `bf' using "`paper'\build_latex_word.bat", write replace
file write `bf' `"cd /d "`repo'""' _n
local citeopt ""
capture confirm file "`repo'\refs.bib"
if !_rc local citeopt "--citeproc --bibliography=refs.bib"
capture confirm file "`repo'\word\tables.lua"
if !_rc local citeopt "`citeopt' --lua-filter=word\tables.lua"
file write `bf' `""`pandoc'" build\paper_filled.tex -o "`paper'\\`out'" --reference-doc=word\reference.docx --resource-path=. `citeopt'"' _n
file write `bf' `""`pandoc'" build\paper_filled_clean.tex -o "`paper'\\`outc'" --reference-doc=word\reference.docx --resource-path=. `citeopt'"' _n
file close `bf'
shell "`paper'\build_latex_word.bat"
capture confirm file "`paper'\\`out'"
if _rc display as error "Pandoc did not write `out': run build_latex_word.bat in a Command Prompt to see the message."
else  display as result "Written: `paper'\\`out'"
capture confirm file "`paper'\\`outc'"
if _rc display as error "Pandoc did not write `outc'."
else  display as result "Written: `paper'\\`outc' (no drafting notes)"
log close latexbuild
