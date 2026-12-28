from kit import *
s=Place('malo',41,14,40); X,Y,out,n=s.X,s.Y,s.out,s.n; cx,cy=s.cx,s.cy
mats({'a1':'#5b5048','a2':'#4b423c','a3':'#3b3430','a4':'#6b5e52','a5':'#7d7062','mu1':'#3f2f26','mu2':'#33261f','wa1':'#2b2d36','wa2':'#3a3e4a','wa3':'#a0694a','wa4':'#d89a62','ru1':'#7a4029','ru2':'#92522f','ru3':'#5c3022','ru4':'#a9683a','ir1':'#4e545c','ir2':'#3c4148','ir3':'#6a7078','ir4':'#8b9096',
 'rd1':'#a32b24','rd2':'#7f211e','rd3':'#c4473a','bl1':'#2c4f8e','bl2':'#223c6c','bl3':'#4a72b8','ye':'#c4932e','bk':'#1c1a1b','bk2':'#2a2728','wh':'#cfc7b8','fw1':'#c23a2a','fw2':'#e2603c','gw':'#6a4a3a','gw2':'#57392f','gb1':'#5d7fc0','gb2':'#86a4d8','gb3':'#4a5468','wd':'#6b4c34','wd2':'#54392a'}); mat('fire','#ffb040',1.5); mat('fire2','#ff6a28',1.3); mat('emb','#ff7a30',1.0)
seam=X-cx+(n(120,1)-.5)*110; red=seam<0
# ash trodden to mud, rutted by everything he has dragged in
H=40+(n(110,2)-.5)*16+(n(22,3)-.5)*6+(s.dith-.5)
for k,(a,b,w,sd) in enumerate(((.25,.1,0,1),(-.35,-60,0,2),(.05,90,0,3),(1.7,-150,0,4),(-1.4,190,0,5))):
    d=(Y-cy-b)-(X-cx)*a+(noise2(s.nx,s.ny,170,60+k)-.5)*130; d/=math.sqrt(1+a*a)
    for o in(-17,17): q=abs(d-o); H=np.where(q<8,H-6*(1-(q/8)**2)+((X*(1 if abs(a)<1 else 0)+Y*(0 if abs(a)<1 else 1))%7<2)*1.6,np.where(q<12,H+2,H))
v=n(34,4)*.45+n(7,5)*.35+s.dith*.2; T=pick(np.clip(v,0,.99),('a3','a3','a2','a2','a1','a1','a4','a5')); low=H<36.5; T=np.where(H<38,pick(s.dith*.6+n(9,6)*.4,('mu2','mu1','a3')),T)
wet=(H<35.2)&(n(60,7)>.35)&(out<30); H=np.where(wet,35,H); T=np.where(wet,pick(np.clip(n(38,8)*.75+n(8,9)*.2+s.dith*.1,0,.99),('wa1','wa1','wa2','wa2','wa3','wa4')),T)
# each half of the ring painted for a side, and worn off again
paint=(np.hypot((X-cx)/1.55,Y-cy)>104)&(np.hypot((X-cx)/1.55,Y-cy)<124)&~wet&(n(9,10)*.6+n(40,11)*.4>.40); T=np.where(paint,np.where(red,pick(s.dith,('rd2','rd1','rd1')),pick(s.dith,('bl2','bl1','bl1'))),T)
wall=np.clip((out-14)/20,0,1); H=H+wall*np.where(Y>cy,34+n(40,12)*46,8+n(40,12)*14); T=np.where(wall>.4,pick(np.clip(n(12,13)*.6+s.dith*.4,0,.99),('ru3','ir2','a3','ru1','bk2')),T)
s.land(H,T,np.where(n(14,14)>.5,M['a3'],M['mu2']))
keep=np.ones((s.nx,s.ny)); HP=s.spots((-.22,-.14),(.22,-.18),(-.26,.24),(.24,.22),(0,.02),(-.40,.02),(.40,.04)); FIRES=s.spots((-.43,-.36),(.43,-.36),(-.43,.38),(.43,.38))       # his heaps and fires, which the game draws
for x,y in HP+FIRES+[(cx,cy+s.h/2-40)]: keep[(abs(X-x)<46)&(abs(Y-y)<34)]=0
def ring(x,y,z,R,r,c,B,k=14):
    P=[np.array((x,y,z))+B@np.array((R*math.cos(i*6.283/k),R*math.sin(i*6.283/k),0)) for i in range(k+1)]
    for a,b in zip(P,P[1:]): s.bar(a,b,r,c)
