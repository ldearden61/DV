import re,sys
pre_extra=open('pre_extra.tex',encoding='utf-8').read()
body=open(sys.argv[1],encoding='utf-8').read()
paras=body.split('\n\n',1)
title=paras[0]; rest=paras[1]
k=rest.index('\nDraft for submission')
body='\\begin{center}\n{\\Large '+title+'}\n\\end{center}\n\n\\begin{center}\n'+rest[:k]+'\n\\end{center}\n'+rest[k:]
def tab(m):
    n=len(m.group(1))
    return '{\\small\\setlength{\\tabcolsep}{4pt}\\setlength{\\ycolw}{%.3f\\linewidth}\n\\begin{longtable}[]{@{}L%s@{}}'%((0.70-0.025*n)/n,'Y'*n)
body,nt=re.subn(r'\\begin\{longtable\}\[\]\{@\{\}l(c+)@\{\}\}',tab,body)
body=body.replace('\\end{longtable}','\\end{longtable}\n}')
assert body.count('\\begin{longtable}')==nt
open('paper.tex','w',encoding='utf-8').write(pre_extra+'\\begin{document}\n'+body+'\n\\end{document}\n')
print('tables',nt)
