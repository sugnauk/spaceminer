from kit import *
s=Place('vesna',31,14,82); X,Y,out,n=s.X,s.Y,s.out,s.n; cx,cy=s.cx,s.cy
mats({'b1':'#4c505c','b2':'#3d414d','b3':'#5c606c','b4':'#2c2f3a','b5':'#6e717b','sn1':'#dfe8f4','sn2':'#c2d0e4','sn3':'#a4b6d2','li1':'#b0702e','li2':'#8b8a4c','co1':'#7a7f8a','co2':'#6a6f7b','co3':'#8b8f98','ye':'#c79a34','fg1':'#5a6a8c','fg2':'#70829f','fg3':'#8b9cb8','fg4':'#48577a',
 'g1':'#7b7a4e','g2':'#5e6345','g3':'#96905e','ge':'#5a6cf0','ge2':'#8a9aff','po':'#5a4636','po2':'#47382d','sg1':'#2f6a4a','sg2':'#a83c2e','sg3':'#2f4f86','sg4':'#c9a040','sw':'#e8e6da','wr':'#6b4a3a','cloth':'#3b3f58','cloth2':'#8a3a30','iron':'#3a3d46'}); mat('lamp','#ffd890',1.5); mat('fire','#ffb040',1.5); mat('fire2','#ff6a28',1.3)
# columns of basalt, six-sided, the way lava cools
R=15.; q0=X/(R*1.732); r0=Y/(R*1.5); row=np.round(r0); I=np.zeros_like(X); best=np.full(X.shape,1e9,np.float32); sec=best.copy(); QX=X.copy();QY=Y.copy()
for dr in(-1,0,1):
    rr=row+dr; off=(rr%2)*.5
    for dq in(-1,0,1):
        qq=np.round(q0-off)+dq; idh=qq*733+rr*131; ax=(qq+off)*R*1.732+(rnd(idh,1)-.5)*7; ay=rr*R*1.5+(rnd(idh,2)-.5)*7; d=(X-ax)**2+(Y-ay)**2; m=d<best; sec=np.where(m,best,np.minimum(sec,d)); I=np.where(m,idh,I); QX=np.where(m,ax,QX); QY=np.where(m,ay,QY); best=np.where(m,d,best)
E=(np.sqrt(sec)-np.sqrt(best))
def at(A): return A[np.clip(QX.astype(int),0,s.nx-1),np.clip(QY.astype(int),0,s.ny-1)]
o=at(out+(n(80,1)-.5)*50); up=np.clip((QY-cy)/260,-1,1)
flo=70+np.floor(at(n(110,2))*4)*3+rnd(I,3)*3
high=flo+np.clip(o-4,0,160)*(.25+.75*np.clip(up*1.4,0,1))*(.75+rnd(I,4)*.6)
low=flo-np.clip(o-2,0,200)*1.1-rnd(I,4)*18
south=(up<-.35)|(at(n(140,5))*.6+np.where(up<.45,.35,-.2)>.72); H=np.where(o<4,flo,np.where(south,low,high)); H=np.where(E<1.5,H-6,H)
v=rnd(I,5)*.5+n(10,6)*.25+s.dith*.2; T=pick(np.clip(v,0,.99),('b4','b2','b2','b1','b1','b3','b5'))
T=np.where((n(12,7)*.5+rnd(I,6)*.5>.74)&(s.dith<.7),pick(s.dith,('li1','li2','li1')),T)
sno=(n(90,8)*.55+n(14,9)*.2+rnd(I,7)*.25+np.clip(o,0,120)/700); sn=(sno>.56)&(E>2.6-6*(sno-.56)); T=np.where(sn,pick(np.clip(n(16,10)*.7+s.dith*.3,0,.99),('sn3','sn2','sn2','sn1')),T); H=np.where(sn,H+2,H)
# what is left of a landing place somebody poured here once
pad=(np.hypot((X-cx)/1.5,Y-cy-5)<150+(n(45,11)-.5)*90)&(n(24,12)>.2); cr=voro(s.nx,s.ny,62,5,40); pc=pad&(cr[1]>1.7)&(rnd(cr[0],3)>.16)
H=np.where(pc,83+rnd(cr[0],1)*4+(X-cr[2])*(rnd(cr[0],4)-.5)*.09,H); T=np.where(pc,pick(np.clip(n(30,13)*.5+rnd(cr[0],2)*.3+s.dith*.2,0,.99),('co2','co2','co1','co1','co3')),T)
rg=np.hypot((X-cx)/1.0,Y-cy-5); T=np.where(pc&((abs(rg-118)<4)|(abs(X-cx)<3.5)&(rg<50)|(abs(Y-cy-5)<3.5)&(rg<50))&(n(7,14)>.32),M['ye'],T); T=np.where(pc&(n(50,15)>.68)&(s.dith<.8),M['sn2'],T)
fog=H<34+n(60,16)*22; H=np.where(fog,20+n(60,16)*22+n(24,19)*8+s.dith*3,H); T=np.where(fog,pick(np.clip(n(70,17)*.6+n(20,18)*.3+s.dith*.1,0,.99),('fg4','fg4','fg1','fg1','fg2','fg3')),T)
s.land(np.clip(H,4,205),T,np.where(rnd(I,8)>.5,M['b2'],M['b4'])); land=~fog
keep=np.ones((s.nx,s.ny)); 
SL=s.spots((-.24,-.16),(.23,-.18),(-.20,.24),(.25,.22),(0,.05),(-.42,.04),(.42,.02)); MASTS=s.spots((-.44,-.40),(.44,-.40),(-.44,.40),(.44,.40))      # her cover and her lights, which the game draws
for x,y in SL+MASTS: keep[np.hypot(X-x,Y-y)<40]=0
for x,y in MASTS+[(cx,660)]: s.light((x,y-14,s.at(x,y)+108),'#ffd79a',270,1.0)
@s.loose
def grass():
    for x,y in s.pts(7000,(land&~sn&~pc&(o<60))*np.clip(n(60,30)*2.2-.7,0,1)*keep): s.tuft(x,y,s.r.uniform(6,15),('g1','g2','g3'),n=5,wind=(1.3,-.2))
    for x,y in s.pts(5000,(land&~pc&(o<50))*np.clip(n(40,31)*4-2.2,0,1)*keep,gap=5):
        z=s.at(x,y); s.bar((x,y,z),(x,y,z+4),.6,'g2',mode=1); s.bar((x,y,z+4),(x,y,z+5.5),1.7,('ge','ge2'),mode=1)
    for x,y in s.pts(400,(land&(o<0))*1.,gap=16)[:60]: a=s.r.uniform(0,6.3); s.bar((x,y,s.at(x,y)+1),(x+9*math.cos(a),y+9*math.sin(a),s.at(x,y)+2),1.5,('b4','ye') if s.r.random()<.3 else 'b4',r2=.5,mode=1)
