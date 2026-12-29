"""Combine baked colour and light; deepen shadows so the lamp pool leads the eye."""
import numpy as np,sys
from PIL import Image
OUT,DST,MID,POW=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4])
for n in sys.argv[5:]:
    C=np.load(f'{OUT}/{n}_alb.npy').astype(np.float32); L=np.maximum(np.load(f'{OUT}/{n}_light.npy').astype(np.float32),0)
    Y=np.maximum(L@np.array([.2126,.7152,.0722],np.float32),1e-4)[...,None]
    a=np.clip((C*L*np.clip((Y/MID)**POW,.25,1.25)*.5)[::-1],0,1)
    a=np.where(a<=.0031308,a*12.92,1.055*np.power(np.maximum(a,1e-6),1/2.4)-.055)
    Image.fromarray((a*255+.5).astype(np.uint8)).save(f'{DST}/{n}.png'); print(n,'light percentiles',np.percentile(Y[Y>.001],[5,50,95]))
