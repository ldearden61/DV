* 5a.prep.do (December 2026). FINAL RUN, STAGE 1 (run once, from the master): builds the analysis data set.
* = 5.DID_sepchecks_v35_A4.do Steps 0-7 (the July 2024 file with fixes, plus health, timing, cohorts, weights,
*   sample counts, descriptives and attrition). Saves CleanData/analysis_main.dta and pshares.dta for the parts.
// 5.DID estimates_report_final_sepchecks_v35fast.do  (December 2026, v3.5 FILE A (run at the same time as FILE B): main estimates taken from the 11-12 Dec run; event studies, Wald, imputation and cohabitation design first; robustness on 3 outcomes last; based on v3.4: separation month from CPQ, SCQ quarters, property-crime placebo)
// Copy of '5.DID estimates_report_final.do' (July 2024) up to the start of Table 1, with two fixes marked FIX,
// followed by all the robustness, timing, pre-trend, health and decomposition analyses (from 'ADDED DECEMBER 2026').
// The original file is unchanged. Run 0b.add_health_vars_v2.do first (v2 also extracts life events). NOT YET RUN.

// Now code up things we need 

// Interview Date //

local origdatadir "C:\Users\lorraine_d\Dropbox\HILDA\Data"    // Location of original HILDA data files
local newdatadir  "C:\Users\lorraine_d\Dropbox\HILDA\CleanData"     // Location to which to write new data files
local dofiles     "C:\Users\lorraine_d\Dropbox\HILDA\Dofiles"


use "`newdatadir'\women-unbalanced", replace

cd "C:\Users\lorraine_d\Dropbox\HILDA\Reports"


// PAREMETERS FOR STAGGERED DID THAT NEED TO BE SET 

global winb 4     //Window before you want to consider before women experienced first PV
global wina 3     // Window after you want to coniser before women experiences first PV
global sep  3     // To be in separated group - how long after PV they separated  
global agemax 65  // Oldest women for our LM analysis 


// NOT SURE WE WILL USE THIS BUT THERE ARE A NUMBER OF DEFINITIONS FOR CHILDREN THAT NEED TO BE CONSIDERED - CHAPMAN AND TAYLOR USED EVER CHILDREN

global childvar children_0_14   // Set how you want to define children - dependant aged 0 to 24 (children) dependent aged 0 to 14 (children_0_14) or ever had children (children_ever)

ge child = ndep_15_24+ndep_0_14  // Number of dependent children in family (rather than household)
rename ndep_0_14 child_0_14 
ge children=child>0 & child~=.
replace children=. if child<0 | child==.
ge children_0_14=child_0_14>0 
* FIX 1: original line was: replace children_0_14=. if child_0_14<0 | child_0_14<0==.
replace children_0_14=. if child_0_14<0 | child_0_14==.
* FIX 3 (12 Dec 2026): child_0_14 / ndep_15_24 were counted in 4.longitudinal-data-use.do AFTER the file had been
* restricted to women, so only daughters were counted and women whose young children are all sons were coded 0.
* Use the woman's own family type instead: hhrih 2 = couple with child under 15, 5 = lone parent with child under 15.
* (Set global fixkids 0 to keep the old definition.)
if "$fixkids" == "" global fixkids 1
if $fixkids == 1 {
	capture confirm variable hhrih
	if !_rc {
		replace children_0_14 = inlist(hhrih, 2, 5) if hhrih > 0 & hhrih < .
		replace children_0_14 = . if !(hhrih > 0 & hhrih < .)
		* dependent child aged 0-24: also couples/lone parents with dependent students (3, 6)
		replace children = inlist(hhrih, 2, 3, 5, 6) if hhrih > 0 & hhrih < .
		replace children = . if !(hhrih > 0 & hhrih < .)
		tab children_0_14, missing
	}
}

