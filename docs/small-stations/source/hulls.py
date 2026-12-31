import sys; sys.path.insert(0,'/home/user/spaceminer/art/voxel/pipeline'); sys.path.insert(0,'/tmp/w')
import numpy as np, station_bodies as S, tube_plans as tp, pickle
from PIL import Image,ImageDraw
H={}
for n in ("concord","clans","swarm","colony","colony_b"):
    p,m,_=S.body(n); K=tp.K
    x0,y0=float(p.X.min()),float(p.Y.min()); W,h=int(np.ptp(p.X)/K)+1,int(np.ptp(p.Y)/K)+1
    xs,ys=(np.arange(W)+.5)*K+x0,(np.arange(h)+.5)*K+y0
    ii=np.clip(((xs-p.X[0,0])/S.U).round().astype(int),0,m.shape[0]-1); jj=np.clip(((p.Y[0,0]-ys)/S.U).round().astype(int),0,m.shape[1]-1)
    a=m[np.ix_(ii,jj)].T; H[n]=a
    s=3; im=Image.fromarray(np.where(a,90,15).astype(np.uint8)).resize((W*s,h*s),0).convert("RGB"); d=ImageDraw.Draw(im)
    for x in range(0,W,20): d.line((x*s,0,x*s,h*s),fill=(200,200,60) if x%100==0 else (60,60,90)); x%40==0 and d.text((x*s+2,2),str(x),fill=(255,255,0))
    for y in range(0,h,20): d.line((0,y*s,W*s,y*s),fill=(200,200,60) if y%100==0 else (60,60,90)); y%40==0 and d.text((2,y*s+1),str(y),fill=(255,255,0))
    for q in S.SHAPES[n]["docks"]:
        x,y=(q[1]-x0)/K*s,(q[2]-y0)/K*s; d.ellipse((x-6,y-6,x+6,y+6),fill=(255,60,60))
    im.save(f"/tmp/w/hull_{n}.png"); print(n,W,h)
pickle.dump(H,open("/tmp/w/hulls.pkl","wb"))
