from kit import *
s=Place('thorn',51,14,42); X,Y,out,n=s.X,s.Y,s.out,s.n; cx,cy=s.cx,s.cy
mats({'g1':'#2c2a36','g2':'#24222d','g3':'#383444','g4':'#1a1922','m1':'#29473f','m2':'#1f3833','m3':'#3b6152','m4':'#4f7c62','lf1':'#7c2438','lf2':'#5a1b30','lf3':'#a03a40','lf4':'#6b3a5c','lf5':'#8c5a3a','v1':'#4a3038','v2':'#38242e','v3':'#5e3f44','v4':'#2a1c26','tn':'#c9b48c','tn2':'#9a8462','bn':'#d6ccb0','bn2':'#aca084','cap1':'#6a4a8e','cap2':'#8b66ae','stm':'#b9a9c0','fz':'#2f5648'})
mat('ac1','#6fbf34',.30); mat('ac2','#3f8f2a',.22); mat('ac3','#b6ee6a',.6); mat('br','#ff8a2a',1.2); mat('br2','#ffb85a',1.4); mat('gl','#7df0d0',1.1); mat('eye','#ff5a30',1.6)
H=40+(n(120,1)-.5)*20+(n(34,2)-.5)*9+(n(9,3)-.5)*3+(s.dith-.5); v=n(26,4)*.5+n(7,5)*.3+s.dith*.2; T=pick(np.clip(v,0,.99),('g4','g2','g2','g1','g1','g3'))
ms=n(58,6)*.6+n(13,7)*.4; mo=ms>.47; T=np.where(mo,pick(np.clip((ms-.47)*3+s.dith*.4,0,.99),('m2','m2','m1','m1','m3','m4')),T); H=np.where(mo,H+1.5+n(5,8)*2.5,H)
hole=n(88,9)*.7+n(24,10)*.3+np.clip((-out-55)/60,0,1)*.4+np.exp(-((X-cx)**2/110**2+(Y-216)**2/110**2))*.4                     # acid only along the edges, and none at the way in
LIVE=s.spots((-.20,-.12),(.22,-.16),(-.24,.22),(.20,.22),(0,.04))            # her briars, which the game draws
for x,y in LIVE+s.spots((-.46,-.10),(.46,.06),(.46,-.30)): hole=hole+.3*np.exp(-(((X-x)/52)**2+((Y-y)/42)**2)**2)
s.wet=ac=(hole<.36)&(out<20); lip=(hole<.395)&~ac&(out<24)
H=np.where(ac,31,np.where(lip,H-4,H)); T=np.where(ac,pick(np.clip(n(20,11)*.7+s.dith*.25,0,.99),('ac2','ac2','ac1','ac2','ac1','ac3')),np.where(lip,pick(s.dith,('g4','v4','ac2')),T))
wall=np.clip((out-6)/60,0,1); H=H+wall*np.where(Y>cy,70,26)*(.5+n(50,12)*.8)
s.land(H,T,np.where(n(12,13)>.5,M['g4'],M['v4']))
for x,y in s.pts(70,ac*1.,gap=60): s.light((x,y,44),'#7be04a',95,.7)
keep=np.ones((s.nx,s.ny)); 
for x,y in LIVE: keep[(abs(X-x)<46)&(abs(Y-y)<36)]=0
# leaves, seasons deep
@s.loose
def undergrowth():
    for x,y in s.pts(26000,np.clip((n(44,15)*.7+n(12,16)*.3-.36)*5,0,1)*(~ac)):
        a=s.r.uniform(0,6.3); L=s.r.uniform(1.8,3.6); z=s.at(x,y)+s.r.uniform(.4,2); s.bar((x,y,z),(x+math.cos(a)*L,y+math.sin(a)*L,z+s.r.uniform(-.3,1.2)),s.r.uniform(.8,1.3),('lf1','lf2','lf2','lf3','lf4','lf5')[int(s.r.integers(6))],mode=1)
    for x,y in s.pts(700,mo*keep*(~ac)*.8,gap=15)[:190]:
        for i in range(int(s.r.integers(2,6))):
            p=(x+s.r.normal(0,5),y+s.r.normal(0,4)); z=s.at(*p); h=s.r.uniform(3,10); s.bar((*p,z-1),(*p,z+h),.9,'stm'); s.blob((*p,z+h),(h*.42+1.2,h*.42+1.2,h*.24+.8),('cap1','cap2') if x%3>1 else 'gl',cut=(-9,9,-9,9,-.3,9))
    for x,y in s.pts(6500,mo*(~ac)*keep*.8,gap=7):
        k=s.r.random(); z=s.at(x,y)
        for i in range(5): a=i*1.256+x; s.bar((x,y,z),(x+math.cos(a)*5,y+math.sin(a)*5,z+3+3*k),.75,('m3','m4','fz')[i%3],r2=.4,mode=1)
