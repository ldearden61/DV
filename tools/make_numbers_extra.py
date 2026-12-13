# Builds Reports/numbers_extra.csv: every number in paper.tex that is not already in numbers.csv.
# Sources: part10.log (event studies), part4.log (imputation), cohab_results_C.xlsx + sepchecks_C.log (partnership-dated),
# table1_pv_waves.xlsx / table1_p.xlsx (Table 1), table2_descriptives.xlsx (Table 2), wald_dv.xlsx, samplecounts.xlsx,
# prep.log (timing of violence, person-years) and numbers.csv (derived shares and ranges).
import re,csv,math,sys
import pandas as pd
R=sys.argv[1] if len(sys.argv)>1 else '/mnt/user-data/uploads/HILDA/Reports/'
OUT=sys.argv[2] if len(sys.argv)>2 else R+'numbers_extra.csv'
PP={'ftemp','nilf','emp','ptemp','unemp','mhi5_poor','parpay','childsupp','rent','k10_high'}
MONEY={'r_wage','r_hifdip_eq','r_hifefp_eq','r_bnfapt','r_netcontrib','r_tax','r_famadjtaxy'}
def neg(s):
    if s.startswith('-'): s='−'+s[1:]
    if re.fullmatch(r'−0(\.0+)?',s): s=s[1:]
    return s
def pz(b,se): return math.erfc(abs(b/se)/math.sqrt(2)) if se and se==se and se>0 else None
def stars(p): return '' if p is None else '***' if p<0.01 else '**' if p<0.05 else '*' if p<0.10 else ''
def pfmt(p): return '' if p is None or p!=p else ('< 0.001' if p<0.001 else '= %.3f'%p)
def num(x,o):
    if o in PP: s='%.1f'%(100*x)
    elif o in MONEY: s='{:,.0f}'.format(x)
    elif o in ('hrs','hours'): s='%.2f'%x
    elif o=='losat': s='%.2f'%x
    else: s='%.1f'%x
    return neg(s)
def sefmt(x,o):
    if o in PP: return '%.1f'%(100*x)
    if o in MONEY: return '{:,.0f}'.format(x)
    if o in ('hrs','hours','losat'): return '%.2f'%x
    return '%.1f'%x
rows=[]; seen=set()
def put(key,f,e,s='',p=''):
    if key in seen: raise SystemExit('duplicate key '+key)
    seen.add(key); rows.append(dict(key=key,formatted=f,est=e,sefmt=s,p=p))
def add(key,b,se,o,p=None):
    if p is None: p=pz(b,se)
    e=num(b,o); s=sefmt(se,o) if se==se and se is not None and se>0 else ''
    put(key,e+(stars(p) if s else '')+(' (%s)'%s if s else ''),e,s,pfmt(p) if s else '')
def txt(key,val): put(key,val,val)
def p2(x): return '< 0.01' if x<0.005 else '%.2f'%x
def p2eq(x): return '< 0.01' if x<0.005 else '= %.2f'%x
# ---- numbers.csv (already in the paper via 23_latex) for derived numbers
N=pd.read_csv(R+'numbers.csv',dtype={'key':str})
V=dict(zip(N.key,pd.to_numeric(N.value,errors='coerce'))); NT=dict(zip(N.key,pd.to_numeric(N.n_treated,errors='coerce')))
F=dict(zip(N.key,N.est))
# ---- A. event studies (part10.log)
L=open(R+'part10.log',encoding='utf-8',errors='replace').read().replace('\r','').split('\n')
for i,l in enumerate(L):
    m=re.match(r'=== (\w+) (sep|nosep): Pre_avg',l)
    if not m: continue
    o,g=m.group(1),m.group(2); gg='s' if g=='sep' else 'n'
    t=(l.rstrip()+L[i+1][2:].strip()) if L[i+1].startswith('>') else l
    pj=float(re.search(r'leads\s*p\s*=\s*([0-9.]+)',t).group(1))
    txt('es_%s_%s_pj'%(gg,o),p2(pj)); txt('es_%s_%s_pjeq'%(gg,o),p2eq(pj))
    for j in range(i+1,i+40):
        mm=re.match(r'\s+(Pre_avg|Post_avg|Tm\d|Tp\d) \|\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)',L[j])
        if mm:
            nm={'Pre_avg':'pre','Post_avg':'post'}.get(mm.group(1),mm.group(1).replace('Tm','m').replace('Tp','p'))
            add('es_%s_%s_%s'%(gg,o,nm),float(mm.group(2)),float(mm.group(3)),o,float(mm.group(5)))
        if L[j].startswith('---') and j>i+20: break
