# Sheets on black -> one square RGBA emblem each, lit a little for dark panels.
import os,sys
from PIL import Image,ImageDraw,ImageFilter,ImageChops,ImageFont
import numpy as np
from collections import deque
S=os.path.dirname(os.path.abspath(__file__)); G=S+'/../../game/assets/expedition/'; os.makedirs(G,exist_ok=True)
SHEETS={'icons1':(4,2,['fight','elite','boss','event','rest','shop','treasure','life']),'icons2':(4,2,['gold','book','reserve','level','ether','warn','rewrite','remove']),'icons3':(3,2,['copy','rehearse','search','train','relic','win'])}
GAMMA={'fight':.62,'elite':.62,'boss':.68,'event':.7,'rest':.85,'shop':.6,'treasure':.6,'life':.66,'relic':.66,'rehearse':.75,'train':.8,'level':.75,'warn':.8,'gold':.8}
EXTRA={'boss':'icons-crown'}
for a in sys.argv[1:]: n,f=a.split('='); EXTRA[n]=f
out=[]
def cut(im,name):
    a=np.asarray(im.convert('RGB')).astype(float); lum=a.max(2)
    small=Image.fromarray(np.clip(lum,0,255).astype('uint8'))
    seed=small.point(lambda v:0 if v<16 else 255); # flood the outside only
    pad=Image.new('L',(im.width+2,im.height+2),0); pad.paste(seed,(1,1)); ImageDraw.floodfill(pad,(0,0),128)
    solid=np.asarray(pad.crop((1,1,im.width+1,im.height+1)))!=128
    # drop specks
    m=Image.fromarray((solid*255).astype('uint8')).filter(ImageFilter.MedianFilter(5))
    if name=='rest': m=Image.fromarray((np.clip((lum-10)/70,0,1)*255).astype('uint8'))
    else: m=m.filter(ImageFilter.GaussianBlur(1.1))
    g=GAMMA.get(name,.85); b=255*np.power(a/255,g)
    r=Image.fromarray(b.astype('uint8')).convert('RGBA'); r.putalpha(m)
    box=m.point(lambda v:255 if v>60 else 0).getbbox(); r=r.crop(box); s=round(max(r.size)*1.06); q=Image.new('RGBA',(s,s),(0,0,0,0)); q.paste(r,((s-r.width)//2,(s-r.height)//2)); 
    p=np.asarray(q).astype(float); al=p[...,3:4]/255; pre=Image.fromarray(np.dstack([p[...,:3]*al,p[...,3:]]).astype('uint8'),'RGBA').resize((256,256),Image.LANCZOS)
    p=np.asarray(pre).astype(float); al=np.maximum(p[...,3:4]/255,1/255); q=Image.fromarray(np.dstack([np.clip(p[...,:3]/al,0,255),p[...,3:]]).astype('uint8'),'RGBA')
    q.save(G+f'icon-{name}.webp',quality=92,method=6); out.append((name,q))
for sh,(c,r,names) in SHEETS.items():
    im=Image.open(f'{S}/icons/{sh}.png').convert('RGB'); w,h=im.width/c,im.height/r
    for i,n in enumerate(names):
        if n in EXTRA: cut(Image.open(f'{S}/icons/{EXTRA[n]}.png').convert('RGB'),n); continue
        cut(im.crop((round(i%c*w),round(i//c*h),round((i%c+1)*w),round((i//c+1)*h))),n)
W=Image.new('RGB',(1500,560),'#14110c'); d=ImageDraw.Draw(W); f=ImageFont.truetype('arial.ttf',14)
for i,(n,q) in enumerate(out):
    x=20+i%11*134; y=20+i//11*270
    W.paste(q.resize((100,100),3),(x,y),q.resize((100,100),3)); W.paste(q.resize((44,44),3),(x,y+112),q.resize((44,44),3)); W.paste(q.resize((26,26),3),(x+52,y+118),q.resize((26,26),3)); W.paste(q.resize((18,18),3),(x+86,y+122),q.resize((18,18),3)); d.text((x,y+165),n,fill='#cbb88f',font=f)
W.save(S+'/icons_check.png')
print(sum(os.path.getsize(G+x) for x in os.listdir(G) if x.startswith('icon-'))//1024,'KB')
