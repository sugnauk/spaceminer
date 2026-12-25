from PIL import Image, ImageDraw, ImageFont
import glob
F=glob.glob('/home/user/spaceminer/godot/assets/fonts/*.ttf'); print(F[:6])
b='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; n=b.replace('-Bold','')
D='/mnt/project-files/deserted-stations/'
N=[('farm','1 The farm','Grow bays off one long corridor, a garden dome at the end. One bay has lost its air.'),
('yard','2 The shipyard','A half-built freighter in the slip, walkways all round it. The big door is gone.'),
('homes','3 The broken street','Homes along a street that snapped in two. A plank bridge crosses the gap.'),
('tram','4 The tram stop','Two platforms, a ticket hall and shops. One tram has jumped the rails.'),
('scope','5 The observatory','A telescope dome with a curved gallery round it, and an arm of dishes torn off.'),
('core','6 The power plant','Redrawn: a core hall in the middle and straight corridors to every room.')]
T=[]
for k,a,t in N:
    im=Image.open(f'r/{k}.png').convert('RGB')
    im.crop((0,60,1900,1060)).save(f'{D}{a[0]}_{a[2:].lower().replace(" ","_")}.jpg',quality=88)
    T.append((im.crop((0,60,1900,1060)).resize((950,500),Image.LANCZOS),a,t))
S=Image.new('RGB',(1930,3*580+10),(14,18,26)); d=ImageDraw.Draw(S)
for i,(im,a,t) in enumerate(T):
    x=10+(i%2)*960; y=8+(i//2)*580
    d.text((x,y),a,font=ImageFont.truetype(b,26),fill=(160,232,236)); d.text((x,y+34),t,font=ImageFont.truetype(n,18),fill=(205,215,225)); S.paste(im,(x,y+66))
S.save(D+'0_all_six.jpg',quality=88)
