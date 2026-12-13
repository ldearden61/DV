import re,subprocess,sys
src=sys.argv[1]; out=sys.argv[2]
t=open(src,encoding='utf-8').read()
t=re.sub(r'<!--.*?-->\n*','',t,count=1,flags=re.S)
# placeholders -> tokens
vals=[]
def ph(m):
    key=m.group(1).strip()
    vals.append(key); return 'ZZVAL%dZZ'%(len(vals)-1)
t=re.sub(r'\{\{([^=}]+)=[^}]*\}\}',ph,t)
# drafting notes -> raw latex
t,nd=re.subn(r'\[((?:\\\[|\\\]|[^\[\]])*)\]\{custom-style="Drafting note"\}',r'`\\drafting{`{=latex}\1`}`{=latex}',t)
# combining marks
t=t.replace('M̄','$\\bar{M}$')
t=re.sub('(\\w)̄',lambda m:'$\\bar{%s}$'%m.group(1),t)
t=re.sub('(\\w)̂',lambda m:'$\\hat{%s}$'%m.group(1),t)
open('body.md','w',encoding='utf-8').write(t)
body=subprocess.run(['pandoc','body.md','-f','markdown','-t','latex','--wrap=none','--columns=100000'],capture_output=True,text=True,check=True).stdout
body=re.sub(r'ZZVAL(\d+)ZZ',lambda m:'\\val{%s}'%vals[int(m.group(1))],body)
body=body.replace('./media/','media/')
open(out,'w',encoding='utf-8').write(body)
print('placeholders',len(vals),'drafting notes',nd, 'leftover tokens',body.count('ZZVAL'))
