from kit import *
s=Place('tinman',71,13,44); X,Y,out,n=s.X,s.Y,s.out,s.n; cx,cy=s.cx,s.cy
mats({'s1':'#3a3431','s2':'#2c2725','s3':'#4a423d','s4':'#1f1b1a','s5':'#5c524a','sa1':'#6e5a42','sa2':'#5a4936','sa3':'#806a4e','br1':'#6b3c2c','br2':'#55302a','br3':'#7d4a34','br4':'#432822','mo':'#2e2320','i1':'#4b4a4c','i2':'#38383b','i3':'#66646a','i4':'#8a868a','cu':'#a86238','cu2':'#7e4628','ru':'#7a452a','ru2':'#5f3522','ye':'#b98a2c','bk':'#19171a','co':'#15141a','co2':'#23222a','ash':'#857a70'})
mat('m1','#fff0a8',1.6); mat('m2','#ffbe48',1.5); mat('m3','#ff7a22',1.2); mat('m4','#d8431a',.8); mat('m5','#7a2414',.35); mat('grn','#ffb648',1.2)
# slag, poured over the floor for years, cracked as it cooled and still hot underneath
I,E,CX,CY=voro(s.nx,s.ny,58,7,34); J,F,_,_=voro(s.nx,s.ny,21,8,12); hot=n(120,3)*.65+n(34,4)*.35+np.clip((Y-cy)/900,-.2,.2)
H=42+rnd(I,1)*7+(X-CX)*(rnd(I,2)-.5)*.16+(Y-CY)*(rnd(I,3)-.5)*.16; rop=np.sin(np.hypot(X-CX,(Y-CY)*1.4)*.5+n(26,5)*26+rnd(I,4)*9); H=H+np.where(rop>.35,1.6,0)*(rnd(I,5)>.3); sm=(rnd(I,6)>.68); H=np.where(sm&(F<1.4),H-3,H)
v=rnd(I,7)*.45+n(9,6)*.3+s.dith*.2+(rop>.35)*.08; T=pick(np.clip(v,0,.99),('s4','s2','s2','s1','s1','s3','s5'))
wd=1.2+4.4*np.clip((hot-.45)*5,0,1); cr=E<wd; h=np.clip((hot-.36)*3.2,0,1)-E/ (wd+.1)*.35+(s.dith-.5)*.15
H=np.where(cr,33,H); T=np.where(cr,pick(np.clip(1-h,0,.99),('m1','m2','m3','m3','m4','m5','s4','s4')),T); near=(E<wd+2.6)&~cr&(hot>.5); T=np.where(near&(s.dith<.7),pick(s.dith,('m5','m5','s4','m4')),T)
# the casting beds: black sand with shapes pressed in it, some full
bed=np.zeros((s.nx,s.ny),bool); BD=[(258,510,60,58),(732,500,60,62),(262,285,60,42),(728,278,60,40)]
for (x,y,a,b) in BD: bed|=(abs(X-x)<a)&(abs(Y-y)<b)
H=np.where(bed,44+n(7,9)*2.4,H); T=np.where(bed,pick(np.clip(n(8,10)*.6+s.dith*.4,0,.99),('sa2','sa1','sa1','sa3')),T)
wall=out>12; H=np.where(wall,np.where(Y>cy+s.h/2,46,44+n(40,11)*6),H); T=np.where(wall,pick(np.clip(n(12,12)*.6+s.dith*.4,0,.99),('s4','s2','br4','s1')),T)
def dig(f,z,c): 
    global H,T
    H=np.where(f,z,H); T=np.where(f,c if hasattr(c,'shape') else M[c],T)
liq=pick(np.clip(n(16,13)*.75+s.dith*.25,0,.99),('m1','m2','m2','m3','m2','m1')); cold=pick(np.clip(n(10,14)*.7+s.dith*.3,0,.99),('i2','i1','i1','i3'))
kk=0
for (x,y,a,b) in BD:
    for gx in np.arange(x-a+16,x+a-8,30):
        for gy in np.arange(y-b+16,y+b-8,28):
            r=np.hypot(X-gx,Y-gy); an=np.arctan2(Y-gy,X-gx); t=kk%4; f=[(r<9+2*(np.cos(an*9)>0))&(r>3),(abs(X-gx)<11)&(abs(Y-gy)<5),(r<10)&(r>5)|(abs(X-gx)<1.8)&(r<10)|(abs(Y-gy)<1.8)&(r<10),(abs(X-gx)<9)&(abs(Y-gy)<8)&~((abs(X-gx)<4)&(Y>gy-2))][t]
            dig(f,40,liq if kk%3!=1 else cold); kk+=1
    dig(((abs(abs(X-x)-a)<3)&(abs(Y-y)<b+3))|((abs(abs(Y-y)-b)<3)&(abs(X-x)<a+3)),50,'br3')
