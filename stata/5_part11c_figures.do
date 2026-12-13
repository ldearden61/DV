* 5_part11c_figures.do (13 Dec 2026). Event-study figures for the paper, written straight into the repository.
* Wild bootstrap at estimation (csdid ..., wboot(reps(999)) agg(event)), Mammen weights, uniform confidence bands,
* as in 5_part10b_wboot.do. For each outcome the ever- and never-separated panels are combined side by side and saved
* as <repository>\figures\es_<outcome>.png, which paper.tex includes. Commit the figures folder with GitHub Desktop.
* About 2 hours. Can run at the same time as 5_part11a_es.do and 5_part11b_imp.do.
clear all
set more off
set maxvar 10000
local newdatadir  "C:\Users\lorraine_d\Dropbox\HILDA\CleanData"
local dofiles     "C:\Users\lorraine_d\Dropbox\HILDA\Dofiles"
* Local clone of the dv repository (same list as 23_latex.do)
local repo ""
foreach d in "C:\Users\lorraine_d\Dropbox\HILDA\dv" "C:\Users\lorraine_d\Documents\GitHub\dv" "C:\Users\lorraine_d\OneDrive - University College London\Documents\GitHub\dv" "C:\Users\lorraine_d\OneDrive\Documents\GitHub\dv" {
	if "`repo'" == "" {
		capture confirm file "`d'\paper.tex"
		if !_rc local repo "`d'"
	}
}
if "`repo'" == "" {
	display as error "Cannot find the dv repository: add its folder to the list at the top of this file."
	exit 601
}
capture mkdir "`repo'\figures"
do "`dofiles'\5_setup.do"
use "`newdatadir'\analysis_main", clear
capture log close p11c
log using "part11c.log", replace text name(p11c)
local t_sep   "Ever separated"
local t_nosep "Never separated"
foreach X in ftemp nilf hrs r_wage r_hifdip_eq r_hifefp_eq r_bnfapt ghmh {
	local ok = 1
	foreach grp in sep nosep {
		display as result _n "=== Wild bootstrap event study: `X' `grp'"
		capture noisily csdid `X' $covs_main, ivar(id) time(year) gvar(g_`grp') long2 wboot(reps(999)) rseed(20261213) agg(event)
		if _rc {
			local ok = 0
			continue
		}
		capture noisily csdid_plot, name(esw_`grp', replace) title("`t_`grp''") ///
			xline(-.5, lpattern(solid) lcolor(pink)) ytitle("Estimated effect") xtitle("Years since PV")
		if _rc local ok = 0
	}
	if `ok' {
		graph combine esw_sep esw_nosep, rows(1) ycommon xsize(10) ysize(5) graphregion(color(white)) name(es_`X', replace)
		capture mkdir "`repo'\figures"
		graph export "`repo'\figures\es_`X'.png", width(2400) replace
		display as result "Written: `repo'\figures\es_`X'.png"
	}
}
log close p11c
