from PIL import Image,ImageDraw,ImageFilter
import random; random.seed(3)
W,H=512,440
im=Image.new('RGB',(W,H)); p=im.load()
for y in range(H):
    t=y/H; a=(52,70,102);b=(118,130,150);c=[int(a[i]*(1-t)+b[i]*t) for i in range(3)]
    for x in range(W): p[x,y]=tuple(c)
d=ImageDraw.Draw(im)
for lay,(col,base) in enumerate((((78,92,118),250),((58,70,94),310))):
    x=0
    while x<W:
        w=random.randint(40,80);h=random.randint(20,110);d.rectangle((x,base-h,x+w,H),fill=col)
        for _ in range(6):
            wx=x+random.randint(4,max(5,w-12));wy=base-h+random.randint(8,150)
            if random.random()<.6:d.rectangle((wx,wy,wx+8,wy+10),fill=random.choice([(240,188,110),(226,160,92),(150,160,170)]))
        x+=w+random.randint(-4,8)
im=im.filter(ImageFilter.GaussianBlur(3.2)); o=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(o)
for _ in range(150):
    x,y=random.randint(0,W),random.randint(0,H);r=random.uniform(1,3.2);d.ellipse((x-r,y-r,x+r,y+r*1.3),fill=(214,226,240,120))
for _ in range(16):
    x,y=random.randint(0,W),random.randint(0,H-80);d.line((x,y,x+random.randint(-3,3),y+random.randint(40,120)),fill=(205,220,238,70),width=2)
im.paste(o,(0,0),o); im.save('sky.png')