* FIX 4 (12 Dec 2026): recount dependent children per family from ALL persons (all-unbalanced, no rebuild needed),
* then rebuild the family equivalence scale and family-equivalised income. The household scale (modoecd) uses
* HILDA household-file counts and was never affected.
if $fixkids == 1 {
	preserve
	capture use year hhrhid hhfam hhiu hgage hhrih using "`newdatadir'\all-unbalanced", clear
	if !_rc {
		drop if hhrhid == ""
		gen byte _k014  = inrange(hgage, 0, 14) & hhrih == 8
		gen byte _k1524 = inrange(hgage, 15, 24) & hhrih == 9
		collapse (sum) fk_0_14 = _k014 fk_15_24 = _k1524, by(year hhrhid hhfam hhiu)
		tempfile famkids
		save `famkids'
		local fk_ok 1
	}
	else local fk_ok 0
	restore
	if `fk_ok' == 1 {
		* merge re-sorts the data; the partner gap-filling below uses [_n-1]/[_n+1] without a sort,
		* so restore the original row order straight after the merge.
		gen long _origorder = _n
		merge m:1 year hhrhid hhfam hhiu using `famkids', keep(1 3) nogen
		sort _origorder
		drop _origorder
		replace fk_0_14 = 0 if fk_0_14 == .
		replace fk_15_24 = 0 if fk_15_24 == .
		replace child_0_14 = fk_0_14
		replace ndep_15_24 = fk_15_24
		replace child = child_0_14 + ndep_15_24
		replace children = child > 0 if child < .
		replace children_0_14 = child_0_14 > 0 if child_0_14 < .
		capture drop fam_es
		gen fam_es = 1 + (partnered + ndep_15_24) * 0.5 + child_0_14 * 0.3
		capture drop r_famadjtaxy_eq
		gen r_famadjtaxy_eq = r_famadjtaxy / fam_es
		display as result "FIX 4: children recounted from all persons; fam_es and r_famadjtaxy_eq rebuilt"
		tab children_0_14, missing
	}
	else display as error "FIX 4: all-unbalanced not found; using family-type (hhrih) children indicator only"
}

ge children_ever=tchad>0
replace children_ever=. if tchad<0 | tchad==.

label var children_ever "Women ever had child"
label var children "Has dependent child in family aged 0 to 24"
label var children_0_14 "Has dependent child in family aged 0 to 14"
label define  noyes 0 "No" 1 "Yes", modify
label values children_ever noyes
label values children noyes
label values children_0_14 noyes


/* Missing partner information needs to be filled in as quite often there are gaps when keep same partner */

* 13 Dec 2026: the gap filling now stays within each woman (by id); before, it could compare rows of different women.
sort id year
by id: replace hhpxid=hhpxid[_n-1] if hhpxid[_n-1]==hhpxid[_n+1] & hhpxid=="" & hhpxid[_n-1]~=""
by id: replace hhpxid=hhpxid[_n-1] if hhpxid[_n-1]==hhpxid[_n+2] & hhpxid=="" & hhpxid[_n-1]~=""
by id: replace hhpxid=hhpxid[_n-1] if hhpxid[_n-1]==hhpxid[_n+1] & hhpxid=="" & hhpxid[_n-1]~=""



// Create idpartner id - THIS IS IF WE WANT TO LOOK AT THE OUTCOMES FOR PARTNERS OF WOMEN WHO EXPERIENCE PV//

egen idpid=concat(xwaveid hhpxid)

destring idpid, replace
format idpid  %-16.0g

sort id wave

sort id year idpid



ge dv=levio==2 if wave > 1 & levio > 0 
replace dv=. if levio < 0     // Don't include missing - will keep women if they answer survey at least once below but drop others

// Total and cumulative violence history- use ge for cumulative and egen for total incidence of pv


sort id year

bys id: ge cdv=sum(dv)

label var cdv "Cumulative experience of violence"

bys id: egen tdv=total(dv)


label var tdv "Total incidence of violence - all waves"

/* treat=1 at and after first time experience pv */



// 1500 women who have experienced violence at some stage between 2002 and 2022
// 21,874 women who have never experienced PV 

/*

 . codebook id if tdv>0

--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
id                                                                                                                                                              XW Cross wave ID
--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

                  Type: Numeric (long)
                 Label: id

                 Range: [11,46338]                    Units: 1
         Unique values: 1,500                     Missing .: 0/21,802

              Examples: 5202  0105202
                        10822 0110822
                        15794 0115794
                        21808 0300763

						

. codebook id if tdv==0

--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
id                                                                                                                                                              XW Cross wave ID
--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

                  Type: Numeric (long)
                 Label: id

                 Range: [2,46411]                     Units: 1
         Unique values: 21,874                    Missing .: 0/211,541

              Examples: 6559  0106559
                        13033 0113033
                        19421 0119421
                        30105 1101614



*/

// NOW CODE UP MALE PERPETRATORS 


bys idpid: egen everdvp=total(dv) if hhpxid~=""
ge violater=everdvp>0 & everdvp~=.
bys hhpxid: egen everviolater=max(violater)

label var everviolater "Man was in HH when women who reported PV"

/* Man in same HH as women who reported PV */

tab dv everviolater, miss


/*
            |  Man was in HH when
           | women who reported PV
        dv |         0          1 |     Total
-----------+----------------------+----------
         0 |   198,595      5,061 |   203,656 
         1 |     1,621        843 |     2,464 
         . |    26,519        704 |    27,223 
-----------+----------------------+----------
     Total |   226,735      6,608 |   233,343

*/

/* 143 women with man who was in HH with women who reported PV but they have not ever reported PV 


. 
. codebook id if everviolater==1 & tdv==0

--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
id                                                                                                                                                              XW Cross wave ID
--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

                  Type: Numeric (long)
                 Label: id

                 Range: [716,46328]                   Units: 1
         Unique values: 143                       Missing .: 0/575

              Examples: 24232 0600331
                        26818 0900336
                        32925 1104508
                        39271 1500824


*/


/* Show history of women's PV */

ge dvwptn=substr(ivwptn,1,1)
forval i=2/22 {
ge x=substr(ivwptn,`i',1)
ge y="V" if wave==`i' & dv==1
bys id: egen yy=mode(y)
replace yy=x if yy==""
egen yyy=concat(dvwptn yy)
replace dvwptn=yyy
drop y yy yyy x

	
}




// This is marriage history but hard to use for this project as need labour market status of partner if possible 

/*
sort id wave

ge ms= mrcms if dv==1
replace ms=0 if (ms==.|ms<0) & dv==1
ge ms_1=l.mrcms if wave>1 & dv==1
replace ms_1=0 if (ms_1==.|ms_1<0) & dv==1
ge ms_2=L2.mrcms if wave>2 & dv==1
replace ms_2=0 if (ms_2==.|ms_2<0) & dv==1 & wave>2

egen ms_hist_3=concat(ms_2 ms_1 ms) if dv==1

egen ms_hist_2 = concat(ms_1 ms) if dv==1

/*
   CPQ:H2/NPQ:H1 Current marital status |      Freq.     Percent        Cum.
----------------------------------------+-----------------------------------
                [-4] Refused/Not stated |         16        0.01        0.01
                         [-3] Dont know |          2        0.00        0.01
 [1] Married (in a registered marriage) |     73,958       45.64       45.66
         [2] Separated but not divorced |      5,642        3.48       49.14
                           [3] Divorced |     16,759       10.34       59.48
                            [4] Widowed |     12,714        7.85       67.33
[5] Never married but living with someo |     17,635       10.88       78.21
[6] Never married and not living with s |     35,304       21.79      100.00
----------------------------------------+-----------------------------------
                                  Total |    162,030      100.00

*/
*/

/* Start dropping observations 

. drop if hgage < 15 | hgage > $agemax
(78,785 observations deleted)
*/
* FIX 3: the age restriction above was commented out in the July 2024 file, so no age limits were applied.
drop if hgage < 15 | hgage > $agemax


/*
. drop if hgage < 15
(47,386 observations deleted)
*/

sort id year

/* Now base partnership on household grid only rather than the above */

/* Drop if it is their first time in survey - though is new partnership - how you get into the survey other than in base year*/

ge newpartner= hhpxid~=hhpxid[_n-1] & hhpxid~="" & id==id[_n-1]

/* Drop if it is their first time in survey - though is new partnership - how you get into the survey other than in base year*/

/* New partner but don't have any information in previous year about their circumstances */

* replace newpartner=0 if yrenter==2001 & part_ordfyr < 2001
* replace newpartner=. if yrenter==2011 & part_ordfyr < 2010

/* Drop if more than gap between surveys - measured by delta */

* replace newpartner=0 if part_ordfyr < year-1-delta & part_ordfyr > 0 & delta~=0

label variable newpartner "New Partner in HH this year"



bys id: ge cnp=sum(newpartner)


label var cnp  "Cumulative partner index"
bys id: egen miny_p1=min(year) if cnp==1
bys id: egen miny_p2=min(year) if cnp==2
bys id: egen miny_p3=min(year) if cnp==3
bys id: egen miny_p4=min(year) if cnp==4
bys id: egen miny_p5=min(year) if cnp==5


tostring cnp, replace

// CREATE AN INDIVIDUAL NEW PARTNER ID - START WITH 0 NEVER HAVE NP DURING WAVES START WITH 1 PERIOD OF 1 NEW PARTNERSHIP ETC 

egen id_np=concat(cnp xwaveid)
destring id_np, replace

sort id year idpid

ge samepartner=hhpxid==hhpxid[_n-1] & hhpxid~=""  & id==id[_n-1]

ge endpartner=idpid~=idpid[_n-1] & hhpxid~=hhpxid[_n-1] & hhpxid[_n-1]~="" & id==id[_n-1]
replace endpartner=0 if year==yrenter 
ge nopartner=hhpxid==""
ge partner=hhpxid!=""

label variable partner "Partner in household this wave"
label variable nopartner "No partner in household this wave"

* dtable i.children if children_ever~=., by(children_ever) factor(children, stat(fvfrequency fvpercent fvrawpercent))

* drop if missing==1

// Code up violence history- available only from wave 2 
*/



ge link_partner=.

ge hhpxid_s=""

sort id year

replace link_partner=1 if (hhpxid==hhpxid[_n-1] &  wave>1) & hhpxid~="" & id~=.  & id==id[_n-1]                                      //Same partner as last interview 

replace link_partner=2 if hhpxid~=hhpxid[_n-1] & hhpxid[_n-1]~="" & hhpxid~="" & id~=.  & id==id[_n-1]    //Partnered but different partner from last year-
replace hhpxid_s=hhpxid[_n-1] if link_partner==2 & hhpxid[_n-1]~="" & id~=.  & id==id[_n-1]   

replace link_partner=3 if hhpxid[_n-1]=="" & hhpxid~=""  & id~=.  & id==id[_n-1] & link_partner==.       //Partnered this year but not last 

replace link_partner=4 if xwaveid == xwaveid[_n-1] & hhpxid[_n-1]~="" &  hhpxid=="" & link_partner==. & id~=.  & id==id[_n-1]                                    //Partnered last year but not this year 
replace hhpxid_s=hhpxid[_n-1] if link_partner==4


replace link_partner=5 if link_partner~=. & part_hgsex==2 & id~=.  & id==id[_n-1]   


/* Drop same sex partner
. drop if link_partner==5
(1,483 observations deleted)



 */
 
 ge  partner_women=link_partner==5

replace link_partner=. if link_partner==5

/*
Go down from 1500 experience PV to 1493
. codebook xwaveid if treat==1 & tdv>0

--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
xwaveid                                                                                                                                                         XW Cross wave ID
--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

                  Type: String (str7)

         Unique values: 1,493                     Missing "": 0/12,310

              Examples: "0105156"
                        "0110441"
                        "0115789"
                        "0400599"
*/


label define link_partner  0 "Married - no link" 1 "Same partner as last interview in HH" 2 "Partnered but different partner from last year" 3 "Partnered this year but not last year" 4 "Partnered last year but not this year" 5 "Partner is women", modify
label values link_partner link_partner

ge link_partner_2=link_partner
replace link_partner_2=4 if link_partner_2==2

label define link_partner_2 0 "Married - no link" 1 "Same partner" 3 "New partner" 4 "Separated" 5 "Partner is women", modify
label values link_partner_2 link_partner_2


xtset id year


/* Accounting for people who have become widowed in the last year - not separated */

replace link_partner_2=. if link_partner==4 & mschgwd==1 //Some widows may have new partner so don't want to drop them - call them new partner
replace link_partner=. if link_partner==4 & mschgwd==1
replace link_partner_2=3 if  link_partner==2 & mschgwd==1
replace link_partner=3 if  link_partner==2 & mschgwd==1


/*

. drop if hgage < 15
(47,386 observations deleted)

*/

/* Observing same people over time so need to average cross-sectional weights */


* bys id: egen times=count(hhwtsc>0 & hhwtsc~=.) if wave > 1

* sum times

* ge mean_hhwtsc=hhwtsc/r(mean)

* replace mean_hhwtsc=. if hhwtsc==0

/*
bys id: egen wt=count(mean_hhwtsc)


bys id: egen av=count(dv)
replace av=0 if wt==0
*/


bys id: egen max_wv=max(wave)

* ge missing = delta > 2 | delta==0  //



// Now document sample selection 

//1. Number of women aged 15 or older who appeared in HILDA at least once from waves 1 to 21

codebook xwaveid

//2. Number of women aged 15 or older who appeared in HILDA at least once from waves 2 to 21 who could complete SCQ

codebook xwaveid if max_wv==1 // Excluded 

drop if max_wv==1


/// 3. Number of women who completed the SCQ between waves 2 to 21  & answered the question on violence at least once


bys id: egen nodv =min(dv)

codebook xwaveid if wave > 1 & nodv==.   //Excluded 

drop if wave > 1 & nodv==. 
/*

--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
xwaveid                                                                                                                                                         XW Cross wave ID
--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

                  Type: String (str7)

         Unique values: 674                       Missing "": 0/1,207

              Examples: "0105545"
                        "0200083"
                        "1100952"
                        "1201186"

. 
. drop if wave > 1 & nodv==. 
(1,207 observations deleted)

. 
end of do-file
*/

/*

//5. And were partnered in this wave or previous wave 

codebook xwaveid if wave > 1 & (dv==. | mean_hhwtsc==.)  & link_partner==. & missing==0   //Excluded 

codebook xwaveid if wave > 1 & (dv!=. & mean_hhwtsc!=.)  & link_partner~=. & missing==0  


//6. And were partnered by a man in this wave or previous wave 

codebook xwaveid if  wave > 1 & (dv==. | mean_hhwtsc==.)  & link_partner== 5  & missing==0  //Excluded 

codebook xwaveid if  wave > 1 & (dv!=. & mean_hhwtsc!=.)  & link_partner< 5 & missing==0  
*/

/* Final breakdown by three groups left in sample */

* codebook xwaveid if touse==1 & link_partner_2==1
* codebook xwaveid if touse==1 & link_partner_2==3
* codebook xwaveid if touse==1 & link_partner_2==4

/* First dv in a relationship - WHAT WE WILL FOCUS ON */

/* Identify first experience of PV */

sort id year

ge treat=cdv>0 & cdv~=.
ge y_treat=treat*year if treat==1
label var y_treat "Actual year after first PV - 0 before "
bys id: egen fy_treat=min(y_treat) 
label var fy_treat "First year of PV (even before treatment)"

replace y_treat=0 if cdv~=. & y_treat==.

/* Identify first experience of PV  in relationship - have 102,118 observations for all these variables*/
sort id year 
bys id: ge cdv_p=sum(dv) if link_partner~=.
label var cdv_p "Cumulative experience of violence when partnered"

/* 642 women who have experienced PV whilst in a relationship or just separated 

. codebook xwaveid if cdv_p>0 & cdv_p~=.

--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
xwaveid                                                                                                                                                         XW Cross wave ID
--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

                  Type: String (str7)

         Unique values: 642                       Missing "": 0/4,212

              Examples: "0104965"
                        "0110192"
                        "0115543"
                        "0400504"


*/						






bys id: egen tdv_p=sum(dv) if cdv_p~=.


label var tdv_p "Total incidence of violence - all waves when partnered"

/* treat=1 at and after first time experience pv */

ge x=link_partner~=.
bys id: egen use_p=max(x)

drop x

replace cdv_p=0 if use_p==1 & cdv_p==.
replace tdv_p=0 if use_p==1 & tdv_p==.


ge treat_p=cdv_p>0 & cdv_p~=.
replace treat_p=. if use_p==0

label var treat_p "Treatment variable for all partnered individuals experiencing domestic violence"
ge y_treat_p=treat_p*year if treat_p==1
label var y_treat_p "Actual year after first PV - 0 before - partnered"
bys id: egen fy_treat_p=min(y_treat_p) 
label var fy_treat_p "First year of PV (even before treatment) - partnered"

replace fy_treat_p=0 if use_p==1 & fy_treat_p==. // for csdid


* 13 Dec 2026: the look-ahead now stays within each woman (by id); before, a woman's last rows could pick up the
* next woman's separation (221 women wrongly flagged as ever separated, 6 of them treated; see 5_check_sepflag.do).
sort id year
ge sep=link_partner==4
forval i=2/$sep {
local j=`i'-1
by id: replace sep=1 if link_partner_2[_n+`j']==4 & sep==0

           }
		   
sort id year 		   
		   
bys id: ge c_sep=sum(sep) 

bys id: egen t_sep=sum(sep)

ge use_p_s=t_sep > 0


bys id: egen first_sep=min(year) if sep==1
bys id: egen x=max(first_sep)
replace first_sep=x

. tab cdv if year <=first_sep & cdv>0 & first_sep~=.
/*
 Cumulative |
 experience |
of violence |      Freq.     Percent        Cum.
------------+-----------------------------------
          1 |        898       77.15       77.15
          2 |        174       14.95       92.10
          3 |         68        5.84       97.94
          4 |         14        1.20       99.14
          5 |         10        0.86      100.00
------------+-----------------------------------
      Total |      1,164      100.00

*/
		   
ge cdv_p_s=cdv_p if use_p_s==1
		   
ge treat_p_s= (cdv_p_s> 0 & cdv_p_s~=.)
replace treat_p_s=. if t_sep==0 

* ge treat_p_s = (cdv_p_s> 0 & cdv_p_s~=. & year <=first_sep & first_sep~=.)
* replace treat_p_s=. if t_sep==0 

label var treat_p "Treatment variable for all partnered individuals experiencing domestic violence - separated with $sep years "
ge y_treat_p_s=treat_p_s*year if treat_p_s==1
label var y_treat_p_s "Actual year after first PV - 0 before - partnered/sep"
bys id: egen fy_treat_p_s=min(y_treat_p_s) 
label var fy_treat_p_s "First year of PV (even before treatment) - partnered/sep"

replace fy_treat_p_s=0 if t_sep>0 & fy_treat_p_s==. // for csdid


/*

ge treat_p_s=treat_p if use_sep==1


cap drop x
cap drop y

foreach X in treat_p treat_p_s {

bys  id: egen x=min(`X') if `X'<0
bys  id: egen y=max(`X')       /* Include before and after information for all these individuals who have partner in this wave */
replace `X'=0 if y<=0 & `X'~=1

drop x y 
}

*/

cap drop cdv_p_n
ge cdv_p_n=cdv_p if treat_p~=. & treat_p_s==.

ge treat_p_n=treat_p if treat_p~=. & treat_p_s==.
label var treat_p_n "Treatment variable for all partnered individuals experiencing domestic violence - not separated "
ge y_treat_p_n=treat_p_n*year if treat_p_n==1
label var y_treat_p_n "Actual year after first PV - 0 before - partnered/not sep"
bys id: egen fy_treat_p_n=min(y_treat_p_n) 
label var fy_treat_p_n "First year of PV (even before treatment) - partnered/ not sep"

replace fy_treat_p_n=0 if cdv_p_n~=. & fy_treat_p_n==. // for csdid


rename fy_treat_p   fdv_p
rename fy_treat_p_s fdv_s
rename fy_treat_p_n fdv_n


/* Now we need to split this into three groups - those separated within x years of first pv, those partnered at first incidence of dv and don't separate within 3 years, and those who are single at first instance of dv. 
   But what is control group for these people    */ 
/*

cap drop first_sep

bys id: egen first_sep  = min(year) if link_partner_2==4

bys id: egen fsep=max(first_sep)

bys id: egen fsep2=max(first_sep) if treat==1



/*
tab mrcms

   CPQ:H2/NPQ:H1 Current marital status |      Freq.     Percent        Cum.
----------------------------------------+-----------------------------------
                [-4] Refused/Not stated |         10        0.01        0.01
                         [-3] Dont know |          2        0.00        0.01
 [1] Married (in a registered marriage) |     77,200       45.98       45.98
         [2] Separated but not divorced |      5,835        3.47       49.46
                           [3] Divorced |     17,490       10.42       59.87
                            [4] Widowed |     13,077        7.79       67.66
[5] Never married but living with someo |     17,521       10.43       78.10
[6] Never married and not living with s |     36,782       21.90      100.00
----------------------------------------+-----------------------------------
                                  Total |    167,917      100.00

								  */



ge use_part = link_partner ~=.
replace use_part=1 if inlist(mrcms,1,2,3,4,5)

bys id: egen ever_part=max(use_part)



ge use_sep = link_partner_2 ==4
replace use_sep=1 if inlist(mrcms,2,3)

bys id: egen ever_sep=max(use_sep)






sort id year



/* Identify those who separate within $sep years of first pv */

	cap drop sep_$sep
	ge sep_$sep=.

	forval i=1/$sep {
		local j=`i'-1
	replace sep_$sep=0 if link_partner_2[_n+`j']~=. & year == (year[_n+`j'] -`j') & first_sep==year
	}


/* treatment is those who experience domestic violence and have separated */

cap drop sep_$sep
ge sep_$sep=0 if link_partner_2~=.

replace  sep_$sep=1 if fsep-fdv >=0 & fsep-fdv < $sep 
replace sep_$sep=. if year >= fdv+$sep & sep_$sep==1


cap drop part_$sep
ge part_$sep=0 if link_partner_2~=.

replace  part_$sep=1 if fdv >=0 & fsep-fdv < $sep 
replace sep_$sep=. if year >= fdv+$sep & sep_$sep==1




* bys id: egen year_sep_$sep=min(year) if sep_$sep==1

*/


/*

ge sep_$sep=.
forval i=1/$sep {
	local j=`i'-1
replace sep_$sep=1 if link_partner_2[_n+`j']~=1 & link_partner_2[_n+`j']~=. & year == year[_n+`j'] -`j'
}

*/

/*

bys id: egen year_part=min(year) if link_partner_2~=.


/* As Control also use women who were partnered this year or last (link_partner~=.) but don't separate in next 3 years   */


ge fdv_s_$sep=fdv if  sep_3==1   
replace                   
ge fdv_p_$sep = fdv if link_partner~=. &  fdv_s_$sep==.          //  People currently partnered who have not yet separated


/* An alternative we don't use - treatment group - ever separated and experienced PV in this wave and the control group everpartnered  and never separated*/ 

ge fdv_s=fdv if ever_sep==1
ge fdv_p=fdv if ever_part==1 & ever_sep==0

*/

* bys id: egen dvrel=max(treat_first_p)


cap drop fdv_s_$sep
cap drop fdv_n_$sep

ge fdv_s_$sep=fdv_s
ge fdv_n_$sep=fdv_n


/* Limit the window for the treatment group */

replace fdv_s_$sep=. if year > fdv_p+$wina+1  & fdv_p~=. & fdv_p~=0
replace fdv_s_$sep=. if year < fdv_p-$winb-1  & fdv_p~=. & fdv_p~=0


replace fdv_n_$sep=. if year > fdv_n+$wina+1 & fdv_n~=. & fdv_n~=0
replace fdv_n_$sep=. if year < fdv_n-$winb-1  & fdv_n~=. & fdv_n~=0


codebook xwaveid if  fdv_s~=.
codebook xwaveid if  fdv_n~=.
codebook xwaveid if  fdv_s_$sep~=.
codebook xwaveid if  fdv_n_$sep~=.



/* Code up labour market outcomes */



ge fulltime= jbhruc > 30 & jbhruc <150
ge parttime=jbhruc>=0 & jbhruc <=30    // Quite arbitrary - talk about what this should be? Assume missing are full-time


ge ftptstat=0
replace ftptstat=1 if parttime==1
replace ftptstat=2 if fulltime==1

ge hours=jbhruc if jbhruc>=0 & jbhruc <=150
ge hrs=hours
label var hours "Usual hours of work"
replace hrs=0 if hrs==.
label var hrs "Hours including zero"

ge lfstat=esbrd
replace lfstat=. if lfstat==1 & hrs==.
replace lfstat=0 if parttime==1

label define lfstat 0 "Employed <= 30 hours pw" 1 "Employed > 30 hours pw" 2 "Unemployed" 3 "Not in labour force", modify

label value lfstat lfstat

replace hrs=0 if lfstat>1



ge ptemp=lfstat==0 & lfstat~=. & hrs~=.
ge ftemp=lfstat==1 & lfstat~=. & hrs~=.
ge unemp=lfstat==2 & lfstat~=.
ge nilf=lfstat==3 & lfstat~=.

replace ptemp=. if hrs==.
replace ftemp=. if hrs==.

* FIX 2: employed women with missing usual hours were given hrs = 0. Set to missing instead (global fixhrs 0 to undo).
if "$fixhrs" == "" global fixhrs 1
replace hrs = . if $fixhrs == 1 & lfstat == 1 & !(jbhruc >= 0 & jbhruc <= 150)



replace hours=. if hours==0

* v23: hourly wage from CURRENT weekly gross wages (wscei) / CURRENT usual weekly hours, both measured at the
* interview, in interview-quarter prices (cpi_2022). The old version divided financial-year wages by current hours
* and so mixed two reference periods. Falls back to the old definition only if wscei is not in the data.
capture confirm variable wscei
if !_rc {
	ge r_hrly_wage = (wscei * 100 / cpi_2022) / hours if hours > 0 & hours < . & wscei > 0 & wscei < .
	label var r_hrly_wage "Hourly wage ($, current weekly wages / usual hours, interview prices)"
}
else {
	display as error "wscei not found: hourly wage uses financial-year wages / current hours (mixed periods)"
	ge r_hrly_wage = r_wage / (hours * 52) if hours > 0 & r_wage > 0
}





cap drop r_wage_emp
ge r_wage_emp= r_wage
replace r_wage_emp=. if r_wage==0


label var r_wage "Income from wages and salaries"
label var r_wage_emp "Real wage - Employed only"
label var ftemp "Full-time employment"
label var ptemp "Part-time employment"
label var unemp "Unemployed"
label var nilf "Not in labour force"
label var hrs "Hours"
label var r_wage  "Wages & salaries ($)"
label var r_adjtaxy  "  Adjusted taxable income ($)" 
label var r_famadjtaxy  "  Family adjusted taxable income ($)"
label var r_famadjtaxy_eq  "  Eqivalised family adjusted taxable income ($)"
label var r_hifefp_eq      "  Equivalised household gross regular income ($)"
label var r_hifdip_eq       "  Equivalised household disposable regular income ($)"
label var r_bnfapt           "Australian public transfers($)"
label var hrs              "Usual hours of work"
* (label set above)


ge age=hgage
ge age_2=age^2
ge age_3=age^3

ge he=edhigh1 < 4
ge belowy11=edhigh1==9


ge emp=ftemp+ptemp



/**************************************************************************************************************************
  ADDED DECEMBER 2026 (v3): ALL ROBUSTNESS, TIMING, PRE-TREND, HEALTH AND DECOMPOSITION ANALYSES
  Everything above this point is the July 2024 file (5.DID estimates_report_final.do) with two fixes marked FIX.
  NOT YET RUN: written without access to the data. Run it one STEP at a time the first time and read the log.

  Before running: (1) run 0b.add_health_vars_v2.do once (creates CleanData\health_long.dta);
                  (2) install packages: ssc install csdid, drdid, did_imputation, estout, coefplot (if not installed),
                      and honestdid: net install honestdid, from("https://raw.githubusercontent.com/mcaceresb/stata-honestdid/main") replace

  STEPS
    0  Options and helper programs
    1  Merge health outcomes; build extra outcomes (mechanisms, fiscal)
    2  Timing of separation relative to PV; interview-gap check
    3  Timing of PV relative to separation from levioq1-4 (new; replaces timingofassault.do)
    4  Cohort variables for every specification
    5  Weights: reweighting never-separated treated women; HILDA weights
    6  Sample construction and pre-event descriptive statistics
    7  Attrition check
    8  Main estimates and all robustness, timing and heterogeneity specifications (csdid)
    9  Pre-trends: universal base period, joint pre-trend tests, event-study plots, HonestDiD sensitivity
   10  Wald-type decomposition of the DV effect (and bounds on the non-DV effect); difference between groups
   11  Imputation estimator (Borusyak, Jaravel and Spiess)
   12  Export everything to Excel
   13  Cohabitation-dated event study following Adams et al. (2024) (runs before the export)
**************************************************************************************************************************/

capture log close sepchecks
log using "prep.log", replace text name(sepchecks)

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
global run_imputation 1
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
	capture noisily csdid `varlist' `covs' if `cond' `wexp', ivar(id) time(year) gvar(`g') `opts'
	if _rc {
		post sepres ("`spec'") ("`varlist'") (.) (.) (.) (.) (.)
		exit
	}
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


/*========================================================================================================================
  STEP 1. Health outcomes, mechanisms and fiscal outcomes
========================================================================================================================*/
capture noisily merge m:1 xwaveid year using "`newdatadir'\health_long", keep(1 3) nogen
if _rc display as error "health_long.dta not found: run 0b.add_health_vars_v2.do first. Health outcomes will be missing."
foreach v of global hlthvars {
	capture confirm variable `v'
	if _rc gen `v' = .            // keeps the loops running if a measure is not in your release
}

* Mechanisms
capture gen byte rent      = hstenr == 2 if hstenr > 0 & hstenr < .
capture gen rent = .               // renting (vs own, rent-free etc.)
capture gen byte parpay    = bnfpar > 0 if bnfpar < . & bnfpar >= 0
capture gen parpay = .                               // receives Parenting Payment
capture gen byte childsupp = oifchs > 0 if oifchs < . & oifchs >= 0
capture gen childsupp = .                               // receives child support
label var rent "Renting"
label var parpay "Receives Parenting Payment"
label var childsupp "Receives child support"

* Fiscal: income tax paid = gross regular income - disposable regular income (individual), 2021-22 dollars
capture confirm variable cpi_2021_22_fy tifefp tifdip
if !_rc gen r_tax = ((tifefp - tifdip) * 100) / cpi_2021_22_fy if tifefp >= 0 & tifdip >= 0
else    gen r_tax = .
replace r_tax = 0 if r_tax < 0
gen r_netcontrib = r_tax - r_bnfapt
label var r_tax        "Income tax paid ($, 2022)"
label var r_netcontrib "Net contribution to government: tax minus transfers ($, 2022)"


/*========================================================================================================================
  STEP 2. Separation timing relative to PV, and interview gaps
  sepevent = actual separation at this interview (partner at the previous record, none or a different one now;
  widowhood excluded). The July 2024 'sep' variable looks ahead 1-2 waves, so we use the actual year here.
========================================================================================================================*/
sort id year
gen byte sepevent = link_partner_2 == 4
by id: gen byte gap = (year != year[_n-1] + 1) if _n > 1
gen byte sep_after_gap = sepevent == 1 & gap == 1
display as text "Separations recorded after a gap in interviews (could be spurious):"
tab sep_after_gap if sepevent == 1
by id: egen any_sep_nogap = max(sepevent == 1 & gap != 1)

bys id: egen sepyr1 = min(cond(sepevent == 1, year, .))
label var sepyr1 "Year of first observed separation"

gen pvyr_tmp = fdv_s if fdv_s > 0 & fdv_s < .
bys id: egen pvyr_s = max(pvyr_tmp)
drop pvyr_tmp

gen byte sep_before_tmp = sepevent == 1 & year < pvyr_s & pvyr_s < .
bys id: egen sep_before = max(sep_before_tmp)
drop sep_before_tmp

gen byte septime = .
replace septime = 1 if pvyr_s < . & sep_before == 1
replace septime = 2 if pvyr_s < . & septime == . & sepyr1 >= pvyr_s & sepyr1 <= pvyr_s + 3
replace septime = 3 if pvyr_s < . & septime == . & sepyr1 >  pvyr_s + 3 & sepyr1 < .
label define septime 1 "Separated before first PV" 2 "First separation 0-3 years after PV" 3 "First separation >3 years after PV", modify
label values septime septime
bys id: gen byte firstobs = _n == 1
display as text "Treated ever-separated women by timing of first separation:"
tab septime if firstobs == 1, missing


/*========================================================================================================================
  STEP 3. Timing of PV relative to separation, from levioq1-4 (replaces timingofassault.do)
  levioq1-4 mark the quarter(s) of the past year in which violence happened (q1 = 0-3 months ago ... q4 = 10-12).
  Only a value of 1 counts as marked; 0, negative codes and missing are treated as not marked. A PV report with no
  quarter marked has unknown timing, and is shown separately, never guessed.
  We take the EARLIEST episode in the year (highest quarter marked): its date lies between interview date - 3k months
  and interview date - 3(k-1) months.
  Separation window, in order of preference:
    (a) CPQ H15 'When did you stop living together with that former partner?' (prslfmt, prslfyr): asked of everyone
        who lived with a partner at the previous interview, married or cohabiting, so it gives the month for most;
    (b) month and year of a marital separation (mscmtsp, mscyrsp);
    (c) otherwise, the period between the previous and the current interview.
  As a second classification (pvtime_q), we compare the violence quarter with the quarter of the SCQ life event
  'separated from spouse or long-term partner' (lesepq1-4), which is in the same questionnaire and so on the same
  reference date. Both items ask when the event 'happened or started' and respondents mark one box.
  Classification of the first PV-while-partnered report for ever-separated treated women:
    1 Partner present at the PV interview (no separation that wave): violence while partnered
    2 Separation wave, violence definitely before separation
    3 Separation wave, ambiguous (windows overlap)
    4 Separation wave, violence definitely after separation (possibly by ex-partner, but not 'while partnered')
    5 Separation wave, timing unknown (no quarter marked)
========================================================================================================================*/
capture confirm numeric variable hhidate
if _rc gen double ivdate = date(hhidate, "DMY")
else   gen double ivdate = hhidate
format ivdate %td
sort id year
by id: gen double ivdate_prev = ivdate[_n-1] if _n > 1
format ivdate_prev %td

forval k = 1/4 {
	capture confirm variable levioq`k'
	if _rc gen byte levioq`k' = .
	gen byte vq`k' = levioq`k' == 1
}
gen byte kmax = .
forval k = 1/4 {
	replace kmax = `k' if vq`k' == 1 & dv == 1
}
gen double v_early = ivdate - kmax * 91.3 if kmax < .
gen double v_late  = ivdate - (kmax - 1) * 91.3 if kmax < .
format v_early v_late %td

display as text "PV reports: is the timing (levioq1-4) available?"
gen byte pv_timing_known = kmax < . if dv == 1
tab pv_timing_known if dv == 1, missing
tab pv_timing_known if dv == 1 & sepevent == 1, missing

gen double s_early = ivdate_prev if sepevent == 1
gen double s_late  = ivdate      if sepevent == 1
gen byte sepdate_src = 3 if sepevent == 1
capture confirm variable mscmtsp mscyrsp
if !_rc {
	replace s_early = mdy(mscmtsp, 1, mscyrsp) if sepevent == 1 & mscmtsp >= 1 & mscmtsp <= 12 & mscyrsp > 1900 & mscyrsp < .
	replace s_late  = cond(mscmtsp == 12, mdy(1, 1, mscyrsp + 1), mdy(mscmtsp + 1, 1, mscyrsp)) - 1 ///
		if sepevent == 1 & mscmtsp >= 1 & mscmtsp <= 12 & mscyrsp > 1900 & mscyrsp < .
	replace sepdate_src = 2 if sepevent == 1 & mscmtsp >= 1 & mscmtsp <= 12 & mscyrsp > 1900 & mscyrsp < .
}
capture confirm variable prslfmt prslfyr
if !_rc {
	replace s_early = mdy(prslfmt, 1, prslfyr) if sepevent == 1 & prslfmt >= 1 & prslfmt <= 12 & prslfyr > 1900 & prslfyr < 9000
	replace s_late  = cond(prslfmt == 12, mdy(1, 1, prslfyr + 1), mdy(prslfmt + 1, 1, prslfyr)) - 1 ///
		if sepevent == 1 & prslfmt >= 1 & prslfmt <= 12 & prslfyr > 1900 & prslfyr < 9000
	replace sepdate_src = 1 if sepevent == 1 & prslfmt >= 1 & prslfmt <= 12 & prslfyr > 1900 & prslfyr < 9000
}
format s_early s_late %td
label define sepdate_src 1 "CPQ month stopped living together" 2 "Marital separation month" 3 "Between interviews", modify
label values sepdate_src sepdate_src
display as text "Source of the separation date (separation waves):"
tab sepdate_src if sepevent == 1, missing

* Second classification from the SCQ separation life event (same questionnaire as the violence item)
gen byte smax = .
forval k = 1/4 {
	capture confirm variable lesepq`k'
	if !_rc replace smax = `k' if lesepq`k' == 1
}

gen byte pvtime_w = .
replace pvtime_w = 1 if year == pvyr_s & sepevent == 0
replace pvtime_w = 2 if year == pvyr_s & sepevent == 1 & kmax < . & v_late  <= s_early
replace pvtime_w = 4 if year == pvyr_s & sepevent == 1 & kmax < . & v_early >= s_late  & pvtime_w == .
replace pvtime_w = 3 if year == pvyr_s & sepevent == 1 & kmax < . & pvtime_w == .
replace pvtime_w = 5 if year == pvyr_s & sepevent == 1 & kmax == .
bys id: egen pvtime = max(pvtime_w)
drop pvtime_w
gen byte pvtq_w = .
replace pvtq_w = 1 if year == pvyr_s & sepevent == 0
replace pvtq_w = 2 if year == pvyr_s & sepevent == 1 & kmax < . & smax < . & kmax >  smax
replace pvtq_w = 3 if year == pvyr_s & sepevent == 1 & kmax < . & smax < . & kmax == smax
replace pvtq_w = 4 if year == pvyr_s & sepevent == 1 & kmax < . & smax < . & kmax <  smax
replace pvtq_w = 5 if year == pvyr_s & sepevent == 1 & (kmax == . | smax == .)
bys id: egen pvtime_q = max(pvtq_w)
drop pvtq_w
label define pvtime_q 1 "Partner present" 2 "Sep. wave: PV earlier quarter" 3 "Sep. wave: same quarter" 4 "Sep. wave: PV later quarter" 5 "Sep. wave: quarter unknown", modify
label values pvtime_q pvtime_q
label define pvtime 1 "Partner present" 2 "Sep. wave: PV before sep." 3 "Sep. wave: ambiguous" 4 "Sep. wave: PV after sep." 5 "Sep. wave: timing unknown", modify
label values pvtime pvtime
display as text "Ever-separated treated women: timing of first PV relative to separation"
tab pvtime if firstobs == 1 & pvyr_s < ., missing
display as text "Same, using the SCQ separation quarter:"
tab pvtime_q if firstobs == 1 & pvyr_s < ., missing
tab pvtime pvtime_q if firstobs == 1 & pvyr_s < ., missing


/*========================================================================================================================
  STEP 4. Cohort variables (0 = never-treated control; year of first PV for treated; missing = not used)
========================================================================================================================*/
* Main
gen g_sep   = fdv_s
gen g_nosep = fdv_n
trimwin g_sep
trimwin g_nosep

* Separation timing
gen g_sep_after  = g_sep
replace g_sep_after  = . if g_sep > 0 & g_sep < . & septime != 2          // treated who separate 0-3y after PV
gen g_sep_before = g_sep
replace g_sep_before = . if g_sep > 0 & g_sep < . & septime != 1          // treated who separated before PV
gen g_presep = .                                                          // only years after first separation
replace g_presep = 0     if fdv_s == 0 & sepyr1 < . & year >= sepyr1
replace g_presep = fdv_s if fdv_s > 0 & fdv_s < . & septime == 1 & year >= sepyr1
trimwin g_presep
gen g_all = fdv_p                                                         // all partnered women, no split
trimwin g_all

* Timing-only design (Fadlon and Nielsen style): ONLY women who eventually report PV while partnered. Women treated
* later are the controls for women treated earlier (csdid notyet). Pre-PV years are kept (not trimmed) so that
* later-treated women can serve as controls; post-window years are dropped.
gen g_sep_tronly = fdv_s if fdv_s > 0 & fdv_s < .
replace g_sep_tronly = . if g_sep_tronly < . & year > g_sep_tronly + $wina + 1
gen g_nosep_tronly = fdv_n if fdv_n > 0 & fdv_n < .
replace g_nosep_tronly = . if g_nosep_tronly < . & year > g_nosep_tronly + $wina + 1

* PV timing (STEP 3)
gen g_sep_noafter = g_sep
replace g_sep_noafter = . if g_sep > 0 & g_sep < . & pvtime == 4           // drop PV definitely after separation
gen g_sep_sure = g_sep
replace g_sep_sure = . if g_sep > 0 & g_sep < . & !inlist(pvtime, 1, 2)    // keep only PV definitely while partnered

gen g_sep_noafter_q = g_sep
replace g_sep_noafter_q = . if g_sep > 0 & g_sep < . & pvtime_q == 4        // SCQ-quarter version of spec 20

* Placebo event: first property crime while partnered, among ever-separated women who never report PV while partnered.
* Controls: ever-separated women with neither event. A property crime is a victimisation without (necessarily) a
* violent partner, so a much smaller effect than PV would support the domestic-violence interpretation.
gen byte pcm = 0
capture confirm variable lepcm
if !_rc replace pcm = lepcm == 2
gen pcm_tmp = year if pcm == 1 & link_partner < . & fdv_s == 0
bys id: egen pcm1 = min(pcm_tmp)
drop pcm_tmp
gen g_sep_pcm = .
replace g_sep_pcm = 0    if fdv_s == 0 & pcm1 == .
replace g_sep_pcm = pcm1 if fdv_s == 0 & pcm1 < .
trimwin g_sep_pcm

* Partnered at the PV interview only (stricter than July 2024, which also counts the year a partnership ends)
gen pvcur_tmp = year if dv == 1 & hhpxid != "" & fdv_s < .
bys id: egen pvcur1 = min(pvcur_tmp)
drop pvcur_tmp
gen g_sep_cur = .
replace g_sep_cur = 0      if fdv_s == 0
replace g_sep_cur = pvcur1 if fdv_s > 0 & fdv_s < . & pvcur1 < .
trimwin g_sep_cur

* Anticipation: re-date treatment one year earlier, so effects are measured relative to g-2
gen g_sep_ant = g_sep
replace g_sep_ant = g_sep - 1 if g_sep > 0 & g_sep < .
gen g_nosep_ant = g_nosep
replace g_nosep_ant = g_nosep - 1 if g_nosep > 0 & g_nosep < .

* Placebo in time: pretend PV happened 3 years earlier and use only years before the real PV
gen g_sep_plac = g_sep
replace g_sep_plac = g_sep - 3 if g_sep > 0 & g_sep < .
replace g_sep_plac = . if g_sep > 0 & g_sep < . & year >= g_sep

* Alternative windows
gen g_sep_w33 = fdv_s
trimwin g_sep_w33 3 2
gen g_sep_w56 = fdv_s
trimwin g_sep_w56 5 5

* Heterogeneity (treated subsets; all controls kept). Characteristics measured in the last year before PV.
gen gyear = .
replace gyear = fdv_s if fdv_s > 0 & fdv_s < .
replace gyear = fdv_n if fdv_n > 0 & fdv_n < .
gen byte trt_any = gyear < .
gen byte everS = fdv_s < .
sort id year
gen byte pre = year < gyear if trt_any == 1
by id: gen byte lastpre = pre == 1 & (_n == _N | pre[_n+1] != 1)
foreach v in ftemp age $childvar belowy11 {
	gen b_tmp = `v' if lastpre == 1
	bys id: egen base_`v' = max(b_tmp)
	drop b_tmp
}
gen byte het_ftpre   = base_ftemp == 1
gen byte het_young   = base_age < 30
gen byte het_mid     = base_age >= 30 & base_age < 45
gen byte het_old     = base_age >= 45 & base_age < .
gen byte het_kids    = base_$childvar == 1
gen byte het_lowed   = base_belowy11 == 1
gen byte het_repeat  = tdv_p > 1 & tdv_p < .
foreach h in ftpre young mid old kids lowed repeat {
	gen g_sep_`h'1 = g_sep
	replace g_sep_`h'1 = . if g_sep > 0 & g_sep < . & het_`h' != 1
	gen g_sep_`h'0 = g_sep
	replace g_sep_`h'0 = . if g_sep > 0 & g_sep < . & het_`h' != 0
}

display as text _n "Numbers of women by specification (decide which checks have enough power):"
foreach g in g_sep g_sep_pcm g_sep_noafter_q g_nosep g_sep_tronly g_nosep_tronly g_sep_after g_sep_before g_presep g_all g_sep_noafter g_sep_sure g_sep_cur ///
	g_sep_plac g_sep_ftpre1 g_sep_ftpre0 g_sep_young1 g_sep_mid1 g_sep_old1 g_sep_kids1 g_sep_kids0 g_sep_repeat1 {
	countg `g'
}


/*========================================================================================================================
  STEP 5. Weights
  (a) w_rw: never-separated treated women reweighted by p/(1-p) to look like ever-separated treated women in the
      last year before PV (Ortiz-Villavicencio and Sant'Anna, 2025, use the same idea in their DR triple difference).
  (b) w_hilda: HILDA SCQ population weight averaged over each woman's years (constant within person, as csdid needs).
========================================================================================================================*/
capture noisily logit everS age age_2 belowy11 $childvar ftemp nilf i.hhstate if lastpre == 1
if _rc logit everS age age_2 belowy11 $childvar ftemp nilf if lastpre == 1
predict ps_sep if lastpre == 1, pr
gen w_tmp = ps_sep / (1 - ps_sep) if lastpre == 1 & everS == 0
quietly summarize w_tmp, detail
replace w_tmp = r(p99) if w_tmp > r(p99) & w_tmp < .
quietly summarize w_tmp
replace w_tmp = w_tmp / r(mean)
bys id: egen w_rw = max(w_tmp)
replace w_rw = 1 if w_rw == .
drop w_tmp
display as text "Balance before PV, treated women, unweighted then reweighted (everS 1 = ever-separated):"
tabstat age belowy11 $childvar ftemp nilf if lastpre == 1, by(everS) statistics(mean) nototal
tabstat age belowy11 $childvar ftemp nilf if lastpre == 1 [aw = w_rw], by(everS) statistics(mean) nototal

* 13 Dec 2026: mean_hhwtsc is never created (its code is commented out above), so the SCQ cross-section weight
* hhwtsc is averaged directly, over the years in which it is positive (zero = no SCQ in that wave).
bys id: egen w_hilda = mean(cond(hhwtsc > 0, hhwtsc, .))
replace w_hilda = . if w_hilda <= 0

* Shares of each population ever reporting PV while partnered (p_s, p_n in the paper)
quietly summarize trt_any if firstobs == 1 & everS == 1
global p_s = r(mean)
quietly summarize trt_any if firstobs == 1 & fdv_n < .
global p_n = r(mean)
display as result "Share ever reporting PV while partnered: ever-separated = $p_s ; never-separated = $p_n"


/*========================================================================================================================
  STEP 6. Sample construction and pre-event descriptive statistics (Tables A1 and A2 in the paper)
========================================================================================================================*/
preserve
capture postclose samp
postfile samp str60 stage long women using samplecounts, replace
egen _t = tag(id)
quietly count if _t == 1
post samp ("Women in analysis file") (r(N))
drop _t
egen _t = tag(id) if use_p == 1
quietly count if _t == 1
post samp ("Ever partnered (use_p)") (r(N))
drop _t
egen _t = tag(id) if fdv_s < .
quietly count if _t == 1
post samp ("  Ever separated") (r(N))
drop _t
egen _t = tag(id) if fdv_n < .
quietly count if _t == 1
post samp ("  Never separated") (r(N))
drop _t
egen _t = tag(id) if fdv_s > 0 & fdv_s < .
quietly count if _t == 1
post samp ("    Ever separated, PV while partnered") (r(N))
drop _t
egen _t = tag(id) if fdv_n > 0 & fdv_n < .
quietly count if _t == 1
post samp ("    Never separated, PV while partnered") (r(N))
drop _t
egen _t = tag(id) if g_sep > 0 & g_sep < .
quietly count if _t == 1
post samp ("    Ever separated, treated, in event window") (r(N))
drop _t
egen _t = tag(id) if g_nosep > 0 & g_nosep < .
quietly count if _t == 1
post samp ("    Never separated, treated, in event window") (r(N))
drop _t
postclose samp
restore

* Pre-event means: treated women in the last pre-PV year; controls over all their years
preserve
gen cell = .
replace cell = 1 if everS == 1 & lastpre == 1
replace cell = 2 if fdv_s == 0
replace cell = 3 if fdv_n > 0 & fdv_n < . & lastpre == 1
replace cell = 4 if fdv_n == 0
label define cell 1 "Ever sep: treated (pre-PV)" 2 "Ever sep: control" 3 "Never sep: treated (pre-PV)" 4 "Never sep: control", modify
label values cell cell
keep if cell < .
collapse (mean) age belowy11 $childvar ftemp ptemp nilf unemp hrs r_wage r_hifdip_eq r_bnfapt ghmh (count) n = id, by(cell)
export excel using "table_descriptives.xlsx", firstrow(variables) replace
list, noobs
restore


/*========================================================================================================================
  STEP 7. Attrition: does PV predict leaving the survey? (If yes, report it and consider weights.)
========================================================================================================================*/
sort id year
by id: gen byte attrit = (_n == _N) & year < 2022
* v23: report average marginal effects (percentage-point change in the probability of leaving), not odds ratios.
capture noisily logit attrit dv age age_2 belowy11 $childvar i.hhstate if fdv_s < ., vce(cluster id)
capture noisily margins, dydx(dv) post
capture noisily estimates store attr_s
capture noisily logit attrit dv age age_2 belowy11 $childvar i.hhstate if fdv_n < ., vce(cluster id)
capture noisily margins, dydx(dv) post
capture noisily estimates store attr_n
* Linear probability model as a check (same specification)
capture noisily regress attrit dv age age_2 belowy11 $childvar i.hhstate if fdv_s < ., vce(cluster id)
capture noisily estimates store lpm_s
capture noisily regress attrit dv age age_2 belowy11 $childvar i.hhstate if fdv_n < ., vce(cluster id)
capture noisily estimates store lpm_n
capture noisily esttab attr_s attr_n lpm_s lpm_n using "attrition.rtf", se keep(dv) ///
	mtitles("AME ever-sep" "AME never-sep" "LPM ever-sep" "LPM never-sep") ///
	star(* 0.10 ** 0.05 *** 0.01) replace



* Save shares reporting PV (for the Wald step) and the analysis data for the parallel parts
preserve
clear
set obs 1
gen p_s = $p_s
gen p_n = $p_n
save pshares, replace
restore
compress
save "`newdatadir'\analysis_main", replace
log close sepchecks
