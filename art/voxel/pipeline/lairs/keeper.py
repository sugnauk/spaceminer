from kit import *
s=Place('keeper',81,14,46); X,Y,out,n=s.X,s.Y,s.out,s.n; cx,cy=s.cx,s.cy
mats({'d1':'#767b80','d2':'#62676d','d3':'#8b9094','d4':'#4e535a','d5':'#a3a7a8','k1':'#2f353d','k2':'#242931','k3':'#3c434c','k4':'#1a1e25','ru':'#5a4038','ru2':'#46322e','sp1':'#05070d','sp2':'#0a1120','sp3':'#11223a','he1':'#aab0b4','he2':'#878e94','he3':'#6a5a4a','he4':'#4d6270','he5':'#8c4a38','he6':'#b7a27a','po':'#59483a','po2':'#463829','tg':'#b8b6a8','wax1':'#d5dccb','wax2':'#a9b5a2','mo1':'#5d7f6e','mo2':'#476558','fl':'#e3ede6','fl2':'#b9d0c6','wo':'#5b4434','wo2':'#483528','rg':'#7d8488'})
mat('vg','#8fffd8',1.15); mat('vg2','#4fc7a4',.6); mat('vg3','#2c6f62',.25); mat('star','#eef6ff',1.3); mat('flame','#d6ffe8',1.6); mat('flame2','#5fe0b0',1.2)
# grey dust, raked in rings round every one he has buried
G=[]; r=np.random.default_rng(4)
for j,y in enumerate(np.arange(238,650,36)):
    for x in np.arange(158+(j%2)*20,840,40): G.append((x+r.normal(0,2.5),y+r.normal(0,2.5)))