# the briar: runs through all of it, in and out of the ground
def vine(P,r,berry=.12,arch=0,th=1.):
    C,Rr=smooth(P,[r*q for q in np.linspace(1,.45,len(P))],max(10,int(sum(np.linalg.norm(np.subtract(P[i+1],P[i])) for i in range(len(P)-1))/5)))
    for i in range(len(C)-1):
        s.bar(C[i],C[i+1],Rr[i],('v1','v2','v3','v2'),r2=Rr[i+1],sc=4)
        if i%2==0:
            d=C[i+1]-C[i]; d/=np.linalg.norm(d)+1e-6; o=np.cross(d,s.r.normal(0,1,3)); o/=np.linalg.norm(o)+1e-6; o[2]=abs(o[2]); L=(3+Rr[i]*1.5)*th; s.bar(C[i]+o*Rr[i]*.6,C[i]+o*(Rr[i]+L)+d*L*.5,max(.8,Rr[i]*.38),'tn2',r2=.4); s.bar(C[i]+o*(Rr[i]+L*.6)+d*L*.3,C[i]+o*(Rr[i]+L)+d*L*.5,.7,'tn',r2=.4)
        if s.r.random()<berry: s.blob(C[i]+(s.r.normal(0,3),-Rr[i],Rr[i]+1),1.9,'br' if s.r.random()<.7 else 'br2')
def low(x,y,a,k,r,**kw):
    P=[]
    for i in range(k):
        P.append((x,y,s.at(x,y)+(r*.5 if i%3 else r*1.5+s.r.uniform(1,7)))); a+=s.r.normal(0,.55); x+=math.cos(a)*26; y+=math.sin(a)*22
        if not(6<x<s.nx-6 and 6<y<s.ny-6) or keep[int(x),int(y)]==0: break
    if len(P)>2: vine(P,r,**kw)
for x,y in s.pts(900,(out<30)*np.clip(n(70,20)*3-1.0,0,1)*keep,gap=36)[:95]: low(x,y,s.r.uniform(0,6.3),int(s.r.integers(4,9)),s.r.uniform(1.8,3.8))
# round the clearing it stands as a wall
for i in range(150):
    side=i%5; x,y=((s.r.uniform(10,980),cy+s.h/2+s.r.uniform(6,90)),(s.r.uniform(8,132),s.r.uniform(200,680)),(s.r.uniform(858,982),s.r.uniform(200,680)),(s.r.uniform(10,980),cy+s.h/2+s.r.uniform(6,60)),(s.r.uniform(10,980),s.r.uniform(150,212)))[side]
    a=s.r.uniform(0,6.3); L=s.r.uniform(30,80); h=s.r.uniform(18,62)*(.45 if side==4 else 1); z=s.at(x,y); e=(min(max(x+math.cos(a)*L,5),984),min(max(y+math.sin(a)*L*.6,5),955)); vine([(x,y,z-4),(x+(e[0]-x)*.2,y+(e[1]-y)*.2,z+h*.8),(x+(e[0]-x)*.6,y+(e[1]-y)*.6,z+h),(*e,s.at(*e)-3)],s.r.uniform(3,7.5),berry=.09)
for x,y,k in((60,640,1.35),(250,712,1.2),(430,725,1.4),(640,715,1.25),(820,712,1.4),(945,620,1.3),(40,400,1.2),(950,380,1.25)): s.put('vx_tt_tree',x,y,s.r.normal(0,8),k=k)
# what grows on what she leaves
for i,(x,y,a) in enumerate(((405,505,25),(640,300,-30),(215,450,80),(800,440,-70),(395,250,10),(560,540,40),(180,270,120))): s.put('vx_dn_bones_%d'%(i%3),x,y,a)
for x,y in((120,690),(330,690),(545,700),(735,692),(900,680),(70,300),(930,290)):
    for e in(-3,3): s.blob((x+e,y-14,s.at(x,y)+38),1.4,'eye')

for x,y in((170,600),(330,650),(500,655),(680,650),(830,600),(150,350),(850,350)): s.light((x,y,95),'#ff9440',170,1.1)
s.light((cx,cy+10,120),'#ffe0b8',210,1.9)
s.done(sun=(-.4,.35,.75),sunc=(.62,.78,.98),amb=(.22,.24,.33),fill=(.18,.2,.26),bloom=.8)