# ---- B. imputation (part4.log)
L=open(R+'part4.log',encoding='utf-8',errors='replace').read().replace('\r','').split('\n')
imp={}
for i,l in enumerate(L):
    m=re.match(r'=== IMPUTATION: (\w+) \((sep|nosep)\) ===',l)
    if not m: continue
    o,g=m.group(1),m.group(2); gg='s' if g=='sep' else 'n'
    for j in range(i+1,i+30):
        mm=re.match(r'\s+(tau\d|pre\d) \|\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)',L[j])
        if mm:
            b,se,p=float(mm.group(2)),float(mm.group(3)),float(mm.group(5))
            add('imp_%s_%s_%s'%(gg,o,mm.group(1)),b,se,o,p); imp.setdefault((gg,o),[]).append((mm.group(1),b,p))
        if L[j].startswith('=== IMPUTATION'): break
for gg in ('s','n'):
    pre=[(o,p) for (g,o),v in imp.items() if g==gg for k,b,p in v if k.startswith('pre')]
    txt('imp_%s_npre'%gg,str(len(pre))); txt('imp_%s_nsigpre'%gg,str(sum(p<0.05 for o,p in pre)))
    ns=sum(p<0.05 for o,p in pre); txt('imp_%s_nsigpre_txt'%gg,'None' if ns==0 else str(ns))
    for (g,o),v in imp.items():
        if g!=gg: continue
        txt('imp_%s_%s_minp'%(gg,o),'%.2f'%min(p for k,b,p in v if k.startswith('pre')))
        taus=[b for k,b,p in v if k.startswith('tau')]
        txt('imp_%s_%s_min'%(gg,o),num(min(taus),o)); txt('imp_%s_%s_max'%(gg,o),num(max(taus),o))
        t14=[b for k,b,p in v if k in ('tau1','tau2','tau3','tau4')]
        txt('imp_%s_%s_min14'%(gg,o),num(min(t14),o)); txt('imp_%s_%s_max14'%(gg,o),num(max(t14),o))
# ---- C. partnership-dated (cohab_results_C.xlsx, sepchecks_C.log)
c=pd.read_excel(R+'cohab_results_C.xlsx')
for (v,o),d in c.groupby(['version','outcome'],sort=False):
    b=dict(zip(d.e,d.b)); s=dict(zip(d.e,d.se))
    for e in b:
        if e==-1: continue
        if e==-98: txt('ch_%s_%s_pj'%(v,o),p2(b[e])); txt('ch_%s_%s_pjeq'%(v,o),p2eq(b[e])); continue
        nm={99:'post',-99:'pre'}.get(e,('m%d'%-e) if e<0 else 'p%d'%e)
        add('ch_%s_%s_%s'%(v,o,nm),b[e],s[e],o)
    post=[b[e] for e in (1,2,3,4) if e in b]
    if post: txt('ch_%s_%s_min14'%(v,o),num(min(post),o)); txt('ch_%s_%s_max14'%(v,o),num(max(post),o))
    if all(e in b for e in (-4,-3,-2,99)):
        txt('ch_%s_%s_vs4'%(v,o),num(b[99]-(b[-4]+b[-3]+b[-2]+0)/4,o))
L=open(R+'sepchecks_C.log',encoding='utf-8',errors='replace').read()
txt('ch_n_abusive','{:,}'.format(int(re.findall(r'abusive spells = (\d+)',L)[-1])))
txt('ch_n_control','{:,}'.format(int(re.findall(r'control spells = (\d+)',L)[-1])))
# ---- D. Table 2 (weighted means of treated women in the year before PV and of controls)
t=pd.read_excel(R+'table2_descriptives.xlsx',header=None)
cols={1:'st',2:'sc',3:'nt',4:'nc'}
rk={'age':'age','belowy11':'lowed','Has dependent child':'kids','Full-time':'ft','Part-time':'pt','Unemployed':'unemp','Not in labour':'nilf','Usual hours':'hrs','Wages':'wage','Equivalised':'hhdisp','Australian public':'transfers','SF-36':'ghmh'}
T2={}; SD={}
for i in range(3,len(t)):
    lab=str(t.iloc[i,0]); k=[v for kk,v in rk.items() if lab.startswith(kk)]
    if not k: continue
    k=k[0]
    for c_,cc in cols.items():
        cell=str(t.iloc[i,c_]); m=float(cell.split(' ')[0]); sd=float(re.search(r'\(([0-9.]+)\)',cell).group(1))
        T2[(cc,k)]=m; SD[(cc,k)]=sd
        if k in ('wage','hhdisp','transfers'): s='{:,.0f}'.format(m)
        elif k in ('age','hrs','ghmh'): s='%.1f'%m
        else: s='%.3f'%m
        txt('t2_%s_%s'%(cc,k),s)
        if k not in ('wage','hhdisp','transfers','age','hrs','ghmh'):
            txt('t2_%s_%s_pct'%(cc,k),'%.0f'%(100*m)); txt('t2_%s_%s_pc1'%(cc,k),'%.1f'%(100*m))
        if k=='ghmh': txt('t2_%s_ghmh_sd'%cc,'%.1f'%sd)