def tyre(x,y,z,R=13,B=None): B=rot(0) if B is None else B; ring(x,y,z,R,4.6,('bk','bk2','bk'),B); ring(x,y,z,R*.52,1.8,'ru1',B,10)
def gear(x,y,z,R,c,B):
    ring(x,y,z,R,max(1.6,R*.17),c,B); s.bar(np.array((x,y,z))-B[:,2]*1.5,np.array((x,y,z))+B[:,2]*1.5,R*.3,c)
    for i in range(int(R*.9)+4): a=i*6.283/(int(R*.9)+4); d=B@np.array((math.cos(a),math.sin(a),0)); s.bar(np.array((x,y,z))+d*R,np.array((x,y,z))+d*(R*1.22),max(1.2,R*.12),c)
    for i in range(4): d=B@np.array((math.cos(i*1.571),math.sin(i*1.571),0)); s.bar((x,y,z),np.array((x,y,z))+d*R,max(1,R*.1),c)
IR=(('ir1','ir2'),('ru1','ru2'),('ru3','ru1'),('ir3','ir1'),('ru4','ru2'),('ir4','ir3'))
def junk(x,y,big=1.,lift=0):
    q=s.r.random(); z=s.at(x,y)+1+lift; B=rot(s.r.uniform(0,360),s.r.normal(0,8+lift),s.r.normal(0,8+lift)); left=x<cx; c=IR[int(s.r.integers(6))]
    if s.r.random()<.26: c=('rd1','rd2') if left else ('bl1','bl2')
    if q<.2: gear(x,y,z,s.r.uniform(4,10)*big,c,B)
    elif q<.45: s.blob((x,y,z),(s.r.uniform(6,14)*big,s.r.uniform(4,9)*big,1.3),c,f=B,pw=16,rough=.5)
    elif q<.65: d=B[:,0]*s.r.uniform(8,20)*big; s.bar(np.array((x,y,z))-d,np.array((x,y,z))+d,s.r.uniform(1.1,2.6)*big,c)
    elif q<.8:
        for i in range(5): s.bar(np.array((x,y,z))+B[:,1]*(i*3-6),np.array((x,y,z))+B[:,1]*(i*3-6)+B[:,0]*12*big,1.,c)
    elif q<.9: s.box(x,y,s.r.uniform(8,16)*big,s.r.uniform(6,11)*big,s.r.uniform(4,9)*big,s.r.uniform(0,90),c,z=z-1)
    else: ring(x,y,z,s.r.uniform(4,8)*big,1.2,c,B,9)
dn=np.clip((n(58,20)*.7+n(20,21)*.3-.33)*4,0,1)*keep*(out<16)*(~wet)*np.where(out<-60,.6,1)
for x,y in s.pts(3600,dn,gap=12): junk(x,y,s.r.uniform(.7,1.15))
# weeds that live on rust, red on his red side, blue on the other
W=np.clip((n(66,30)*.65+n(20,31)*.35-.46)*6,0,1)*keep*(~wet)*(out<22)
@s.loose
def weeds():
    for x,y in s.pts(16000,W,gap=6.2):
        l=red[int(x),int(y)]; z=s.at(x,y); h=s.r.uniform(7,15); d=s.r.normal(0,3,2)+(3,-1); e=np.array((x+d[0],y+d[1],z+h)); s.bar((x,y,z-1),e,.7,'gw' if l else 'gb3',mode=1); c=('fw1','fw2','rd3') if l else ('gb1','gb2','bl3')
        for i in range(3): s.bar(e-(0,0,i*2.6),e-(0,0,i*2.6)+(s.r.normal(0,2.2),s.r.normal(0,2.2),1),1.05-.15*(i==0),c[int(s.r.integers(3))],mode=1)
