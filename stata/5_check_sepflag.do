* 5_check_sepflag.do (13 Dec 2026). Check of the ever-separated flag (t_sep) built in 5a.prep.do. Reads only; changes
* nothing. Takes under a minute.
* Why: samplecounts shows 2,303 ever-separated + 7,633 never-separated = 9,936 women, but only 9,845 are ever partnered.
* In 5a.prep.do the separation flag looks ahead with link_partner_2[_n+j] without "by id:", so a woman's last rows can
* pick up the next woman's separation. This counts how many women that affects, and how many are treated.
* It also counts women whose only separation is widowhood (sep uses link_partner == 4, which includes widows).
clear all
set more off
local newdatadir "C:\Users\lorraine_d\Dropbox\HILDA\CleanData"
local dofiles    "C:\Users\lorraine_d\Dropbox\HILDA\Dofiles"
do "`dofiles'\5_setup.do"
use "`newdatadir'\analysis_main", clear
capture log close chk
log using "check_sepflag.log", replace text name(chk)
sort id year
* Same rule, but the look-ahead stays within each woman
gen byte sepA = link_partner == 4
forval i = 2/$sep {
	local j = `i' - 1
	by id: replace sepA = 1 if link_partner_2[_n + `j'] == 4 & sepA == 0
}
bys id: egen t_sepA = total(sepA)
* Same again, also excluding widowhood (link_partner_2 is missing for widows)
gen byte sepB = link_partner_2 == 4
forval i = 2/$sep {
	local j = `i' - 1
	by id: replace sepB = 1 if link_partner_2[_n + `j'] == 4 & sepB == 0
}
bys id: egen t_sepB = total(sepB)
egen _w = tag(id)
gen byte evsep_now   = t_sep  > 0
gen byte evsep_byid  = t_sepA > 0
gen byte evsep_nowid = t_sepB > 0
display as result _n "Women: ever separated as now (rows) by within-woman rule (columns)"
tab evsep_now evsep_byid if _w, missing
display as result _n "... of whom ever partnered (use_p == 1):"
tab evsep_now evsep_byid if _w & use_p == 1, missing
display as result _n "... of whom treated (PV while partnered, ever-separated group as now):"
tab evsep_now evsep_byid if _w & fdv_s > 0 & fdv_s < ., missing
display as result _n "Within-woman rule, with and without widowhood:"
tab evsep_byid evsep_nowid if _w & use_p == 1, missing
log close chk
