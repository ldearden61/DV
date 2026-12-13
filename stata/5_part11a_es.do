* 5_part11a_es.do (13 Dec 2026). Event studies for the paper, saved as results (no log reading needed).
* Same estimates as 5_part10_pretrends.do (csdid, long2, estat event over e = -5..4), but every coefficient is posted
* to Reports\es_results.dta: group, outcome, term (Tm5..Tm2, Tp0..Tp4, Pre_avg, Post_avg), b, se, p, and the p-value of
* the joint test of the four leads. 7b_numbers_extra.do turns it into numbers for the paper. About 2 hours.
* Can run at the same time as 5_part11b_imp.do and 5_part11c_figures.do (separate Stata windows).
clear all
set more off
set maxvar 10000
local newdatadir  "C:\Users\lorraine_d\Dropbox\HILDA\CleanData"
local dofiles     "C:\Users\lorraine_d\Dropbox\HILDA\Dofiles"
do "`dofiles'\5_setup.do"
use "`newdatadir'\analysis_main", clear
capture log close p11a
log using "part11a.log", replace text name(p11a)
capture postclose esres
postfile esres str5 grp str20 outcome str10 term double(b se p pj) using es_results_tmp, replace
foreach grp in sep nosep {
	foreach X in ftemp nilf hrs r_wage r_hifdip_eq r_hifefp_eq r_bnfapt ghmh mhi5_poor {
		display as result _n "=== Event study: `X' `grp'"
		capture noisily csdid `X' $covs_main, ivar(id) time(year) gvar(g_`grp') long2
		if _rc continue
		capture noisily estat event, window(-5 4) estore(_ev)
		if _rc continue
		estimates restore _ev
		local pj = .
		capture noisily test Tm5 Tm4 Tm3 Tm2
		if !_rc local pj = r(p)
		local names : colnames e(b)
		foreach t of local names {
			local b = _b[`t']
			local s = _se[`t']
			post esres ("`grp'") ("`X'") ("`t'") (`b') (`s') (2 * normal(-abs(`b' / `s'))) (`pj')
		}
	}
}
postclose esres
use es_results_tmp, clear
save es_results, replace
erase es_results_tmp.dta
list, noobs sepby(grp outcome)
log close p11a