# person-years (unweighted) from prep.log
P=open(R+'prep.log',encoding='utf-8',errors='replace').read().replace('\r','')
for cnum,cc in ((1,'st'),(2,'sc'),(3,'nt'),(4,'nc')):
    m=re.search(r'replace cell = %d if[^\n]*\n\(([0-9,]+) real changes'%cnum,P)
    txt('t2_%s_py'%cc,m.group(1))
# ---- E. Table 1: weighted column percentages; unweighted counts from table1_p.xlsx
t=pd.read_excel(R+'table1_pv_waves.xlsx',header=None)
for i in range(4,len(t)):
    k=str(t.iloc[i,0]).strip()
    for c_,cc in {1:'s',2:'n',3:'all'}.items():
        txt('t1_%s_%s'%(cc,k),re.search(r'\(([0-9.]+)%\)',str(t.iloc[i,c_])).group(1))
txt('t1_test',str(t.iloc[4,4]).replace('<','< '))
for c_,cc in {1:'s',2:'n',3:'all'}.items():
    txt('t1_%s_wshare'%cc,re.search(r'\(([0-9.]+)%\)',str(t.iloc[2,c_])).group(1))
for c_,cc in {1:'s',2:'n'}.items():
    pc=float(re.search(r'\(([0-9.]+)%\)',str(t.iloc[4,c_])).group(1))
    txt('t1_%s_any'%cc,'%.1f'%(100-pc))
    two=sum(float(re.search(r'\(([0-9.]+)%\)',str(t.iloc[i,c_])).group(1)) for i in range(6,len(t)))
    txt('t1_%s_two'%cc,'%.1f'%two)
u=pd.read_excel(R+'table1_p.xlsx',header=None)
for c_,cc in {1:'s',2:'n',3:'all'}.items():
    txt('t1u_%s_N'%cc,str(u.iloc[2,c_]).split(' ')[0])
# ---- F. Wald decomposition
w=pd.read_excel(R+'wald_dv.xlsx')
pct={}
for _,r in w.iterrows():
    if r.ratio_n==r.ratio_n:
        txt('wald_ratio_n_%s'%r.outcome,'%.2f'%r.ratio_n); txt('wald_ratio_nrw_%s'%r.outcome,'%.2f'%r.ratio_nrw)
        pct[r.outcome]=100*(r.ratio_n-1); txt('wald_pct_%s'%r.outcome,'%.0f'%pct[r.outcome])
ps,pn=float(w.ps[0]),float(w.pn[0])
txt('wald_cs','%.2f'%(ps/(ps-pn))); txt('wald_cn','%.2f'%(pn/(ps-pn)))
sel=[pct[o] for o in ('ftemp','nilf','hrs','r_wage','r_hifdip_eq','r_bnfapt') if o in pct]
txt('wald_pct_min','%.0f'%min(sel)); txt('wald_pct_max','%.0f'%max(sel))
sel2=[pct[o] for o in ('nilf','hrs','r_wage','r_hifdip_eq','r_bnfapt') if o in pct]
txt('wald_pct_min_noft','%.0f'%min(sel2)); txt('wald_pct_max_noft','%.0f'%max(sel2))
# ---- G. sample counts
s=pd.read_excel(R+'samplecounts.xlsx')
names=['all','partnered','sep','nosep','sep_pv','nosep_pv','sep_tr','nosep_tr']
S={nm:int(r.women) for nm,(_,r) in zip(names,s.iterrows())}
for nm,v in S.items(): txt('sc_'+nm,'{:,}'.format(v))
txt('sc_sep_ctrl','{:,}'.format(S['sep']-S['sep_tr'])); txt('sc_nosep_ctrl','{:,}'.format(S['nosep']-S['nosep_tr']))
txt('sc_sep_pvshare','%.1f'%(100*S['sep_pv']/S['sep'])); txt('sc_nosep_pvshare','%.1f'%(100*S['nosep_pv']/S['nosep']))
txt('sc_sep_share','%.1f'%(100*S['sep']/S['partnered']))
# ---- H. timing of first PV relative to separation (prep.log)
def tabcount(label):
    return int(re.search(r'\n\s*'+re.escape(label)+r' \|\s+(\d+)',P).group(1))
