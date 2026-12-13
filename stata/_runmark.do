* _runmark.do (13 Dec 2026). Used by Master_final.do: runs one do-file in a batch Stata session, then writes
* Reports\done_<name>.txt so the master knows it has finished (with the return code: 0 means no error).
args name
cd "C:\Users\lorraine_d\Dropbox\HILDA\Reports"
capture noisily do "C:\Users\lorraine_d\Dropbox\HILDA\Dofiles\\`name'.do"
local rc = _rc
cd "C:\Users\lorraine_d\Dropbox\HILDA\Reports"
tempname fh
file open `fh' using "done_`name'.txt", write replace
file write `fh' "`name' finished `c(current_date)' `c(current_time)', return code `rc'" _n
file close `fh'
exit, STATA clear
