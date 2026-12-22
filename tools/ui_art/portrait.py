import numpy as np; from PIL import Image
im=Image.open('/root/w/ui/portrait.png').convert('RGBA'); N=256; y,x=np.mgrid[0:N,0:N]/N*2-1; r=np.hypot(x,y); t=np.clip(r,0,1)[...,None]; bg=(np.array((150,50,190))*(1-t)+np.array((24,8,48))*t).astype(np.uint8)
b=Image.fromarray(np.dstack([bg,np.full((N,N),255,np.uint8)])); b.alpha_composite(im); a=np.array(b); a[...,3]=(np.clip((.86-r)*N/2,0,1)*255).astype(np.uint8); Image.fromarray(a).resize((192,192),Image.LANCZOS).save('/root/w/ui/portrait_round.png')