tm={'present':tabcount('Partner present'),'before':tabcount('Sep. wave: PV before sep.'),'amb':tabcount('Sep. wave: ambiguous'),
    'after':tabcount('Sep. wave: PV after sep.'),'unk':tabcount('Sep. wave: timing unknown')}
tot=sum(tm.values())
for k,v in tm.items(): txt('tm_'+k,'{:,}'.format(v))
txt('tm_total','{:,}'.format(tot)); txt('tm_notpresent','{:,}'.format(tot-tm['present']))
txt('tm_present_pct','%.0f'%(100*tm['present']/tot))
m=re.search(r'Sep\. wave: PV before\s+\|\s+0\s+(\d+)\s+(\d+)\s+(\d+)',P); txt('tm_before_qearlier',m.group(1)); txt('tm_before_qlater',m.group(3))
m=re.search(r'Sep\. wave: PV after s\s+\|\s+0\s+(\d+)\s+(\d+)\s+(\d+)',P); txt('tm_after_qearlier',m.group(1)); txt('tm_after_qlater',m.group(3))
# ---- I. derived from numbers.csv
pre={'ftemp':('ft',100),'nilf':('nilf',100),'hrs':('hrs',1),'r_wage':('wage',1),'r_hifdip_eq':('hhdisp',1),'r_bnfapt':('transfers',1)}
for o,(k,sc_) in pre.items():
    for g,cc in (('s01','st'),('s02','nt')):
        txt('pct_%s_%s'%(g,o),'%.0f'%(100*abs(V['%s_%s'%(g,o)])/T2[(cc,k)]))
txt('pct_imp_s_ghmh_sd','%.2f'%(abs([b for k,b,p in imp[('s','ghmh')] if k=='tau0'][0])/SD[('st','ghmh')]))
def r1000(x): return '{:,.0f}'.format(round(x/1000)*1000)
txt('fisc5_s',r1000(5*abs(V['s01_r_netcontrib']))); txt('fisc5_dv',r1000(5*abs(V['dvn_r_netcontrib'])))
txt('taxabsorb_pct','%.0f'%(100*(abs(V['s01_r_hifefp_eq'])-abs(V['s01_r_hifdip_eq']))/abs(V['s01_r_hifefp_eq'])))
txt('gross_vs_wage_ratio','%.1f'%(abs(V['s01_r_hifefp_eq'])/abs(V['s01_r_wage'])))
txt('wage_vs_hhdisp_ratio','%.1f'%(abs(V['s01_r_hifdip_eq'])/abs(V['s01_r_wage'])))
for k in ('kids0','kids1'):
    txt('trshare_%s'%k,'%.0f'%(100*V['s54_%s_r_bnfapt'%k]/abs(V['s54_%s_r_wage'%k])))
for o in ('ftemp','r_hifdip_eq'):
    txt('ratio_s13_%s'%o,'%.0f'%(100*V['s13_'+o]/V['s01_'+o]))
specs=['01','10','13','14','15','20','21','22','23','30','31','32','33','35','36','37','38','39']
ft=[V['s%s_ftemp'%x] for x in specs if 's%s_ftemp'%x in V]
txt('rob_n',str(len(ft))); txt('rob_ft_min',num(min(ft),'ftemp')); txt('rob_ft_max',num(max(ft),'ftemp'))
for x in ('01','02','10','12','13','14','15','15n','20','21','22','23','39','40','41'):
    if 's%s_ftemp'%x in NT and NT['s%s_ftemp'%x]==NT['s%s_ftemp'%x]: txt('nt_s%s'%x,'{:,}'.format(int(NT['s%s_ftemp'%x])))
txt('nt_drop20','{:,}'.format(int(NT['s01_ftemp']-NT['s20_ftemp'])))
with open(OUT,'w',encoding='utf-8',newline='') as f:
    wr=csv.DictWriter(f,fieldnames=['key','formatted','est','sefmt','p']); wr.writeheader(); wr.writerows(rows)
print(len(rows),'rows ->',OUT)