# channels from the furnace to the beds
def chan(P):
    d=np.full(X.shape,1e9)
    for (x0,y0),(x1,y1) in zip(P,P[1:]): l=(x1-x0)**2+(y1-y0)**2; t=np.clip(((X-x0)*(x1-x0)+(Y-y0)*(y1-y0))/l,0,1); d=np.minimum(d,np.hypot(X-x0-t*(x1-x0),Y-y0-t*(y1-y0)))
    dig(d<13,51,pick(np.clip(((X//9+Y//9)%3)/3+s.dith*.3,0,.99),('br2','br1','br3'))); dig(d<7.5,42,liq)
chan([(cx-40,650),(cx-40,612),(258,612),(258,570)]); chan([(cx+40,650),(cx+40,622),(732,622),(732,564)])
s.land(H,T,np.where(n(14,15)>.5,M['s2'],M['s4'])); yw=int(cy+s.h/2+14)
for x,y in s.pts(400,cr*(hot>.55)*1.,gap=52)[:34]: s.light((x,y,58),'#ff7a2a',105,1.0)
for x,y,a,b in BD: s.light((x,y,80),'#ff9a3c',150,1.0)
# the furnace wall
for r in range(17):
    for x in np.arange(-10+(r%2)*11,1000,22): s.blob((x,yw+6,49+r*8.6),(10.4,8+s.r.uniform(-.8,.8),3.8),('br1','br2','br3','br1','br4')[int(s.r.integers(5))],pw=16)
s.g[:,yw+12:,:196]=np.where(s.g[:,yw+12:,:196]>0,s.g[:,yw+12:,:196],M['br4'])
s.put('vx_tin_mouth',cx,yw-14,0,k=1.55)       # the hood over the furnace; its doors are the game's
for i in range(150):
    x=cx+s.r.uniform(-62,62); z=48+abs(s.r.normal(0,30)); z=min(z,140-abs(x-cx)*.3); s.blob((x,yw-37,z),(s.r.uniform(6,13),2.5,s.r.uniform(6,14)),('m1','m2') if z<76 else ('m2','m3') if z<104 else ('m3','m4'),rough=2,sc=3)
for x in range(-56,57,16): s.bar((cx+x,yw-42,46),(cx+x,yw-42,146),2.6,('i2','s4'))
for z in(78,112): s.bar((cx-64,yw-42,z),(cx+64,yw-42,z),2.4,('i2','s4'))
s.light((cx,yw-70,95),'#ff9a3c',330,2.3)
for x in(150,300,690,840):
    s.bar((x,yw-4,46),(x,yw-4,186),17,('i1','ru2','i2','ru')); 
    for z in(60,95,130,165): s.bar((x,yw-4,z),(x,yw-4,z+5),19.5,('i2','cu2'))
    s.bar((x,yw-24,78),(x,yw-24,92),5,'m3'); s.light((x,yw-44,85),'#ff8030',110,1.2)
for z,c,r in((178,'cu',5),(166,'i3',3),(188,'ru',4)): s.bar((0,yw-20,z),(989,yw-20,z),r,(c,'cu2') if c=='cu' else c)
for x in(60,225,390,600,765,930):
    s.bar((x,yw-22,44),(x,yw-22,196),6,('i2','i1'))
    for z in range(52,190,16): s.blob((x-4,yw-28,z),1.7,'i4'); s.blob((x+4,yw-28,z),1.7,'i4')
for x,L in((100,60),(262,95),(345,50),(645,55),(728,90),(885,62)):          # hooks and chain
    for i in range(int(L/6)): z=170-i*6; s.bar((x-(2.4 if i%2 else 0),yw-30,z),(x+(2.4 if i%2 else 0),yw-30,z-4),1.5,'i3')
    s.bar((x,yw-30,170-L),(x+7,yw-30,162-L),2,'i4'); s.bar((x+7,yw-30,162-L),(x+4,yw-30,172-L),1.8,'i4')
keep=np.ones((s.nx,s.ny)); 
for x,y,a,b in BD: keep[(abs(X-x)<a+8)&(abs(Y-y)<b+8)]=0
keep[(abs(X-cx)<70)&(abs(Y-cy-60)<50)]=0; keep[(abs(X-cx-85)<30)&(abs(Y-cy+110)<30)]=0
for x,y in[(cx+a,y) for a in(-147,147) for y in(cy+48,cy-118)]: keep[np.hypot(X-x,Y-y)<36]=0       # his pillars, which the game draws; and the slag that runs down both sides
keep[(abs(abs(X-cx)-320)<22)&(Y>240)]=0; keep[(abs(X-399)<30)&(abs(Y-587)<20)]=0
for x in(cx-315,cx+315): s.light((x,613,95),'#ffa040',120,1.2)
def gear(x,y,z,R,c,B):
    P=[np.array((x,y,z))+B@np.array((R*math.cos(i*.449),R*math.sin(i*.449),0)) for i in range(15)]
    for a,b in zip(P,P[1:]): s.bar(a,b,max(1.5,R*.16),c)
    for p in P: d=(p-(x,y,z))/R; s.bar(p,p+d*R*.2,max(1.2,R*.12),c)
    for i in range(4): d=B@np.array((math.cos(i*1.571),math.sin(i*1.571),0)); s.bar((x,y,z),np.array((x,y,z))+d*R,max(1,R*.1),c)
IR=(('i1','i2'),('i3','i1'),('ru','ru2'),('cu','cu2'),('i4','i3'),('ru2','i2'))
def bit(x,y,z,k=1.):
    c=IR[int(s.r.integers(6))]; B=rot(s.r.uniform(0,360),s.r.normal(0,14),s.r.normal(0,14)); q=s.r.random(); p=np.array((x,y,z))
    if q<.25: gear(x,y,z,s.r.uniform(4,10)*k,c,B)
    elif q<.55: s.box(x,y,15*k,6*k,4.5*k,s.r.uniform(0,180),('i3','i4') if q<.45 else ('cu','cu2'),z=z-2)
    elif q<.8: s.bar(p-B[:,0]*10*k,p+B[:,0]*10*k,1.7*k,c)
    else: s.blob(p,(9*k,6*k,1.3),c,f=B,pw=14)
@s.loose
def scraps():
    for x,y in s.pts(1500,keep*(out<4)*np.clip(n(46,21)*4-1.7,0,1),gap=12)[:420]: bit(x,y,s.at(x,y)+1.5,s.r.uniform(.6,1.05))
    for x,y in s.pts(5200,keep*(out<10)*np.clip(n(30,22)*4-1.9,0,1)*(~cr)): s.stone(x,y,s.r.uniform(1.2,3.6),('co','co2') if s.r.random()<.8 else 's5')
# scrap waiting its turn, coal, ingots in stacks
for x0,x1,y0,y1,m in((20,122,230,640,250),(868,972,230,640,250),(120,870,170,212,170)):
    for _ in range(m): x,y=s.r.uniform(x0,x1),s.r.uniform(y0,y1); bit(x,y,s.at(x,y)+s.r.uniform(2,26 if y>214 else 10),s.r.uniform(1.2,2.3))
for x,y in((410,222),(590,222),(128,410),(862,345)):
    for l in range(4):
        for q in range(5-l): 
            if l%2: s.blob((x,y+(q-(4-l)/2)*8,s.at(x,y)+3+l*5.4),(15,3.4,2.5),('i4','i3'),pw=10)
            else: s.blob((x+(q-(4-l)/2)*8,y,s.at(x,y)+3+l*5.4),(3.4,15,2.5),('cu','cu2'),pw=10)
s.light((cx,cy+5,110),'#ffd9a8',190,1.3)
s.done(sun=(-.4,.25,.8),sunc=(.62,.55,.56),amb=(.22,.19,.21),fill=(.18,.15,.16),bloom=.6)
