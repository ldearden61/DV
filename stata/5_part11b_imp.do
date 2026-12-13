* 5_part11b_imp.do (13 Dec 2026). Imputation estimator (Borusyak, Jaravel and Spiess 2024) for Table 4, saved as results.
* Same estimates as STEP 11 of 5_part4.do, but every coefficient (tau0..tau4, pre1..pre4) is posted to
* Reports\imp_results.dta: group, outcome, term, b, se, p. 7b_numbers_extra.do turns it into numbers for the paper.
* About 1-2 hours. Can run at the same time as 5_part11a_es.do and 5_part11c_figures.do.
clear all
set more off
set maxvar 10000
local newdatadir  "C:\Users\lorraine_d\Dropbox\HILDA\CleanData"
local dofiles     "C:\Users\lorraine_d\Dropbox\HILDA\Dofiles"
do "`dofiles'\5_setup.do"
use "`newdatadir'\analysis_main", clear
capture log close p11b
log using "part11b.log", replace text name(p11b)
capture which did_imputation
if _rc ssc install did_imputation
capture postclose impres
postfile impres str5 grp str20 outcome str10 term double(b se p) using imp_results_tmp, replace
foreach grp in sep nosep {
	capture drop Ei_`grp'
	gen Ei_`grp' = g_`grp' if g_`grp' > 0
	foreach X in ftemp nilf hrs r_wage r_hifdip_eq r_bnfapt ghmh {
		display as result _n "=== IMPUTATION: `X' (`grp') ==="
		capture noisily did_imputation `X' id year Ei_`grp' if g_`grp' < ., ///
			fe(id year) controls(age age_2) horizons(0/4) pretrends(4) autosample minn(0) maxit(1000) tol(0.00001)
		if _rc continue
		local names : colnames e(b)
		foreach t of local names {
			if !regexm("`t'", "^(tau|pre)[0-9]+$") continue
			local b = _b[`t']
			local s = _se[`t']
			post impres ("`grp'") ("`X'") ("`t'") (`b') (`s') (2 * normal(-abs(`b' / `s')))
		}
	}
}
postclose impres
use imp_results_tmp, clear
save imp_results, replace
erase imp_results_tmp.dta
list, noobs sepby(grp outcome)
log close p11b
