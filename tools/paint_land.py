"""Rebuild the 2:1 pixel ground plates for Godot. Requires NumPy and Pillow."""
from math import sin
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "assets" / "world" / "land"
OUT.mkdir(exist_ok=True)
T = 24


def rgb(code):
    return tuple(bytes.fromhex(code))


def mix(a, b, t):
    return np.asarray(a) + (np.asarray(b, dtype="f") - a) * np.clip(t, 0, 1)[..., None]


def steps(draw, cx, cy, w, h, rng, greens=False):
    cut = min(w, h) * .29
    poly = [(-w+cut, -h), (w-cut, -h), (w, -h+cut), (w-1, h-cut),
            (w-cut, h), (-w+cut, h-1), (-w, h*.57), (-w+1, -h*.46)]
    poly = [(int(cx + x + rng.uniform(-.14,.14)*w), int(cy+y+rng.uniform(-.13,.13)*h)) for x,y in poly]
    draw.polygon([(u,v+2) for u,v in poly], "#273e37" if greens else "#4a5048")
    draw.polygon(poly, rng.choice(["#51675b", "#748270", "#5d7769"] if greens else ["#939482", "#838a81", "#a4a086", "#818477"]))
    draw.line(poly[:3], "#95a37c" if greens else "#bab293")
    draw.line(poly[3:6], "#384e48" if greens else "#5c665e")
    for _ in range(max(1,int(w*h*.08))):
        x = int(cx+rng.uniform(-.76,.76)*w)
        y = int(cy+rng.uniform(-.63,.63)*h)
        draw.line((x,y,x+rng.randrange(3),y),rng.choice(["#788769","#647262","#96a58b"] if greens else ["#717666","#b2b196","#9b9c8d"]))