# the ring's wall: dead haulers, tyres, plate, all he was paid in
for i,x in enumerate(np.linspace(30,960,13)):
    y=cy+s.h/2+30+s.r.uniform(-4,16); z=s.at(x,y); c=(('rd1','rd2','ru1') if x<cx else ('bl1','bl2','ir2')) if i%2 else ('ru1','ru2','ir1'); a=s.r.normal(0,9); B=rot(a,s.r.normal(0,5),s.r.normal(0,7))
    s.blob((x,y,z+16),(43,20,18),c,f=B,pw=20,rough=.7,sc=11); s.blob(np.array((x,y,z+42))+B[:,0]*-12,(20,17,14),c,f=B,pw=18,rough=.5); s.blob(np.array((x,y-15,z+44))+B[:,0]*-12,(15,4,8),'bk2',f=B,pw=18)
    for k in(-26,24): tyre(x+k,y-21,z+4,11,rot(a,0,90))
    for u,w in((-41,-41),(41,41),(8,8)): s.bar(np.array((x,y,z+34))+B@np.array((u,-19,0)),np.array((x,y,z))+B@np.array((w,-20,0)),1.6,'ir2')
    s.bar(np.array((x,y,z+34))+B@np.array((-42,-20,0)),np.array((x,y,z+34))+B@np.array((42,-20,0)),1.5,('ir2','ru3')); s.blob(np.array((x,y,z+36))+B@np.array((24,0,0)),(17,18,2.5),('bk2','ir2'),f=B,pw=20)
    for u in(-37,37): s.blob(np.array((x,y,z+18))+B@np.array((u,-20,0)),(4,2,3),'wh' if i%3 else 'bk',f=B)
    for k in range(3): s.bar(np.array((x,y-21,z+12+k*7))+B[:,0]*8,np.array((x,y-21,z+12+k*7))+B[:,0]*34,1.4,'ir2')
for x0,x1,y0,y1,k in((10,970,672,760,330),(18,122,230,650,230),(868,975,230,650,230),(130,860,192,214,90)):
    for _ in range(k): x,y=s.r.uniform(x0,x1),s.r.uniform(y0,y1); (junk(x,y,s.r.uniform(1.2,2.1),s.r.uniform(2,14)) if s.r.random()<.82 else tyre(x,y,s.at(x,y)+s.r.uniform(3,14),s.r.uniform(10,15),rot(s.r.uniform(0,360),s.r.normal(0,22))))
for x,y,k in((152,560,4),(838,560,4),(158,330,3),(838,330,3),(330,652,3),(660,652,3)):
    s.solid(x,y,17,13)
    for i in range(k): tyre(x+s.r.normal(0,1.5),y+s.r.normal(0,1.5),s.at(x,y)+5+i*9,15)
# saws that never came home
for x,y,a in((400,655,20),(610,652,-30),(152,400,70),(590,228,10),(836,450,-50),(400,230,35),(152,500,0)):
    B=rot(a,0,66); z=s.at(x,y)+8; ring(x,y,z,13,2.6,('ir4','ir3'),B,18); s.bar(np.array((x,y,z))-B[:,2],np.array((x,y,z))+B[:,2],11,('ir3','ir1'))
    for i in range(12): d=B@np.array((math.cos(i*.5236),math.sin(i*.5236),0)); s.bar(np.array((x,y,z))+d*13,np.array((x,y,z))+d*18,1.8,'ir4',r2=.6)
for x,y,m in((190,672,'r'),(300,676,'r'),(690,676,'l'),(800,672,'l'),(132,440,'r'),(858,440,'l')): s.put('vx_rm_pole_'+m,x,y,0)
for x,y in FIRES: s.light((x,y,s.at(x,y)+42),'#ff8a3c',235,1.5)
s.light((cx,cy+150,80),'#ff8a3c',200,1.0)
for x,y in s.pts(260,(out>16)*1.,gap=20)[:50]: s.blob((x,y,s.at(x,y)+3),1.6,'emb')
s.light((cx,cy,120),'#ffe2c0',150,1.3); s.light((cx,cy-60,110),'#ffd0a0',260,.9)
s.done(sun=(-.75,.2,.5),sunc=(1.25,.80,.58),amb=(.33,.31,.37),fill=(.24,.2,.22),bloom=.7)