# road signs from three armies' roads, all pointing at the drop
def sign(x,y,k,h=52,lean=0):
    z=s.at(x,y); t=np.array((x+lean,y,z+h)); s.bar((x,y,z-2),t,2.1,('po','po2'))
    for i in range(k):
        p=t-(0,0,4+i*13); a=s.r.uniform(-28,28)+(180 if s.r.random()<.5 else 0); w=s.r.uniform(26,40); B=rot(a,s.r.normal(0,7)); c=('sg1','sg2','sg3','sg4')[int(s.r.integers(4))]; q=p+B@np.array((w*.3,0,0))-(0,3,0)
        s.blob(q,(w/2,1.7,5),c,f=B,pw=20); e=q+B@np.array((w/2,0,0)); s.prism(e-B[:,0]*1,B[:,0],5,8,(c,),4,tip=8); s.blob(q-(0,1.3,0),(w/2-5,1.5,1.2),'sw',f=B,pw=20)
for i,(x,y) in enumerate(((160,395),(290,644),(380,650),(545,654),(640,646),(832,460),(826,540),(158,505),(240,232),(780,232),(455,656),(745,640))): s.solid(x,y,5,4); sign(x,y,1+i%3,46+i%4*7,s.r.normal(0,7))
for _ in range(24): x,y=s.r.uniform(820,905),s.r.uniform(440,560); s.bar((x,y,s.at(x,y)+3),(x+s.r.uniform(-34,34),y+s.r.uniform(-24,24),s.at(x,y)+s.r.uniform(3,16)),1.8,('po','po2')); s.sheet(x,y,30,9,s.r.uniform(0,180),('sg1','sg2','sg3','sg4')[int(s.r.integers(4))],tip=s.r.normal(0,14))
# her camp: a sheet strung between the columns, a small fire, kit
fx_,fy_=205,548; s.solid(205,548,16,12); z=s.at(fx_,fy_)
for i in range(9): a=i*.7; s.stone(fx_+13*math.cos(a),fy_+11*math.sin(a),4,('b1','b3'))
for i in range(6): a=i*1.05; s.bar((fx_+9*math.cos(a),fy_+8*math.sin(a),z+1),(fx_,fy_,z+7),1.8,'po2'); s.bar((fx_+s.r.normal(0,3),fy_,z+4),(fx_+s.r.normal(0,4),fy_,z+s.r.uniform(12,20)),2.4,('fire','fire2'),r2=.5)
s.light((fx_,fy_,z+22),'#ff9a48',230,2.0)
for x,y,c in((166,566,'cloth2'),(172,520,'cloth')): s.blob((x,y,s.at(x,y)+3),(11,25,4),c,f=rot(20),pw=5,rough=2)
for x,y in((238,566),(166,540),(222,585)): s.box(x,y,16,12,11,20,('g2','iron'),'iron')
# feathers she has shed
s.light((cx,cy,200),'#cfe0ff',300,.7)
s.done(sun=(-.6,.35,.6),sunc=(.78,.9,1.22),amb=(.2,.25,.38),fill=(.18,.21,.3),bloom=.7)
