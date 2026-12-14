* 7b_numbers_extra.do (13 Dec 2026). Writes Reports\numbers_extra.csv: every number in paper.tex that is not in
* numbers.csv, computed in Stata from saved results and the analysis data (no log files are read).
*   es_*   event studies          from es_results.dta      (5_part11a_es.do)
*   imp_*  imputation estimator   from imp_results.dta     (5_part11b_imp.do)
*   ch_*   partnership-dated      from cohab_results_C.dta (5_part3.do); sample counts recomputed here
*   t1_*, t2_*  Tables 1 and 2    computed here (weighted, as in 6.paper_tables_v2.do)
*   wald_*, sc_*, tm_*, pct_*, ... from wald_dv.dta, samplecounts.dta, sepchecks_results.dta and the analysis data
* Run at the end of 5_final.do (it is called there), or on its own after 5_final.do. Only reads results and data.
* If a results file is missing (for example es_results.dta before 5_part11a_es.do has been run), the numbers it
* would give keep their previous values from the existing numbers_extra.csv, and a message says so.
set more off
local newdatadir "C:\Users\lorraine_d\Dropbox\HILDA\CleanData"
local dofiles    "C:\Users\lorraine_d\Dropbox\HILDA\Dofiles"
cd "C:\Users\lorraine_d\Dropbox\HILDA\Reports"
if "$childvar" == "" do "`dofiles'\5_setup.do"