def paint(tier):
    forest = tier < 0
    name = "heifeng" if forest else f"garden_{tier}"
    w,h = (58*T,44*T) if forest else (30*T,22*T)
    rng = Random(3682+tier)
    nr = np.random.default_rng(6211+tier)
    y,x = np.mgrid[:h,:w].astype("f") + .5
    X,Y = x/T,y/T

    def field(p, aspect=1.0):
        f = nr.random((max(2,round(h/p*aspect)),max(2,round(w/p))),dtype="f")
        return np.asarray(Image.fromarray(f).resize((w,h),Image.Resampling.BICUBIC))*2-1

    def slab(u,v,a,b,r=0):
        dx,dy = abs(X-u)-a+r,abs(Y-v)-b+r
        return np.hypot(np.maximum(dx,0), np.maximum(dy,0)) + np.minimum(np.maximum(dx,dy),0)-r

    broad, hue, med, tuft, grit = field(96), field(43), field(14,1.3),field(5,1.6),field(1.7)
    rag = .108*med + .087*tuft + .044*grit
    if forest:
        # Keep the original two shallow crossings and the east-bank collision line.
        river = 43 + np.sin((Y-.5)*.28)*2.2
        channel = np.floor(np.sin((np.floor(Y))*.28)*2.2+.5)+43
        river = channel+np.clip((river-channel)*.8,-.26,.26)
        bank = abs(X-river)-1.0+np.minimum(0,np.minimum(Y-3,41-Y))*(-1)
        bank = np.maximum(bank,np.maximum(3-Y,Y-41))
        bank = np.maximum(bank,np.maximum(1.5-abs(Y-15.5),1.5-abs(Y-30.5)))
        # The east-west route overwrites two rows of stream cells in world_stage.gd.
        ford = 22 + np.round(np.sin(np.floor(X)*.22)*2)
        bank = np.maximum(bank,1-abs(Y-ford))
        road = np.minimum(np.maximum(abs(X-28-np.cos((Y-.5)*.2)*2)-.88,abs(Y-22.5)-17.6),
                          np.maximum(abs(Y-22-np.sin((X-.5)*.22)*2)-.88,abs(X-29)-23))
        for a,b in [(8.5,8.5),(49.5,34.5)]:
            road=np.minimum(road,np.hypot(X-a,(Y-b)*1.17)-2.02)
        court = np.hypot((X-28.5)/4.24,(Y-21)/3.68)*4-4
        grass = ["102c33","214d47","3d7055","779456"]
        earth = ["354b43","756951","a88c62"]
        bank += rag*.61
    else:
        cx,cy,rx = (23.5,15,2.46) if tier<2 else (26,18,1.98)
        bank = np.hypot((X-cx)/rx,(Y-cy)/2)*2-2+.21*hue+.16*med+rag*.55
        road_width = 1.16 if tier==0 else 1.42
        if tier == 0:
            # Let the narrow trail flare and break up as it meets the stone court.
            road_width += .72 * np.exp(-((Y-10.45)/1.55)**2)
        road = abs(X-15.35-.42*np.sin(Y*1.05))-road_width
        road = np.maximum(road,10-Y)
        court = [slab(15.5,10,4.45,3,1.12),slab(15.5,10,3.56,2.28,.42),
                 slab(15.5,11,8.53,5.03,.42)][tier]
        if tier==2:
            court = np.maximum(court, -slab(9.5,14.38,2.63,2.44,.55))
        grass = [["1b3c39","3b633f","7e9145","b4b95b"],
                 ["163a3b","2b6454","628d56","a0b662"],
                 ["243d41","396355","66955c","94b969"]][tier]
        earth = ["565536","9d794e","ccac77"]
    road += .14*hue+rag*1.55
    court += rag*(.47 if tier>0 else 1.11)
    edge = np.minimum(road,court)
    natural = np.minimum(edge,bank)
    shade = np.minimum(np.minimum(X,w/T-X), np.minimum(Y,h/T-Y))
    # Broken pools of light over a darker carpet of moss. Use discrete paint values.
    level = .5+.21*broad+.15*hue+.092*med+.068*tuft+.047*grit
    level += .115*np.exp(-abs(natural)*1.5)-.30*np.clip((4-shade)/4,0,1)
    level = np.floor(level*17)/17
    a,b,c,d = [rgb(color) for color in grass]
    land = mix(a,b,level*2.1)
    land = mix(land,c,(level-.48)*3.3)
    land = mix(land,d,(level-.79)*4.25)
    path = mix(rgb(earth[0]),rgb(earth[1]),.73-.53*edge+.34*med+.29*tuft+.20*grit)
    path = mix(path,rgb(earth[2]),-.25-edge*.49+.26*hue+.27*tuft+.18*grit)
    land = mix(land,path,(.15-edge)*4.2)
    # Lay irregular cut slabs, with staggered joints and chipped, light-catching rims.
    cell_h = 13 if forest or tier==0 else 15
    cell_w = 25 if forest or tier==0 else 30
    yy=y+.78*tuft+.52*grit+med*.49
    row = np.floor(yy/cell_h)
    xx=x+(row%2)*cell_w*.5+1.15*tuft+.58*grit+med
    u,v=xx%cell_w,yy%cell_h
    corner=np.minimum(u,cell_w-u)+np.minimum(v,cell_h-v)
    seam=np.minimum(np.minimum(u,cell_w-u),np.minimum(v,cell_h-v))
    value = .46+np.sin(np.floor(xx/cell_w)*24.13+row*75.14)*.135+.09*hue+.08*med+.08*tuft+.055*grit
    value += np.where((v<2.35)|(u<1.65),.24,0)-np.where(v>cell_h-1.9,.19,0)
    value = np.where((seam<.58)|(corner<1.95),-.17,value)
    stone = mix(rgb("354944" if tier<2 else "4b5f61"),rgb("a7b6a3" if forest else "c8c1a5"),value)
    paved = np.minimum(court,road+.17) if tier>0 else court
    stone = mix(stone,land,np.maximum(.3+paved*.48+tuft*.52+hue*.23+grit*.27,0))
    land = mix(land,stone,(.045-paved)*10)
    # Mineral pool. The edge is dark below the grass lip and bright at the shallows.
    ripple = field(13,5.2)*.6 + field(32,6.5)*.58 + grit*.19
    water = mix(rgb("143748"),rgb("308a83"),.34+.17*hue+.16*ripple+.61*np.exp(-abs(bank)*2.43))
    water = mix(water,rgb("7ebda1"),(ripple-.75)*1.24)
    water = mix(water,rgb("86c7a8"),(.035-abs(bank+.193-.042*tuft))*15)
    water = mix(water,rgb("122e32"),(bank+.18)*4.15)
    land = mix(land,rgb("243c35"),(.105-abs(bank))*6.4)
    land = mix(land,water,-bank*50)
    im = Image.fromarray(land.clip(0,255).astype("uint8"))
    dr=ImageDraw.Draw(im)
    # Paint leaf clusters, tiny daisies, fallen ginkgo, fern fronds and exposed earth.
    for _ in range(w*h//25):
        ix,iy = rng.randrange(w),rng.randrange(h)
        dist=natural[iy,ix]
        if dist<-.07:
            if dist<-1 or bank[iy,ix]<0 or rng.random()>.19: continue
            col=im.getpixel((ix,iy))
            dr.line((ix,iy,ix+rng.randrange(1,4),iy),tuple(int(q*.76) for q in col))
            dr.line((ix,iy-1,ix+1,iy-1),tuple(min(255,int(q*1.25)) for q in col))
            continue
        if dist>.5 and med[iy,ix]+hue[iy,ix]*.37<rng.uniform(-.58,.62): continue
        col=im.getpixel((ix,iy))
        base=tuple(int(q*.71) for q in col)
        bright=tuple(min(255,int(q*1.16)+a) for q,a in zip(col,(17,16,4)))
        dr.line((ix-2,iy,ix+3,iy),base)
        height = rng.uniform(1.5,5.8)
        for k in range(3):
            reach=rng.randrange(1,4)*(k-1)
            ht=int(height*rng.uniform(.35,1.03))
            dr.line((ix+k-1,iy-1,ix+k-1+reach,iy-ht),bright)
        if rng.random()<.026 and shade[iy,ix]>2.8:
            bloom=rng.choice(["#f7d476","#efe8ad","#ffad74","#a6d5ac"] if not forest else ["#7ed6bb","#99c697","#eeb25e"])
            for k in range(rng.randrange(2,6)):
                px,py=ix+rng.randrange(-6,6),iy-rng.randrange(2,8)
                dr.line((px-1,py,px+1,py),bloom)
                dr.point((px,py-1),bloom)
                dr.point((px,py+1),"#af8440")
    for _ in range(w*h//92):
        ix,iy=rng.randrange(w),rng.randrange(h)
        if abs(bank[iy,ix]-.11)<.245 and (not forest or min(abs(iy/T-15.5),abs(iy/T-30.5))>1.53):
            size=rng.uniform(2.5,9.3)
            steps(dr,ix,iy,size,size*.63,rng,True)
        elif abs(edge[iy,ix]-.07)<.26 and bank[iy,ix]>.5 and rng.random()<.5:
            size=rng.uniform(1.7,4.8)
            steps(dr,ix,iy,size,size*.57,rng,True)
        elif bank[iy,ix]<-.32 and rng.random()<.35:
            dr.line((ix-4,iy,ix+rng.randrange(2,13),iy),"#79c5ba")
            dr.line((ix-1,iy+2,ix+2,iy+2),"#acd9bf")
    if tier==0:
        step_y=12.92
        for k in range(11):
            step_y += rng.uniform(.76,1.12)
            iy=step_y
            for side in (-1,1):
                if rng.random()<.26:continue
                ix=15.35+.42*sin(iy*1.05)+side*rng.uniform(.22,.48)+rng.uniform(-.09,.09)
                steps(dr,ix*T,iy*T+rng.randint(-7,7),rng.randint(5,10),rng.randint(4,7),rng)
            if rng.random()<.30:
                ix=15.35+.42*sin(iy*1.05)+rng.uniform(-.28,.28)
                steps(dr,ix*T,iy*T+rng.randint(-5,5),rng.randint(3,6),rng.randint(2,5),rng,True)
    if forest:
        for ix in range(40,47):
            iy=22+round(sin(ix*.22)*2)
            for j in range(3):
                steps(dr,(ix+.5)*T+rng.randint(-4,4),iy*T+(j-1)*14+rng.randint(-2,2),
                      rng.randint(6,10),rng.randint(4,6),rng,True)
    if not forest:
        for k in range(18):
            ix=int((cx+rng.uniform(-1.7,1.5))*T)
            iy=int((cy+rng.uniform(-1.38,1.29))*T)
            if bank[iy,ix]>-.36:continue
            r=rng.randint(3,8)
            dr.ellipse((ix-r,iy-r//2+2,ix+r,iy+r//2+2),"#133c42")
            dr.pieslice((ix-r,iy-r//2,ix+r,iy+r//2),30,330,rng.choice(["#70a458","#5f9257","#89b469"]))
            dr.arc((ix-r,iy-r//2,ix+r,iy+r//2),185,315,"#b3cd6a")
            if k%4==0:
                dr.polygon([(ix-4,iy-3),(ix-1,iy-2),(ix,iy-6),(ix+1,iy-2),(ix+4,iy-3),(ix+1,iy+1),(ix-1,iy+1)],"#ffc2ad")
                dr.point((ix,iy-1),"#fcfff0")
    # Store a small independent animation mask for water, never tied to blue material hues.
    canvas = im.convert("RGBA")
    canvas.putalpha(Image.fromarray(np.where(bank<-.22, 192, 255).astype("uint8")))
    canvas.save(OUT/(name+".png"))
    print(name,canvas.size)


if __name__=="__main__":
    for index in (-1,0,1,2):
        paint(index)
