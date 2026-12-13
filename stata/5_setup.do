* 5_setup.do (December 2026): globals and helper programs shared by every estimation part.
* Called at the top of 5a.prep.do and of each 5_part*.do. Edit analysis settings here only.
cd "C:\Users\lorraine_d\Dropbox\HILDA\Reports"


// PAREMETERS FOR STAGGERED DID THAT NEED TO BE SET 

global winb 4     //Window before you want to consider before women experienced first PV
global wina 3     // Window after you want to coniser before women experiences first PV
global sep  3     // To be in separated group - how long after PV they separated  
global agemax 65  // Oldest women for our LM analysis 


// NOT SURE WE WILL USE THIS BUT THERE ARE A NUMBER OF DEFINITIONS FOR CHILDREN THAT NEED TO BE CONSIDERED - CHAPMAN AND TAYLOR USED EVER CHILDREN

global childvar children_0_14   // Set how you want to define children - dependant aged 0 to 24 (children) dependent aged 0 to 14 (children_0_14) or ever had children (children_ever)


/*========================================================================================================================
  STEP 0. Options and helper programs
========================================================================================================================*/
global covs_main  "age age_2 i.hhstate belowy11 $childvar"   // July 2024 specification
global covs_small "age age_2 belowy11 $childvar"            // no state dummies: fewer overlap problems with small samples
global lfvars   "ftemp nilf hrs emp ptemp unemp hours"
global incvars  "r_wage r_hrly_wage r_hifefp_eq r_hifdip_eq r_famadjtaxy r_bnfapt"
global hlthvars "ghmh mhi5_poor ghgh ghvt losat pdk10s"
global mechvars "rent parpay childsupp r_tax r_netcontrib"
global mainvars "$lfvars $incvars"
global keyvars  "ftemp nilf r_hifdip_eq"   // v3.5 FILE A (run at the same time as FILE B): robustness on 3 outcomes (was ftemp nilf hrs r_wage r_hifdip_eq r_bnfapt ghmh)   // outcomes used for the many robustness runs
global run_imputation 0   // 13 Dec: the imputation estimator now runs in 5_part11b_imp.do, which saves its results
global run_honestdid  1

* Trim a cohort variable to an event window (defaults: July 2024 window)
capture program drop trimwin
program define trimwin
	args g wb wa
	if "`wb'" == "" local wb $winb
	if "`wa'" == "" local wa $wina
	replace `g' = . if `g' > 0 & `g' < . & year > `g' + `wa' + 1
	replace `g' = . if `g' > 0 & `g' < . & year < `g' - `wb' - 1
end

* Run csdid; store ATT (simple aggregate), SE, joint pre-trend p-value, numbers of treated and control women
capture program drop runcs
program define runcs
	syntax varname, g(varname) spec(string) [covs(string) opts(string) cond(string) wt(string)]
	if "`cond'" == "" local cond "1"
	local wexp ""
	if "`wt'" != "" local wexp "[iw=`wt']"   // csdid accepts iweights only
	* v23: universal base period (long2) by default for every estimate, so pre-trend tests, event studies and
	* HonestDiD are all relative to e = -1. Post-period ATTs are identical to csdid's default.
	if strpos("`opts'", "long") == 0 local opts "`opts' long2"
	capture noisily csdid `varlist' `covs' if `cond' `wexp', ivar(id) time(year) gvar(`g') `opts'
	if _rc {
		post sepres ("`spec'") ("`varlist'") (.) (.) (.) (.) (.)
		exit
	}
	estimates store _cs_full
	tempvar s t1 t0
	gen byte `s' = e(sample)
	egen `t1' = tag(id) if `s' == 1 & `g' > 0 & `g' < .
	egen `t0' = tag(id) if `s' == 1 & `g' == 0
	quietly count if `t1' == 1
	local ntr = r(N)
	quietly count if `t0' == 1
	local nco = r(N)
	local pt = .
	capture noisily estat pretrend
	if !_rc {
		capture local pt = r(pchi2)
		if "`pt'" == "" | "`pt'" == "." capture local pt = r(p)
		if "`pt'" == "" local pt = .
	}
	capture noisily estat simple, estore(_simple)
	if _rc {
		post sepres ("`spec'") ("`varlist'") (.) (.) (`pt') (`ntr') (`nco')
		exit
	}
	estimates restore _simple
	post sepres ("`spec'") ("`varlist'") (_b[ATT]) (_se[ATT]) (`pt') (`ntr') (`nco')
	* v23: average over e = 1..4 only. Financial-year income outcomes at e = 0 partly pre-date the violence,
	* so this row gives an effect measured entirely after it. Posted as an extra row with spec suffix [e1-4].
	capture estimates restore _cs_full
	capture noisily estat event, window(1 4) estore(_ev14)
	if !_rc {
		estimates restore _ev14
		capture post sepres ("`spec' [e1-4]") ("`varlist'") (_b[Post_avg]) (_se[Post_avg]) (.) (`ntr') (`nco')
	}
end

* Count treated and control women for a cohort variable
capture program drop countg
program define countg
	args g
	tempvar t1 t0
	egen `t1' = tag(id) if `g' > 0 & `g' < .
	egen `t0' = tag(id) if `g' == 0
	quietly count if `t1' == 1
	local a = r(N)
	quietly count if `t0' == 1
	display as result %-22s "`g'" "  treated women = " %6.0f `a' "   control women = " %6.0f r(N)
end


* Parts posting results each open their own postfile called sepres (see runcs).