op=lambda x,y:(((x-cx)/132)**2+((y-cy-25)/92)**2<1) or abs(x-cx-20)<34 and y<cy or (y>585 and abs(x-cx)<95) or abs(x-cx)<44 and y<300
C=s.spots((-.30,-.10),(.30,-.10),(-.17,.22),(.17,.22),(-.40,.20),(.40,.20)); CA=s.spots((-.13,-.40),(.13,-.40),(-.45,-.34),(.45,-.34),(-.45,0),(.45,0),(-.30,.42),(.30,.42))        # his racks and candles, which the game draws
G=[g for g in G if not op(*g) and all(abs(g[0]-c[0])>34 or abs(g[1]-c[1])>44 for c in C) and all(np.hypot(g[0]-c[0],g[1]-c[1])>22 for c in CA)]
d=np.full(X.shape,1e9,np.float32)
for x,y in G+C: a,b,e,f=int(max(0,x-90)),int(x+90),int(max(0,y-90)),int(y+90); d[a:b,e:f]=np.minimum(d[a:b,e:f],np.hypot(X[a:b,e:f]-x,Y[a:b,e:f]-y))
far=d>27; ph=np.where(far,(Y+n(130,2)*90+np.sin(X/46)*9),d); rk=np.sin(ph*1.05)
H=44+(n(130,3)-.5)*8+rk*1.5+(s.dith-.5)*.6; v=n(28,4)*.4+rk*.13+s.dith*.22+.25; T=pick(np.clip(v,0,.99),('d4','d4','d2','d2','d1','d1','d3','d5'))
deck=(n(74,5)*.7+n(16,6)*.3-np.exp(-((X-cx)**2/120**2+(Y-cy-25)**2/80**2))*.12)<.33; P=48; ed=np.minimum(np.minimum(X%P,P-X%P),np.minimum(Y%P,P-Y%P)); id=(X//P)*31+(Y//P)*77
H=np.where(deck,38-(ed<1.3)*3,H); T=np.where(deck,pick(np.clip(rnd(id,1)*.5+n(8,7)*.3+s.dith*.2,0,.99),('k2','k1','k1','k3','ru2')),T); T=np.where(deck&(ed<1.3),M['k4'],T)
fr=(n(60,8)*.6+n(6,9)*.4>.63)&~deck; T=np.where(fr&(s.dith<.55),pick(s.dith*1.8,('mo2','mo1')),T); H=np.where(fr,H+1,H)
wall=np.clip((out-12)/26,0,1); H=H+wall*(16+n(30,10)*20); T=np.where((wall>.3)&(n(12,11)>.45),pick(s.dith,('k2','k1','ru2')),T)
s.land(H,T,'k2'); yw=int(cy+s.h/2+26)
# the hull behind: torn open, ribs standing against the dark
SK=n(60,20)*.6+n(18,21)*.4; bg=pick(np.clip((SK-.25)*1.7+s.dith*.1,0,.99),('sp1','sp1','sp2','sp2','sp3','vg3')); bg=np.where(s.r.random(bg.shape)<.006,M['star'],bg)
s.g[:,yw+30:,:]=0; s.g[:,yw+30,:]=bg[:,:s.g.shape[2]]
for x0 in range(0,990,33):
    for z0 in range(48,215,24):
        q=n(70,22)[x0,min(z0*3,900)]+abs(x0-cx)/1500+(z0<72)*.5
        if q>.62: s.blob((x0+16,yw+18+s.r.normal(0,1),z0+11),(15.6,4,11.4),(('k1','k3'),('k3','k1'),('ru2','k1'),('k1','k2'))[int(s.r.integers(4))],f=rot(0,0,0),pw=20)
for x in(40,150,260,370,620,730,840,950):
    P_=[(x,yw+10,44),(x+(x-cx)*.03,yw+8,110),(x-(x-cx)*.06,yw-10,170),(x-(x-cx)*.24,yw-44,222)]; Q,R=smooth(P_,[10,9,8,6],26)
    for a,b,r_ in zip(Q,Q[1:],R): s.bar(a,b,r_,('k3','ru2','k3','k1'))
    for q in Q[2:22:3]: s.blob(q+(0,-10,0),1.8,'rg')
for z in(66,120,168): s.bar((0,yw+9,z),(989,yw+9,z),4,('k3','ru'))
for i in range(14): x=s.r.uniform(60,930); y=yw-4; z=s.r.uniform(90,180); s.cable([(x,y),(x+s.r.normal(0,20),y-10)],1,'k4') if False else s.bar((x,y,z),(x+s.r.normal(0,8),y-4,z-s.r.uniform(20,60)),1.5,('k4','ru2'))
# a helmet for each of them
hc=(('he1','he2'),('he1','he2'),('he3',),('he4',),('he5',),('he6',),('he2','he4'))
def helm(x,y,h,lit,c,yaw,s=s):
    z=s.at(x,y); lean=s.r.normal(0,2.2); t=np.array((x+lean,y,z+h)); s.bar((x,y,z-2),t,1.7,('po','po2')); s.bar(t+(-7,0,-9),t+(7,0,-8),1.4,('po','po2'))
    B=rot(yaw,s.r.normal(0,6),s.r.normal(0,6)); s.blob(t+(0,0,5),(7.4,7.8,7.6),c,f=B,pw=2.4); s.blob(t+(0,0,-1.5),(6.6,6.6,2),'rg',f=B); s.blob(t+(0,0,5.4)+B@np.array((0,-4.6,0)),(5.8,4.2,4.2),lit,f=B,pw=2.4)
    s.bar(t+(4,-3,-9),t+(4.5,-4,-14),.7,'rg'); s.blob(t+(4.5,-4.2,-16),(2,.8,2.8),'tg',pw=10)
KIND=[]
for i,(x,y) in enumerate(G):
    q=s.r.random(); KIND.append((x,y+7,int(s.r.integers(8)) if q<.5 else 8+int(s.r.integers(4)) if q<.75 else 12+int(s.r.integers(4))))         # which helmet: the sheet below
    s.blob((x,y-7,s.at(x,y)+.5),(8,13,4.5),('d2','d1','d4'),rough=1.5,sc=4)
    if q<.5 and i%2==0: s.light((x,y-4,s.at(x,y)+22),'#8fffd8',70,.75)
    if s.r.random()<.55:
        for _ in range(int(s.r.integers(1,4))): s.candle(x+s.r.uniform(-11,11),y-s.r.uniform(10,20),s.r.uniform(3,8),1.6)
    if s.r.random()<.4:
        for _ in range(5): p=(x+s.r.uniform(-9,9),y-s.r.uniform(2,17)); z=s.at(*p)+3; s.bar((*p,z),(*p,z+4),.5,'mo1',mode=1); s.blob((*p,z+5),(1.9,1.9,1.1),('fl','fl2'))
for x,y,a in((cx-190,682,4),(cx-255,684,-6),(cx+200,682,-3),(cx+268,684,8)): s.put('vx_keep_coffin' if x%2 else 'vx_keep_coffin_open',x,y,a,k=1.15)
for x in range(-2,3):
    for f in(-.24,.06,.36):
        if abs(x)!=1: s.put('vx_keep_slab',cx+s.w*.085*x,cy-f*s.h,0)
s.light((cx,cy+150,120),'#ffcf8a',190,1.2)
for x,y in CA: s.light((x,y,80),'#a8ffd8',130,.8)
for x,y in((70,300),(70,440),(70,580),(920,300),(920,440),(920,580)): s.put('vx_keep_rack',x,y,0,k=1.1)
for x,y in s.pts(1500,((out>14)&(Y<yw-20))*1.,gap=16)[:170]:
    q=s.r.random(); B=rot(s.r.uniform(0,360),s.r.normal(0,22),s.r.normal(0,22)); p=np.array((x,y,s.at(x,y)+3))
    if q<.4: s.blob(p,(s.r.uniform(8,20),s.r.uniform(6,12),1.6),('k3','ru2','k1'),f=B,pw=14)
    elif q<.7: s.bar(p-B[:,0]*16,p+B[:,0]*16,2.2,('rg','k3'))
    else: helm(x,y,2,'k4',hc[int(s.r.integers(7))],s.r.uniform(-60,60))
s.bar((cx+44,cy+20,s.at(cx+44,cy+20)+2),(cx+110,cy-8,s.at(cx+110,cy)+2),1.7,('wo','wo2'))                 # his rake
for i in range(7): a=cx+104+i*2.4; b=cy-18+i*5; s.bar((a,b,s.at(a,b)+1),(a+3,b-1,s.at(a,b)+1),1,'rg')
s.light((cx-14,cy-10,105),'#e8fff2',180,1.1)
for x in(200,790): s.light((x,620,130),'#7fb8ff',280,.9)
def one(q,x,y,i): helm(x,y,17+i*5%9,'vg' if i<8 else 'vg2' if i<12 else 'k4',hc[i*3%7],(i*37%41-20)*.9,q); q.light((x,y-24,30),'#c8ffe8',90,.8)
s.done(posts=(KIND,16,one),sun=(.35,.6,.62),sunc=(.72,.88,1.02),amb=(.2,.24,.3),fill=(.17,.2,.24),bloom=.75)