* ---------------- helpers ----------------
capture program drop nxfmt
program define nxfmt, rclass
	* format number x as type: pp (x100, 1 dp), money (0 dp, commas), two (2 dp), one (1 dp), int (commas), p2, p3
	args x type
	if "`type'" == "pp"    local s = string(100 * `x', "%12.1f")
	if "`type'" == "money" local s = string(round(`x'), "%15.0fc")
	if "`type'" == "two"   local s = string(`x', "%12.2f")
	if "`type'" == "one"   local s = string(`x', "%12.1f")
	if "`type'" == "three" local s = string(`x', "%12.3f")
	if "`type'" == "int"   local s = string(round(`x'), "%15.0fc")
	if "`type'" == "pct0"  local s = string(`x', "%12.0f")
	local s = strtrim("`s'")
	if inlist("`s'", "-0.0", "-0.00", "-0", "-0.000") local s = substr("`s'", 2, .)
	if substr("`s'", 1, 1) == "-" local s = "−" + substr("`s'", 2, .)
	return local s "`s'"
end
capture program drop nxtype
program define nxtype, rclass
	args o
	local t "one"
	if inlist("`o'", "ftemp", "nilf", "emp", "ptemp", "unemp", "mhi5_poor", "parpay", "childsupp", "rent") local t "pp"
	if substr("`o'", 1, 2) == "r_" local t "money"
	if inlist("`o'", "hrs", "hours", "losat") local t "two"
	return local t "`t'"
end
capture program drop nxadd
program define nxadd
	* estimate with SE: key b se outcome [p]
	args key b se o p
	if "`p'" == "" local p = 2 * normal(-abs(`b' / `se'))
	nxtype `o'
	local t "`r(t)'"
	nxfmt `b' `t'
	local e "`r(s)'"
	nxfmt `se' `t'
	local s "`r(s)'"
	local st = cond(`p' < 0.01, "***", cond(`p' < 0.05, "**", cond(`p' < 0.10, "*", "")))
	local pf = cond(`p' < 0.001, "< 0.001", "= " + string(`p', "%5.3f"))
	post nx ("`key'") ("`e'`st' (`s')") ("`e'") ("`s'") ("`pf'")
end
capture program drop nxtxt
program define nxtxt
	args key val
	post nx ("`key'") ("`val'") ("`val'") ("") ("")
end
capture program drop nxp2
program define nxp2
	* p-value of a joint test: key (bare, 2 dp) and key + "eq" ("= 0.03" or "< 0.01")
	args key p
	if `p' < 0.005 {
		nxtxt `key' "< 0.01"
		nxtxt `key'eq "< 0.01"
	}
	else {
		nxtxt `key' `=string(`p', "%4.2f")'
		nxtxt `key'eq "= `=string(`p', "%4.2f")'"
	}
end

tempfile nxout
capture postclose nx
postfile nx str60 key str80 formatted str40 est str20 sefmt str12 p using `nxout', replace

* ---------------- A. event studies ----------------
capture confirm file es_results.dta
if _rc display as error "es_results.dta not found (run 5_part11a_es.do): event-study numbers keep their previous values."
else {
	use es_results, clear
	gen str10 nm = lower(term)
	replace nm = "pre"  if term == "Pre_avg"
	replace nm = "post" if term == "Post_avg"
	replace nm = subinstr(subinstr(nm, "tm", "m", 1), "tp", "p", 1)
	gen str1 g = cond(grp == "sep", "s", "n")
	forvalues i = 1/`=_N' {
		nxadd es_`=g[`i']'_`=outcome[`i']'_`=nm[`i']' `=b[`i']' `=se[`i']' `=outcome[`i']' `=p[`i']'
	}
	bys grp outcome: keep if _n == 1
	forvalues i = 1/`=_N' {
		if pj[`i'] < . nxp2 es_`=g[`i']'_`=outcome[`i']'_pj `=pj[`i']'
	}
}

* ---------------- B. imputation ----------------
capture confirm file imp_results.dta
if _rc display as error "imp_results.dta not found (run 5_part11b_imp.do): imputation numbers keep their previous values."
else {
	use imp_results, clear
	gen str1 g = cond(grp == "sep", "s", "n")
	forvalues i = 1/`=_N' {
		nxadd imp_`=g[`i']'_`=outcome[`i']'_`=term[`i']' `=b[`i']' `=se[`i']' `=outcome[`i']' `=p[`i']'
	}
	gen byte ispre = substr(term, 1, 3) == "pre"
	gen byte is14  = inlist(term, "tau1", "tau2", "tau3", "tau4")
	foreach g in s n {
		quietly count if g == "`g'" & ispre
		nxtxt imp_`g'_npre `r(N)'
		quietly count if g == "`g'" & ispre & p < 0.05
		nxtxt imp_`g'_nsigpre `r(N)'
		nxtxt imp_`g'_nsigpre_txt `=cond(r(N) == 0, "None", string(r(N)))'
	}
	levelsof grp, local(grps)
	foreach gr of local grps {
		local g = cond("`gr'" == "sep", "s", "n")
		levelsof outcome if grp == "`gr'", local(outs)
		foreach o of local outs {
			nxtype `o'
			local t "`r(t)'"
			quietly summarize p if grp == "`gr'" & outcome == "`o'" & ispre
			nxtxt imp_`g'_`o'_minp `=string(r(min), "%4.2f")'
			quietly summarize b if grp == "`gr'" & outcome == "`o'" & !ispre
			nxfmt `r(min)' `t'
			nxtxt imp_`g'_`o'_min "`r(s)'"
			quietly summarize b if grp == "`gr'" & outcome == "`o'" & !ispre
			nxfmt `r(max)' `t'
			nxtxt imp_`g'_`o'_max "`r(s)'"
			quietly summarize b if grp == "`gr'" & outcome == "`o'" & is14
			nxfmt `r(min)' `t'
			nxtxt imp_`g'_`o'_min14 "`r(s)'"
			quietly summarize b if grp == "`gr'" & outcome == "`o'" & is14
			nxfmt `r(max)' `t'
			nxtxt imp_`g'_`o'_max14 "`r(s)'"
			if "`g'" == "s" & "`o'" == "ghmh" {
				quietly summarize b if grp == "`gr'" & outcome == "`o'" & term == "tau0"
				local imp_ghmh_tau0 = r(mean)
			}
		}
	}
}

* ---------------- C. partnership-dated ----------------
capture confirm file cohab_results_C.dta
if _rc display as error "cohab_results_C.dta not found: partnership-dated numbers keep their previous values."
else {
	use cohab_results_C, clear
	forvalues i = 1/`=_N' {
		local v = version[`i']
		local o = outcome[`i']
		local e = e[`i']
		if `e' == -1 continue
		if `e' == -98 {
			nxp2 ch_`v'_`o'_pj `=b[`i']'
			continue
		}
		local nm = cond(`e' == 99, "post", cond(`e' == -99, "pre", cond(`e' < 0, "m" + string(-`e'), "p" + string(`e'))))
		if se[`i'] > 0 & se[`i'] < . nxadd ch_`v'_`o'_`nm' `=b[`i']' `=se[`i']' `o'
	}
	levelsof version, local(vers)
	foreach v of local vers {
		levelsof outcome if version == "`v'", local(outs)
		foreach o of local outs {
			nxtype `o'
			local t "`r(t)'"
			quietly summarize b if version == "`v'" & outcome == "`o'" & inrange(e, 1, 4)
			if r(N) > 0 {
				nxfmt `r(min)' `t'
				nxtxt ch_`v'_`o'_min14 "`r(s)'"
				quietly summarize b if version == "`v'" & outcome == "`o'" & inrange(e, 1, 4)
				nxfmt `r(max)' `t'
				nxtxt ch_`v'_`o'_max14 "`r(s)'"
			}
			quietly summarize b if version == "`v'" & outcome == "`o'" & inrange(e, -4, -2)
			local prem = r(sum) / 4
			quietly summarize b if version == "`v'" & outcome == "`o'" & e == 99
			if r(N) == 1 {
				nxfmt `=r(mean) - `prem'' `t'
				nxtxt ch_`v'_`o'_vs4 "`r(s)'"
			}
		}
	}
}

* ---------------- analysis data: partnership counts, Tables 1 and 2, timing of violence ----------------
use "`newdatadir'\analysis_main", clear
* Attrition (STEP 7 of 5a.prep.do): does PV predict leaving the survey? Logit AME and LPM, ever- and never-separated
capture confirm variable attrit
if _rc {
	sort id year
	by id: gen byte attrit = (_n == _N) & year < 2022
}
foreach g in s n {
	capture noisily logit attrit dv age age_2 belowy11 $childvar i.hhstate if fdv_`g' < ., vce(cluster id)
	if !_rc {
		capture noisily margins, dydx(dv)
		if !_rc {
			matrix AT = r(table)
			nxadd attr_ame_`g' `=AT[1,1]' `=AT[2,1]' ftemp `=AT[4,1]'
		}
	}
	capture noisily regress attrit dv age age_2 belowy11 $childvar i.hhstate if fdv_`g' < ., vce(cluster id)
	if !_rc nxadd attr_lpm_`g' `=_b[dv]' `=_se[dv]' ftemp
}
* Check of assumption (i) of the Wald decomposition (Online Appendix OA.C): is exposure to NON-domestic victimisation
* similar in the two groups? (a) property crime victimisation per partnered person-year; (b) PV per person-year
* before the woman's first observed partnership, when it cannot be by a co-resident partner.
capture drop _grp _pcmchk _firstpy
gen byte _grp = cond(fdv_s < ., 1, cond(fdv_n < ., 0, .))
gen byte _pcmchk = .
capture confirm variable lepcm
if !_rc replace _pcmchk = lepcm == 2 if lepcm > 0 & lepcm < . & wave > 1
else {
	capture confirm variable pcm
	if !_rc replace _pcmchk = pcm if wave > 1
}
bys id: egen _firstpy = min(cond(link_partner < ., year, .))
foreach chk in pcm pvpre {
	if "`chk'" == "pcm"   local cond "link_partner < . & _pcmchk < ."
	if "`chk'" == "pvpre" local cond "year < _firstpy & dv < ."
	local yv = cond("`chk'" == "pcm", "_pcmchk", "dv")
	capture noisily regress `yv' i._grp if _grp < . & `cond', vce(cluster id)
	if !_rc {
		quietly margins _grp
		matrix M = r(table)
		nxtxt nd_`chk'_n `=string(100 * M[1, 1], "%4.1f")'
		nxtxt nd_`chk'_s `=string(100 * M[1, 2], "%4.1f")'
		nxtxt nd_`chk'_ratio `=string(M[1, 2] / M[1, 1], "%4.1f")'
		quietly test 1._grp
		nxp2 nd_`chk'_p `r(p)'
		quietly count if _grp == 1 & `cond'
		nxtxt nd_`chk'_s_py `=string(r(N), "%15.0fc")'
		quietly count if _grp == 0 & `cond'
		nxtxt nd_`chk'_n_py `=string(r(N), "%15.0fc")'
	}
}
drop _grp _pcmchk _firstpy

* Partnership-dated sample (the same steps as STEP 13 of 5_part3.do, without the estimation)
preserve
sort id year
by id: gen byte newspell = hhpxid != "" & hhpxid != hhpxid[_n-1] & _n > 1 & year == year[_n-1] + 1
by id: egen c_year = min(cond(newspell == 1, year, .))
gen str7 cp_tmp = hhpxid if newspell == 1 & year == c_year
bys id (cp_tmp): gen str7 cpart = cp_tmp[_N]
sort id year
keep if c_year < .
gen byte pvspell = dv == 1 & year > c_year & (hhpxid == cpart | (inlist(link_partner, 2, 4) & hhpxid_s == cpart))
bys id: egen abusive = max(pvspell)
gen byte pvprior_tmp = dv == 1 & year < c_year
bys id: egen pvprior = max(pvprior_tmp)
drop if pvprior == 1
gen e = year - c_year
keep if inrange(e, -4, 4)
gen byte has_base_tmp = e == -1
bys id: egen has_base = max(has_base_tmp)
keep if has_base == 1
egen _ta = tag(id) if abusive == 1
egen _tc = tag(id) if abusive == 0
quietly count if _ta == 1
nxfmt `r(N)' int
nxtxt ch_n_abusive "`r(s)'"
quietly count if _tc == 1
nxfmt `r(N)' int
nxtxt ch_n_control "`r(s)'"
restore

* Survey design, as in 6.paper_tables_v2.do
capture drop _svyw
capture confirm variable mean_hhwtsc
if !_rc gen double _svyw = mean_hhwtsc
else {
	capture confirm variable hhwtsc
	if !_rc gen double _svyw = hhwtsc if hhwtsc > 0
	else gen double _svyw = w_hilda
}
capture confirm variable xhhraid xhhstrat
if !_rc svyset xhhraid [pw = _svyw], strata(xhhstrat) singleunit(centered)
else svyset id [pw = _svyw]

* Table 1: weighted column percentages of the number of waves with PV; unweighted numbers of women
capture drop group obs
gen group = 1 if treat_p_s ~= .
replace group = 2 if treat_p_n ~= .
bys id (year): gen obs = _n
gen byte t1s = obs == 1 & treat_p ~= . & group < .
forvalues k = 0/9 {
	gen byte d`k' = tdv == `k' if t1s
}
gen byte gs = group == 1 if t1s
local c1 "s"
local c2 "n"
foreach gg in 1 2 all {
	local cond = cond("`gg'" == "all", "t1s", "t1s & group == `gg'")
	local cc = cond("`gg'" == "all", "all", "`c`gg''")
	quietly svy, subpop(if `cond'): mean d0-d9
	matrix B = e(b)
	local two = 0
	forvalues k = 0/9 {
		local pk = 100 * B[1, `k' + 1]
		nxtxt t1_`cc'_`k' `=string(`pk', "%4.1f")'
		if `k' == 0 local p0 = `pk'
		if `k' >= 2 local two = `two' + `pk'
	}
	quietly count if `cond'
	nxfmt `r(N)' int
	nxtxt t1u_`cc'_N "`r(s)'"
	if "`gg'" != "all" {
		nxtxt t1_`cc'_any `=string(100 - `p0', "%4.1f")'
		nxtxt t1_`cc'_two `=string(`two', "%4.1f")'
	}
}
quietly svy, subpop(if t1s): mean gs
nxtxt t1_s_wshare `=string(100 * _b[gs], "%4.1f")'
nxtxt t1_n_wshare `=string(100 - 100 * _b[gs], "%4.1f")'
nxtxt t1_all_wshare 100.0
quietly svy, subpop(if t1s): regress d0 i.group
quietly test 2.group
nxtxt t1_test "`=cond(r(p) < 0.001, "< 0.001", "= " + string(r(p), "%5.3f"))'"

* Table 2: weighted means (and SD of mental health) of treated women in the year before PV and of controls
capture drop cell
gen cell = .
replace cell = 1 if everS == 1 & lastpre == 1
replace cell = 2 if fdv_s == 0
replace cell = 3 if fdv_n > 0 & fdv_n < . & lastpre == 1
replace cell = 4 if fdv_n == 0
local cn1 "st"
local cn2 "sc"
local cn3 "nt"
local cn4 "nc"
local vk_age "age"
local vk_belowy11 "lowed"
local vk_$childvar "kids"
local vk_ftemp "ft"
local vk_ptemp "pt"
local vk_unemp "unemp"
local vk_nilf "nilf"
local vk_hrs "hrs"
local vk_r_wage "wage"
local vk_r_hifdip_eq "hhdisp"
local vk_r_bnfapt "transfers"
local vk_ghmh "ghmh"
forvalues c = 1/4 {
	local cc "`cn`c''"
	foreach v in age belowy11 $childvar ftemp ptemp unemp nilf hrs r_wage r_hifdip_eq r_bnfapt ghmh {
		local k "`vk_`v''"
		quietly svy, subpop(if cell == `c'): mean `v'
		local m = _b[`v']
		local T2_`cc'_`k' = `m'
		local ty "three"
		if inlist("`k'", "wage", "hhdisp", "transfers") local ty "int"
		if inlist("`k'", "age", "hrs", "ghmh") local ty "one"
		nxfmt `m' `ty'
		nxtxt t2_`cc'_`k' "`r(s)'"
		if !inlist("`k'", "wage", "hhdisp", "transfers", "age", "hrs", "ghmh") {
			nxtxt t2_`cc'_`k'_pct `=string(100 * `m', "%4.0f")'
			nxtxt t2_`cc'_`k'_pc1 `=string(100 * `m', "%4.1f")'
		}
		if inlist("`k'", "age", "hrs", "wage", "hhdisp", "transfers") {
			quietly estat sd
			matrix S = r(sd)
			nxfmt `=S[1, 1]' `ty'
			nxtxt t2_`cc'_`k'_sd "`r(s)'"
		}
		if "`k'" == "ghmh" {
			quietly estat sd
			matrix S = r(sd)
			local SD_`cc' = S[1, 1]
			nxtxt t2_`cc'_ghmh_sd `=string(S[1, 1], "%4.1f")'
		}
	}
	quietly count if cell == `c'
	nxfmt `r(N)' int
	nxtxt t2_`cc'_py "`r(s)'"
}

* Treated ever-separated women in the year before PV, by child aged 0-14 (Prediction 5): full-time and not-in-labour-force rates
foreach kk in 1 0 {
	foreach v in ftemp nilf {
		capture quietly svy, subpop(if cell == 1 & $childvar == `kk'): mean `v'
		if !_rc nxtxt t2_st_`=cond("`v'" == "ftemp", "ft", "nilf")'_kids`kk'_pct `=string(100 * _b[`v'], "%4.0f")'
	}
	quietly count if cell == 1 & $childvar == `kk'
	nxtxt t2_st_kids`kk'_py `=string(r(N), "%15.0fc")'
}
* ... and by education (left school at Year 11 or below = 1)
foreach kk in 1 0 {
	foreach v in ftemp nilf {
		capture quietly svy, subpop(if cell == 1 & belowy11 == `kk'): mean `v'
		if !_rc nxtxt t2_st_`=cond("`v'" == "ftemp", "ft", "nilf")'_lowed`kk'_pct `=string(100 * _b[`v'], "%4.0f")'
	}
}

* Timing of the first PV relative to separation (ever-separated treated women)
local tl1 "present"
local tl2 "before"
local tl3 "amb"
local tl4 "after"
local tl5 "unk"
quietly count if firstobs == 1 & pvyr_s < .
local tmtot = r(N)
forvalues k = 1/5 {
	quietly count if firstobs == 1 & pvyr_s < . & pvtime == `k'
	local tm`k' = r(N)
	nxtxt tm_`tl`k'' `=string(r(N), "%15.0fc")'
}
nxtxt tm_total `=string(`tmtot', "%15.0fc")'
nxtxt tm_notpresent `=string(`tmtot' - `tm1', "%15.0fc")'
nxtxt tm_present_pct `=string(100 * `tm1' / `tmtot', "%4.0f")'
quietly count if firstobs == 1 & pvyr_s < . & pvtime == 2 & pvtime_q == 2
nxtxt tm_before_qearlier `r(N)'
quietly count if firstobs == 1 & pvyr_s < . & pvtime == 2 & pvtime_q == 4
nxtxt tm_before_qlater `r(N)'
quietly count if firstobs == 1 & pvyr_s < . & pvtime == 4 & pvtime_q == 2
nxtxt tm_after_qearlier `r(N)'
quietly count if firstobs == 1 & pvyr_s < . & pvtime == 4 & pvtime_q == 4
nxtxt tm_after_qlater `r(N)'
* Share of ever-separated treated women whose separation follows the first PV (partner present at the PV
* interview, or PV before the separation in the same year), among those with known timing, by education before PV
capture drop _lowedpre
bys id: egen _lowedpre = max(cond(lastpre == 1, belowy11, .))
foreach kk in 1 0 {
	quietly count if firstobs == 1 & pvyr_s < . & inrange(pvtime, 1, 4) & _lowedpre == `kk'
	local den = r(N)
	quietly count if firstobs == 1 & pvyr_s < . & inlist(pvtime, 1, 2) & _lowedpre == `kk'
	if `den' > 0 nxtxt tm_sepafter_lowed`kk'_pct `=string(100 * r(N) / `den', "%4.0f")'
	nxtxt tm_known_lowed`kk' `=string(`den', "%15.0fc")'
}
drop _lowedpre

* ---------------- sample counts ----------------
use samplecounts, clear
local i = 0
foreach nm in all partnered sep nosep sep_pv nosep_pv sep_tr nosep_tr {
	local ++i
	local S_`nm' = women[`i']
	nxtxt sc_`nm' `=string(women[`i'], "%15.0fc")'
}
nxtxt sc_sep_ctrl `=string(`S_sep' - `S_sep_tr', "%15.0fc")'
nxtxt sc_nosep_ctrl `=string(`S_nosep' - `S_nosep_tr', "%15.0fc")'
nxtxt sc_sep_pvshare `=string(100 * `S_sep_pv' / `S_sep', "%4.1f")'
nxtxt sc_nosep_pvshare `=string(100 * `S_nosep_pv' / `S_nosep', "%4.1f")'
nxtxt sc_sep_share `=string(100 * `S_sep' / `S_partnered', "%4.1f")'

* ---------------- Wald decomposition ----------------
use wald_dv, clear
local ps = ps[1]
local pn = pn[1]
nxtxt wald_cs `=string(`ps' / (`ps' - `pn'), "%4.2f")'
nxtxt wald_cn `=string(`pn' / (`ps' - `pn'), "%4.2f")'
gen double pctw = 100 * (ratio_n - 1)
forvalues i = 1/`=_N' {
	if ratio_n[`i'] < . {
		nxtxt wald_ratio_n_`=outcome[`i']' `=string(ratio_n[`i'], "%5.2f")'
		nxtxt wald_ratio_nrw_`=outcome[`i']' `=string(ratio_nrw[`i'], "%5.2f")'
		nxfmt `=pctw[`i']' pct0
		nxtxt wald_pct_`=outcome[`i']' "`r(s)'"
	}
}
quietly summarize pctw if inlist(outcome, "ftemp", "nilf", "hrs", "r_wage", "r_hifdip_eq", "r_bnfapt")
nxtxt wald_pct_min `=string(r(min), "%4.0f")'
nxtxt wald_pct_max `=string(r(max), "%4.0f")'
quietly summarize pctw if inlist(outcome, "nilf", "hrs", "r_wage", "r_hifdip_eq", "r_bnfapt")
nxtxt wald_pct_min_noft `=string(r(min), "%4.0f")'
nxtxt wald_pct_max_noft `=string(r(max), "%4.0f")'
quietly summarize b_dv_n if outcome == "r_netcontrib"
local dv_net = r(mean)

* Implied effect of non-domestic violence (Table OA2): keys wnd_<n|nrw>_<outcome>_<100*s_n>, and the implied
* domestic share among ever-separated women wnd_ss_<100*s_n>
preserve
capture use wald_nd, clear
if !_rc & _N > 0 {
	gen int snk = round(100 * s_n)
	forvalues i = 1/`=_N' {
		if inlist(outcome[`i'], "ftemp", "nilf", "hrs", "r_wage", "r_hifdip_eq", "r_bnfapt") & se_nd[`i'] > 0 & se_nd[`i'] < . {
			nxadd wnd_`=never_est[`i']'_`=outcome[`i']'_`=snk[`i']' `=b_nd[`i']' `=se_nd[`i']' `=outcome[`i']'
		}
	}
	bys snk: keep if _n == 1
	forvalues i = 1/`=_N' {
		nxtxt wnd_ss_`=snk[`i']' `=string(s_s[`i'], "%4.2f")'
	}
}
restore

* ---------------- derived from the main estimates ----------------
use sepchecks_results, clear
drop if strpos(spec, "[e1-4]") > 0
gen str10 code = word(spec, 1)
duplicates drop spec outcome, force
capture program drop getv
program define getv, rclass
	args code o
	quietly summarize att if code == "`code'" & outcome == "`o'"
	return scalar v = r(mean)
	quietly summarize n_treated if code == "`code'" & outcome == "`o'"
	return scalar n = r(mean)
end
* percentage changes relative to the weighted pre-event means of treated women (Table 2)
foreach pair in ftemp:ft:100 nilf:nilf:100 hrs:hrs:1 r_wage:wage:1 r_hifdip_eq:hhdisp:1 r_bnfapt:transfers:1 {
	tokenize "`pair'", parse(":")
	local o "`1'"
	local k "`3'"
	foreach gc in 01:st 02:nt {
		tokenize "`gc'", parse(":")
		getv `1' `o'
		nxtxt pct_s`1'_`o' `=string(100 * abs(r(v)) / `T2_`3'_`k'', "%4.0f")'
	}
}
if "`imp_ghmh_tau0'" != "" nxtxt pct_imp_s_ghmh_sd `=string(abs(`imp_ghmh_tau0') / `SD_st', "%4.2f")'
getv 01 r_netcontrib
local net = r(v)
nxtxt fisc5_s `=string(round(5 * abs(`net') / 1000) * 1000, "%15.0fc")'
nxtxt fisc5_dv `=string(round(5 * abs(`dv_net') / 1000) * 1000, "%15.0fc")'
getv 01 r_hifefp_eq
local gross = abs(r(v))
getv 01 r_hifdip_eq
local disp = abs(r(v))
getv 01 r_wage
local wage = abs(r(v))
nxtxt taxabsorb_pct `=string(100 * (`gross' - `disp') / `gross', "%4.0f")'
nxtxt gross_vs_wage_ratio `=string(`gross' / `wage', "%4.1f")'
nxtxt wage_vs_hhdisp_ratio `=string(`disp' / `wage', "%4.1f")'
foreach k in kids0 kids1 {
	quietly summarize att if code == "54" & outcome == "r_bnfapt" & strpos(subinstr(spec, " ", "", .), "kids=`=substr("`k'", 5, 1)'") > 0
	local tr = r(mean)
	quietly summarize att if code == "54" & outcome == "r_wage" & strpos(subinstr(spec, " ", "", .), "kids=`=substr("`k'", 5, 1)'") > 0
	nxtxt trshare_`k' `=string(100 * `tr' / abs(r(mean)), "%4.0f")'
}
foreach o in ftemp r_hifdip_eq {
	getv 13 `o'
	local a = r(v)
	getv 01 `o'
	nxtxt ratio_s13_`o' `=string(100 * `a' / r(v), "%4.0f")'
}
local lo = .
local hi = .
local nrob = 0
foreach x in 01 10 13 14 15 20 21 22 23 30 31 32 33 35 36 37 38 39 {
	getv `x' ftemp
	if r(v) < . {
		local ++nrob
		local lo = min(`lo', r(v))
		local hi = cond(`hi' == ., r(v), max(`hi', r(v)))
	}
}
nxtxt rob_n `nrob'
nxfmt `lo' pp
nxtxt rob_ft_min "`r(s)'"
nxfmt `hi' pp
nxtxt rob_ft_max "`r(s)'"
foreach x in 01 02 10 12 13 14 15 15n 20 21 22 23 39 40 41 {
	getv `x' ftemp
	if r(n) < . nxtxt nt_s`x' `=string(r(n), "%15.0fc")'
}
getv 01 ftemp
local n01 = r(n)
getv 20 ftemp
nxtxt nt_drop20 `=string(`n01' - r(n), "%15.0fc")'

* ---------------- write, keeping earlier values for numbers not produced this time ----------------
postclose nx
use `nxout', clear
duplicates drop key, force
tempfile new
save `new'
capture confirm file numbers_extra.csv
if !_rc {
	import delimited using numbers_extra.csv, varnames(1) stringcols(_all) encoding("utf-8") bindquote(strict) clear
	merge 1:1 key using `new', keep(master) nogenerate keepusing(key)
	quietly count
	if r(N) > 0 {
		display as error r(N) " numbers were not recomputed and keep their earlier values, for example:"
		list key in 1/`=min(10, r(N))', noobs
	}
	append using `new'
}
else use `new', clear
sort key
export delimited key formatted est sefmt p using numbers_extra.csv, replace quote
display as result "Written: Reports\numbers_extra.csv (" _N " numbers)"
