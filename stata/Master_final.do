********************************************************************************
* Master_final.do (13 Dec 2026). Runs the whole analysis and builds the paper, start to finish, with no other steps.
* Start it in one Stata window and leave it: it launches the slow parts in separate batch Stata sessions, waits for
* them, then merges the results and writes numbers.tex, the figures and the Word version of the paper.
* About 8-10 hours. Progress is shown in this window; each part's log is in Reports (part1.log, part11a.log, ...).
* Afterwards: in GitHub Desktop commit numbers.tex and the figures folder and push, then on Overleaf
* Menu > GitHub > Pull GitHub changes into Overleaf.
*
* Order:
*  0. delete results from earlier runs, so nothing stale is used
*  1. 5a.prep.do                       analysis data set (CleanData\analysis_main.dta), about 30 minutes
*  2. at the same time, in batch:      5_part1-4 (main estimates, robustness, partnership-dated design),
*                                      5_part11a_es (event studies), 5_part11b_imp (imputation),
*                                      5_part11c_figures (event-study figures)
*  3. at the same time, in batch:      5_part9, 9b, 9c, 9d (heterogeneity with matched controls)
*  4. 5_final.do                       merges, Wald step, Tables 1-2, numbers.csv and numbers_extra.csv
*  5. 23_latex.do                      numbers.tex and the Word version
********************************************************************************
clear all
set more off
set maxvar 10000
global root "C:\Users\lorraine_d\Dropbox\HILDA"
global code "$root\Dofiles"
cd "$root\Reports"
global statexe "`c(sysdir_stata)'StataMP-64.exe"   // change to StataSE-64.exe if that is your Stata
capture confirm file "$statexe"
if _rc {
	display as error "Cannot find $statexe: edit the global statexe line near the top of Master_final.do."
	exit 601
}


* 0. remove earlier results
forval k = 1/13 {
	capture erase sepchecks_results_P`k'.dta
}
foreach f in es_results imp_results cohab_results_C sepchecks_results wald_dv wald_nd pshares samplecounts {
	capture erase `f'.dta
}

* 1. analysis data
do "$code\5a.prep.do"
cd "$root\Reports"

capture program drop launchwait
program define launchwait
	* launch each do-file in its own batch session, then wait until all have written done_<name>.txt
	foreach f of local 0 {
		capture erase "done_`f'.txt"
		winexec "$statexe" /e do "$code\_runmark.do" `f'
		display as result "Launched `f'  (`c(current_time)')"
		sleep 5000
	}
	local todo "`0'"
	while "`todo'" != "" {
		sleep 120000
		local left ""
		foreach f of local todo {
			capture confirm file "done_`f'.txt"
			if _rc local left "`left' `f'"
			else display as result "Finished `f'  (`c(current_time)')"
		}
		local todo = strtrim("`left'")
	}
end

* 2. main parts, event studies, imputation and figures
launchwait 5_part1 5_part2 5_part3 5_part4 5_part11a_es 5_part11b_imp 5_part11c_figures

* 3. heterogeneity
launchwait 5_part9_kids_matched 5_part9b_educ_age_matched 5_part9c_kids_lf 5_part9d_age2

* 4-5. merge, numbers and paper
do "$code\5_final.do"
do "$code\23_latex.do"
display as result _n "All done (`c(current_date)' `c(current_time)'). Return codes of the batch parts are in Reports\done_*.txt."
