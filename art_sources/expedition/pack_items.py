# items/<id>.png as drawn -> the shipped tile, as soft as the games' own 50 x 50 icons beside it.
import os
from PIL import Image
S=os.path.dirname(os.path.abspath(__file__)); G=S+'/../../game/assets/expedition/'
for name in sorted(os.listdir(S+'/items')):
    if name.endswith('.png'): Image.open(S+'/items/'+name).convert('RGB').resize((64,64),Image.LANCZOS).save(G+'item-'+name[:-4].replace('_','-')+'.webp',quality=95,method=6)
