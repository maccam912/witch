"""Rebuild Witch's hand-plotted pixel illustrations. Run with Python, Pillow & NumPy."""
from pathlib import Path
from random import Random
from math import pi, cos, sin
import numpy as np
from PIL import Image, ImageDraw, ImageColor

OUT = Path(__file__).resolve().parents[1] / 'assets' / 'art'
OUT.mkdir(exist_ok=True, parents=True)
rng = Random(9238)
pick, dice, rand = rng.choice, rng.randint, rng.random
def rgb(c):
    return ImageColor.getrgb('#' + c) if isinstance(c, str) else c

def mix(a, b, t):
    return tuple(round(i + (j - i) * t) for i, j in zip(rgb(a), rgb(b)))

def work(img, x=0, y=0):
    global art, ink, dx, dy
    art, ink, dx, dy = img, ImageDraw.Draw(img), x, y

def coords(points):
    return [(round(x + dx), round(y + dy)) for x,y in points]

def dot(x,y,c):
    ink.point(coords([(x,y)]), rgb(c))

def box(x,y,w,h,c):
    if min(w,h)>0:
        ink.rectangle(coords([(x,y),(x+w-1,y+h-1)]),rgb(c))

def disc(x,y,r,c,ry=None):
    ry = r if ry is None else ry
    ink.ellipse(coords([(x-r,y-ry),(x+r,y+ry)]),rgb(c))

def poly(pts,c):
    ink.polygon(coords(pts),rgb(c))

def line(pts,c,w=1):
    ink.line(coords(pts), rgb(c), width=w, joint='curve')

def star(x,y,c,r=2):
    box(x-r+1,y,2*r-1,1,c)
    box(x,y-r,1,2*r+1,c)
    if r>2:
        box(x-1,y-1,3,3,c)

def fog(x,y,r,c,strength=.5):
    patch = art.crop((x+dx-r,y+dy-r,x+dx+r+1,y+dy+r+1))
    yy,xx = np.mgrid[-r:r+1,-r:r+1]
    amount = np.clip(1 - np.sqrt(xx*xx+yy*yy)/r,0,1)**2 * strength
    array = np.asarray(patch).copy()
    array[:,:,:3] = np.clip(array[:,:,:3]+amount[:,:,None]*np.array(rgb(c)), 0,255)
    art.paste(Image.fromarray(array),(x+dx-r,y+dy-r))

def glow():
    yy,xx = np.mgrid[-64:65,-64:65]
    alpha = np.clip(1-np.sqrt(xx*xx+yy*yy)/64,0,1)**2
    halo = Image.new('RGBA',(129,129),(255,255,255))
    halo.putalpha(Image.fromarray((alpha*255).astype('uint8')))
    halo.save(OUT/'glow.png')

# A windswept evergreen. Branches extend differently each side of the trunk.
def pine(x,y,h,c):
    w=h*.19
    a=dice(-2,2)
    line([(x,y),(x+a,y-h)],c,max(1,h//45))
    t=1
    while t<h*.92:
        xx = x + a * (1-t/h)
        yy = y-h+t
        for s in [-1,1]:
            length=(.16+.94*t/h)*w*(.55+rand()*.58)
            fall=length*(.3+rand()*.55)
            poly([(xx,yy-length*.5),(xx+s*length*.48,yy+fall*.28),
                  (xx+s*length,yy+fall*.75),(xx+s*length*.7,yy+fall*.6),
                  (xx+s*length*.92,yy+fall),(xx+s*length*.3,yy+fall*.55),
                  (xx+s*length*.48,yy+fall),(xx,yy+fall*.65)],c)
            if h>35:
                for _ in range(3):
                    p = rand()
                    px, py = xx+s*p*length, yy+fall*p*.8
                    line([(px,py),(px+s*(1+length*.15),py+1+fall*.3)],c)
        t+=max(2,t*.09)+rand()*min(2,h*.04)

def ridge(points,base,c,jagged=2,trees=0):
    ys=[]
    for (x1,y1),(x2,y2) in zip(points,points[1:]):
        off=0
        for x in range(x1,x2):
            off=.84*off+(rand()-.5)*jagged
            y=round(y1+(y2-y1)*(x-x1)/(x2-x1)+off)
            ys.append((x,y))
            box(x,y,1,base-y,c)
    if trees:
        for x,y in ys:
            if rand()<.42:
                pine(x,y+trees//8,dice(trees//4,trees),c)

def sky():
    yy,xx = np.mgrid[0:270,-352:672]
    r = np.hypot(xx-332, yy-81)
    ramp=np.clip((yy+12)/190,0,1)**1.22
    colors = np.array(rgb("12152f"))[None,None,:]*(1-ramp[:,:,None])+np.array(rgb('80a9a6'))[None,None,:]*ramp[:,:,None]
    for radius, tint, k in [(250,"44828f",.68),(150,"7bc9bb",1),(108,"f6b569",.88),(80,"ffefb6",1),(67,"fff4b8",1)]:
        alpha=np.clip(1-r/radius,0,1)**1.25*k
        colors=colors*(1-alpha[:,:,None])+np.array(rgb(tint))[None,None,:]*alpha[:,:,None]
    dither = (np.random.default_rng(244).random(xx.shape)-.5)*.39
    colors=(colors/4+dither[:,:,None]).round()*4
    work(Image.fromarray(np.clip(colors,0,255).astype('uint8')),352)
    for _ in range(560):
        x,y=dice(-30,560),dice(0,131)
        dot(x,y,mix("19304a",pick(["a6ffd9","fff4af","fff9e8","8ac7db"]),rand()**1.7))
    for x,y in [(211,42),(284,17),(247,76),(384,25),(425,64),(406,90),(239,28),(202,88),(158,24),(105,39)]:
        fog(x,y,12,"e5985b",.7)
        star(x,y,"fffbc9",pick([2,3]))
    # Segmented orrery around the moon.
    for rad,skip,c in [(66,4,"b1d4aa"),(68,23,"f4daa5"),(74,1,"79a1a3")]:
        for i in range(720):
            if (i//skip)%8 in (0,1,2):
                a = i*pi/360
                dot(332+rad*cos(a),81+rad*sin(a),c)
    for i in range(16):
        a = 2*pi*i/16
        x,y=332+68*cos(a),81+68*sin(a)
        disc(x,y,2,"6e948b")
        star(x,y,"ffe6a3",2)
    disc(332,81,56,'efbe79')
    disc(332,81,55,'fff8ce')
    disc(332,81,53,'ffefa9')
    disc(333,79,52,'fff7c5')
    for _ in range(200):
        x,y=dice(280,384),dice(29,132)
        if 31<np.hypot(x-332,y-81)<48 and ((sin(x*.19)+sin(y*.25))*.48+rand()*.5)>.58:
            disc(x,y,dice(1,4),pick(['fff1b7','ffefb2','fff2b8']))
    fog(332,81,69,'fffff2',.6)

def cloud(x,y,w,h,c,light,s):
    # Long ribbon clouds, lit along the edge nearest the moon.
    points=[]
    for _ in range(int(w*.32)):
        t=rand()
        hh=h*(.08+.92*sin(t*pi)**2)
        xx=round(x+(t-.5)*w)
        yy=round(y-hh*(.12+rand()*.6))
        points.append((xx,yy,int(2+rand()*hh*.93),int(1+rand()*hh*.63)))
    for xx,yy,a,b in points:
        disc(xx+s,yy-1,a,light,b)
    for xx,yy,a,b in points:
        disc(xx,yy,a,c,b)
        if rand()<.4:
            box(xx-a-3,yy+b,2*a+dice(6,30),1,c)
    for _ in range(13):
        box(x+dice(-w//2,w//2),y+dice(1,6),dice(4,25),1,pick([c,c,light]))

def spire(x,y,w,h,roof,side,lit,trim,lit_windows=True):
    # y is the eave line, h the tower, roof the steeple height.
    box(x-w,y,w*2+1,h,side)
    box(x+w//3,y,w*2//3+1,h,lit)
    if w>=6:
        for i in range(30):
            box(x+dice(-w,w-2),y+dice(0,h-1),dice(1,3),1,pick([side,lit]))
        box(x-w-1,y+2,w*2+3,2,side)
        box(x-w,y+5,w*2+2,1,lit)
        box(x-w-1,y+7,w*2+3,1,side)
    poly([(x-w-2,y),(x-w*.52,y-roof*.32),(x,y-roof),(x+w*.55,y-roof*.30),(x+w+2,y)],side)
    poly([(x,y-roof+3),(x+w*.52,y-roof*.32),(x+w+2,y),(x+1,y)],lit)
    line([(x,y-roof+1),(x+w*.55,y-roof*.32),(x+w+2,y)],trim)
    line([(x,y-roof-5),(x,y-roof+3)],side)
    dot(x,y-roof-5,trim)
    if roof>=22:
        disc(x,y-roof,1,side)
        line([(x,y-roof-5),(x-4,y-roof-5),(x-8,y-roof-3),(x-4,y-roof-3),(x,y-roof-4)],side)
    win=max(1,w//4)
    for k in range(-w+2,w-1,win+2):
        for j in range(10,h-3,10):
            c=pick(["ffda80","fff2ad","f2995b","c07958",lit,lit]) if lit_windows else lit
            box(x+k,y+j,win,min(5,h-j),c)
            dot(x+k,y+j-1,c)
    if w>5:
        for j in range(17,h-3,11):
            box(x-w-2,y+j,w*2+4,1,side)
            box(x-w-1,y+j+1,w*2+3,1,lit)

def castle():
    # Lower roofs of a ruined abbey and the ivory clock face.
    back=('3b5671','667b84','f4cd8e')
    mid=('263957','38506b','c69a79')
    front=('1a2540','273b59','ac8170')
    for x,y,w,h in [(225,133,4,12),(240,115,5,16),(257,100,6,18),(273,92,4,20),(308,95,4,14),(328,116,5,19),(347,144,5,18)]:
        spire(x,y,w,168-y,h,*back)
    for x,y,w,h in [(226,149,5,16),(249,123,5,21),(267,119,10,19),(282,116,6,23),(312,105,7,23),(323,127,5,15),(339,144,5,14)]:
        spire(x,y,w,175-y,h,*mid)
    spire(292,76,10,82,36,*mid)
    for x in [283,301]:
        spire(x,80,2,19,14,*front)
    for y in [88,92,108]:
        box(280,y,24,2,front[0])
        box(282,y,22,1,front[1])
    for i in range(5):
        box(285+3*i,81,2,7,'1b243d')
        box(285+3*i,82,1,5,'ffe498')
    disc(292,99,9,front[0])
    disc(292,99,7,'ac7560')
    disc(292,99,6,'ffbe6a')
    disc(292,99,5,'ffeb92')
    line([(292,94),(292,99),(295,101)],front[0])
    for i in range(12):
        dot(292+5.5*cos(i*pi/6),99+5.5*sin(i*pi/6),front[1])
    for x,y,w,h in [(239,146,5,21),(262,138,9,22),(277,123,5,25),(286,131,6,15),(299,126,5,17),(305,132,5,19),(316,145,4,13)]:
        spire(x,y,w,177-y,h,*front)
    for i in range(18):
        x=dice(226,333)
        y=round(151+abs(x-280)*.15+dice(-5,6))
        spire(x,y,dice(2,4),181-y,dice(4,12),*front)
    for x,y in [(292,99),(271,142),(284,90),(301,135),(318,118),(254,144),(236,148)]:
        fog(x,y,16,"f98a41",.42)

def landscape():
    sky()
    cloud(191,64,146,16,'304a66','557586',1)
    cloud(461,87,145,16,'395472','91a8a2',-1)
    cloud(236,87,91,9,'567e8c','c2c698',1)
    cloud(390,104,95,9,'7b9396','efc890',-1)
    cloud(215,119,152,22,'6d8596','cfb892',1)
    cloud(353,116,80,6,'c1ab90','f6d597',-1)
    cloud(415,127,114,9,'789599','c1b38d',-1)
    # Flying silhouettes.
    for x,y,s in [(334,72,1),(345,66,.7),(325,68,.55),(355,77,.7),(350,85,.42),(364,70,.5)]:
        line([(x-5*s,y-2*s),(x-2*s,y-s),(x,y+s),(x+2*s,y-2*s),(x+4*s,y-3*s)],'56475a')
        dot(x,y,'56475a')
    ridge([(-352,102),(112,86),(204,102),(246,134),(286,114),(332,140),(387,104),(432,128),(490,72),(672,55)],270,'587789',4)
    ridge([(-352,153),(150,78),(238,147),(271,129),(333,149),(411,122),(487,94),(672,167)],270,'415b76',3,10)
    ridge([(-352,140),(150,137),(218,167),(268,137),(324,175),(386,155),(451,122),(535,90),(672,158)],270,'334969',3,14)
    castle()
    ridge([(-352,129),(144,127),(201,166),(230,164),(252,155),(281,141),(314,159),(348,178),(433,138),(501,139),(672,134)],270,'1b2643',3,8)
    for i in range(280):
        x=dice(235,345)
        y=153+dice(0,24)+abs(x-282)//4
        box(x,y,dice(1,2),dice(1,2),pick(['d18b60','f9ad61','ffdc88','77606a','ae6957']))
    for i in range(16):
        fog(dice(250,330),dice(159,173),dice(10,23),'e68340',.24)
    mist(177,27,'968b9a',.75)
    ridge([(-352,100),(119,72),(193,126),(237,171),(263,184),(312,202),(348,177),(420,148),(672,82)],270,'1d304b',2,24)
    mist(200,35,'5e8290',.83)
    ridge([(-352,76),(174,100),(204,149),(242,185),(276,208),(327,219),(398,178),(538,121),(672,87)],270,'152237',2,34)
    mist(229,30,'47798a',.82)
    ridge([(-352,29),(160,117),(198,158),(264,222),(297,242),(384,214),(416,163),(508,113),(672,67)],270,'10182f',2,47)
    mist(247,32,'39485c',.63)
    for x,y,h in [(210,196,102),(233,207,73),(229,217,60),(256,230,38),(317,239,59),(340,214,69),(429,207,99)]:
        pine(x,y,h,'0c1329')
    ridge([(-352,124),(156,106),(183,175),(238,196),(261,235),(305,256),(363,221),(414,195),(472,149),(672,76)],270,'0d1123',2,32)

def mist(y,h,c,density):
    a=np.array(art)
    yy,xx=np.mgrid[0:a.shape[0], 0:a.shape[1]] - np.array([0, dx])[:,None,None]
    t=(yy-y+np.sin(xx*.032+yy*.1)*4+np.sin(xx*.083+yy*.067)*2+np.sin(xx*.021-yy*.44)*1.5)/h
    m=np.round(np.clip(1-abs(t),0,1)**1.75*12)/12*density
    work(Image.fromarray((a*(1-m[:,:,None])+np.array(rgb(c))[None,None,:]*m[:,:,None]).astype('uint8')),352)

def old_tree():
    shadow,leaf,lit,edge='0b0e20','131531','30223b','52334b'
    def limb(x,y,ang,w,l,depth):
        x1=x+cos(ang)*l
        y1=y+sin(ang)*l
        line([(x,y),(x1,y1)],shadow,max(1,int(w)))
        if w>5:
            line([(x-3,y),(x1-3,y1)],leaf,max(1,int(w*.22)))
        if depth>0:
            limb(x1,y1,ang+rand()*.75-.38,w*.8,l*(.7+rand()*.29),depth-1)
            limb(x1,y1,ang+pick([1,-1])*(.4+rand()*.7),w*.44,l*.61,depth-1)
        else:
            for _ in range(30):
                xx=x1+dice(-17,17)
                yy=y1+dice(-8,8)
                disc(xx,yy,dice(2,6),pick([shadow,shadow,leaf]),dice(1,4))
                if rand()<.4:
                    box(xx+dice(-5,4),yy+dice(3,8),dice(1,4),dice(1,2),pick([leaf,lit,edge]))
    limb(502,214,-1.8,46,59,6)
    limb(491,126,-2.15,18,41,5)
    limb(493,29,-3.04,17,34,5)
    limb(501,44,-2.63,21,36,5)
    for i in range(15):
        x=dice(367,470)
        y=dice(0,16)
        line([(x,y),(x-2,y+9),(x-1,y+17),(x-1,y+dice(18,33))],leaf)
        for j in range(6):
            box(x+dice(-5,1),y+dice(8,27),dice(1,3),1,pick([shadow,leaf,lit]))
    for x,y in [(441,21),(466,27),(411,16)]:
        for k in range(120):
            xx=x+dice(-33,34)
            yy=y+dice(-21,20)
            disc(xx,yy,dice(2,7),pick([shadow,leaf,shadow,shadow]),dice(1,4))
            if yy>y+10:
                box(xx,yy+dice(4,14),dice(1,4),dice(1,2),pick([lit,edge,leaf]))
    box(505,0,167,270,shadow)

def overlook():
    old_tree()
    fog(382,159,85,'b7a383',.64)
    base='090b1d'
    pts=[(314,217),(321,212),(335,211),(342,207),(355,206),(366,208),(384,209),(399,207),(425,207),(444,201),(461,199),(508,179),(672,174)]
    poly(pts+[(672,270),(337,270),(333,253),(342,246),(343,235),(324,231),(322,224),(316,223)],base)
    for i in range(30):
        x=dice(324,469)
        y=dice(214,246)+(4 if x<342 else 0)
        w=dice(2,12)
        h=dice(2,6)
        if x<343 and y>224: continue
        poly([(x,y),(x+w,y),(x+w-2,y+h),(x+2,y+h)],pick(['21182c','111229','161328']))
        box(x,y,w,1,pick(['301c34','1c1c32']))
    # Shaft-stone runes.
    for x,y in [(341,218),(350,221),(359,223)]:
        line([(x-2,y),(x,y-2),(x+2,y),(x,y+2),(x-2,y)],'57434a')
        dot(x,y,'e2955b')
        line([(x,y+2),(x,y+6)],'57434a')
    # Exposed roots, grasses, mushrooms, fire lilies.
    for i in range(22):
        x=dice(322,438)
        y=212 if x<339 else 206
        c=pick(['39233c','27213a','462b3d','101027'])
        for a in range(dice(8,44)):
            x+=pick([0,-1,0,1])
            if rand()<.5:
                box(x,y+a,dice(2,5),1,c)
            dot(x,y+a,c)
    for (x,y),(xx,yy) in zip(pts,pts[1:]):
        for a in range(x,xx):
            b=round(y+(yy-y)*(a-x)/(xx-x))+dice(-1,1)
            box(a,b,1,dice(3,9),pick(['2b2137','251f38','39243b']))
            for _ in range(5):
                box(a+dice(-1,2),b+dice(-2,5),dice(1,3),dice(1,2),pick(['251e37','61394a','38263a','9b5147','be674e']))
            h=round((1+sin(a*.17))*3+2)
            line([(a,b+1),(a+dice(1,4),b-dice(2,h))],pick(['f39556','a45248','6b3a46','391e32']))
            if rand()<.17 and abs(a-388)>20:
                h=dice(5,15)
                line([(a,b),(a+1,b-h)],'914445')
                disc(a+1,b-h,2,'be4049',1)
                box(a+1,b-h-1,2,2,'ffad60')
    for x,y,r in [(331,209,3),(425,205,4),(432,203,3),(450,204,5),(363,213,3),(371,217,2),(474,201,4)]:
        box(x,y-r*2,2,r*2,'705161')
        disc(x,y-r*2,r,'9a3035',r//2)
        line([(x-r,y-2*r),(x-1,y-3*r+1),(x+2,y-2*r-1)],'ff8758')
        dot(x+1,y-r*2,'ffeca2')
    for i in range(75):
        x=dice(365,535)
        y=dice(222,258)
        r=dice(4,16)
        line([(x,y+r),(x+dice(-11,10),y)],base,2)
        if rand()<.57:
            disc(x,y+6,r,base,r//2)
    for i in range(5):
        x=dice(414,465)
        y=dice(202,211)
        fog(x,y,19,'f54a2c',.33)
    # Left and right falloff keeps text legible at every aspect ratio.
    a=np.array(art)
    yy,xx = np.mgrid[0:a.shape[0], 0:a.shape[1]] - np.array([0, dx])[:,None,None]
    m = np.maximum(np.clip((235-xx)/132,0,1),np.clip((xx-448)/67,0,1))
    m = (m*m*(3-2*m))*.85
    work(Image.fromarray((a*(1-m[:,:,None])+np.array(rgb('090c20'))[None,None,:]*m[:,:,None]).astype('uint8')),352)

def pilgrim():
    # The traveller, seen from behind, stands with one boot on the brink.
    body='100c21'
    plum='251731'
    mauve='432542'
    lit='8b4355'
    edge='e6856b'
    gold='ffbc56'
    pale='fff0a7'
    for boot in [[(375,182),(386,180),(382,204),(379,207),(367,207),(368,204),(374,201)],
                 [(386,183),(398,183),(400,207),(389,208),(390,202),(392,200)]]:
        poly(boot,body)
    line([(375,192),(374,201),(369,204),(367,206)],edge)
    line([(390,194),(391,201),(389,206)],mauve)
    box(374,198,7,2,'723c42')
    box(392,201,6,1,'623641')
    box(375,198,2,2,gold)
    # Coat and pointed bias-cut hem.
    cloak=[(379,146),(395,143),(410,157),(414,167),(425,175),(434,178),
           (426,181),(421,186),(429,189),(419,190),(414,193),(406,190),
           (408,195),(398,194),(389,190),(381,195),(373,193),(364,197),
           (370,181),(372,158)]
    poly(cloak,body)
    poly([(378,153),(398,151),(407,170),(419,177),(404,176),(416,188),(403,185),(389,166),(392,185),(384,189),(384,177),(374,189),(367,194),(371,182)],plum)
    poly([(378,152),(399,155),(407,167),(412,172),(400,167),(407,171),(396,168),(383,160),(376,164),(372,177)],mauve)
    poly([(378,171),(380,180),(370,191),(374,184)],mauve)
    poly([(396,161),(398,171),(406,182),(402,174)],mauve)
    line([(372,160),(370,182),(364,196)],edge)
    line([(371,181),(374,184),(367,195)],lit)
    line([(368,193),(373,190),(381,192),(389,187),(400,192),(403,191)],'a2574e')
    line([(411,188),(419,188),(414,186),(422,180),(428,179)],'8e474b')
    star(389,184,'dd8753')
    # Hand and wand.
    poly([(378,152),(366,167),(358,161),(354,167),(364,176),(375,175),(381,169)],body)
    line([(377,153),(367,164),(359,161),(355,167)],edge,2)
    line([(376,157),(365,169),(360,167)],mauve,3)
    line([(363,162),(359,170)],gold)
    line([(365,163),(361,171)],'b35345')
    line([(358,162),(355,160),(354,163),(355,165),(358,165)],'ffbe7f',2)
    line([(345,137),(360,173)],body,3)
    line([(344,137),(359,173)],gold)
    line([(347,144),(351,147),(351,141)],edge)
    disc(345,138,5,'8f4d4a')
    disc(345,138,4,'ffc979')
    disc(345,137,2,pale)
    line([(344,144),(350,142),(351,146),(347,149)],'ea7943')
    star(345,136,'ffffd5',3)
    # Head, face, luminous eye, cream hair and earring.
    disc(386,137,12,body)
    poly([(374,129),(375,137),(371,141),(376,144),(378,149),(386,147),(387,137)],'4c293e')
    poly([(373,130),(375,138),(379,140),(384,137),(385,131)],body)
    line([(374,133),(375,137),(372,141),(376,143),(377,146)],'ffb274')
    box(377,137,2,3,pale)
    poly([(385,129),(398,129),(401,140),(412,145),(423,145),(411,150),
          (400,149),(408,154),(399,154),(387,147),(384,139),(381,142)],'9a5361')
    poly([(386,129),(396,131),(402,142),(413,147),(401,146),(395,143),(395,147),(389,144)],'ffbf83')
    line([(386,132),(389,141),(396,148),(403,150)],pale)
    line([(397,132),(403,140),(415,144),(422,143)],'ffc47a')
    line([(385,137),(383,141),(385,145)],gold)
    star(383,144,pale)
    # Broad-brimmed hat, asymmetrical crown bent over with a charm at the end.
    poly([(351,131),(362,126),(370,123),(380,103),(392,95),(406,98),
          (416,106),(407,104),(398,105),(396,109),(402,120),(418,123),
          (428,121),(435,117),(432,124),(423,130),(407,135),(392,136),
          (372,133),(360,134)],body)
    poly([(371,125),(381,104),(391,96),(403,99),(393,102),(386,109),(382,119)],mauve)
    poly([(383,108),(392,96),(401,98),(394,98)],lit)
    poly([(379,120),(393,111),(389,111),(397,107),(399,116)],plum)
    line([(369,124),(378,107),(382,102),(392,95),(405,98),(414,105)],'faab70')
    line([(369,123),(381,104),(391,99)],'ee7a58')
    line([(372,124),(391,118),(405,120)],'ad3448',4)
    line([(372,122),(391,116),(404,118)],'f76548')
    disc(383,121,4,'7e3947')
    disc(383,121,3,gold)
    disc(384,120,2,'9d3841')
    star(385,121,pale)
    poly([(351,131),(373,123),(390,122),(413,126),(426,123),
          (413,129),(388,126),(370,128)],mauve)
    line([(351,131),(361,127),(374,124),(390,123),(408,126),(419,125),(431,120)],edge)
    line([(352,131),(369,130),(381,131)],lit)
    line([(351,131),(362,127),(372,125)],pale)
    line([(414,105),(414,109),(416,111),(416,114)],'a45250')
    star(416,114,gold,3)
    dot(416,114,pale)
    # Cross-body satchel and buckles.
    line([(398,153),(378,173)],'683045',3)
    line([(397,153),(377,173)],'bd654b')
    poly([(374,167),(386,168),(388,177),(384,181),(374,179),(372,176)],body)
    box(374,169,12,9,'6d2e3b')
    poly([(374,168),(385,169),(385,172),(379,174),(374,171)],'a4453b')
    line([(374,168),(385,169)],gold)
    box(378,173,3,3,gold)
    dot(379,174,'fef6aa')
    line([(373,170),(373,176),(375,178)],'f49557')
    # Scarf knot.
    poly([(374,144),(388,148),(402,144),(400,153),(383,159),(374,155),(371,151)],'81203b')
    poly([(373,144),(382,147),(393,147),(387,150),(402,145),(395,154),(378,154),(374,151)],'da3342')
    line([(372,146),(383,150),(397,147)],'ff7750',2)
    line([(373,146),(380,148)],pale)
    line([(374,153),(382,155),(390,154)],'ff704b')

def tails(t):
    for upper in [False, True]:
        for i in range(61 if upper else 49):
            u=i/60
            y=(148-18*u if upper else 151+11*u) + sin(6.65*u-t*pi*2)*u*6 + sin(10*u-2.1)*3.5
            h=round(8-5*u+sin(7*u)*1.5)
            if upper and i>55: h=max(1,60-i)
            x=396+i
            box(x,y,1,h,'941e35' if upper else '63192e')
            box(x,y,1,max(1,h-2),'fa4540' if upper else 'c32c3a')
            dot(x,y,'ff874e' if upper else 'ff6846')
            if i in [4,6,31,32,52,55]:
                box(x,y+1,1,h-2,'ffb655' if upper else 'ff6e42')

def extend_sky():
    # Additional night sky on squarer displays. Continue the light from
    # above the town and let the newer clusters of leaves frame the view.
    state=rng.getstate()
    rng.seed(140)
    plate=art
    yy,xx=np.mgrid[-120:0,-352:672]
    top=np.array(rgb('090c20'))[None,None,:]
    t=np.clip(1+yy/92,0,1)**1.8
    start=np.array(plate)[0,:,:]
    # Suppress single-pixel stars on the join, then taper into the twilight.
    ramp=np.median(np.stack([np.roll(start,i,0) for i in range(-2,3)]),axis=0)
    ramp[708:]=np.linspace(ramp[707],rgb('090c20'),len(ramp)-708)
    sky=(ramp[None,:,:]-top)*t[:,:,None]+top
    work(Image.new('RGB',(1024,510),rgb('090c20')),352,120)
    art.paste(Image.fromarray(sky.astype('uint8')))
    art.paste(plate,(0,120))
    for _ in range(240):
        x,y=dice(-32,476),dice(-100,-1)
        dot(x,y,mix('0e1026','a0e2ed',rand()**2*.74))
    for x,y in [(201,-20),(300,-31),(338,-12),(62,-43),(113,-24),(176,-51),(158,-73)]:
        fog(x,y,12,'fc995b',.6)
        star(x,y,'fff1bf',pick([2,3]))
    for x in range(356,537):
        edge=round(-7-16*sin((x-356)*.061)+dice(-6,2))
        if x<374:
            edge=-4-dice(0,5)
        box(x,edge,1,1-edge,'0b0e20')
        for _ in range(3):
            xx=x+dice(-7,7)
            yy=edge+dice(-4,5)
            disc(xx, yy, dice(2,5), pick(['131531','0b0e20','0b0e20']),dice(2,5))
            if rand()<.3:
                box(xx-2,yy-6,dice(2,4),2,'30223b')
    rng.setstate(state)

def title():
    landscape()
    overlook()
    pilgrim()
    fog(345,138,26,'ff913d',.71)
    fog(345,138,11,'ffad44',.91)
    fog(416,114,9,'ffae48',.65)
    for x,y in [(338,143),(349,124),(342,130),(352,142),(357,154),(340,158),(367,157)]:
        dot(x,y,pick(['ffc053','ff7f5a','fff8ab']))
    extend_sky()
    art.save(OUT/'vespers.png')
    work(Image.new('RGBA',(66*8,54)), -394,-118)
    global dx
    for f in range(8):
        dx=-394+66*f
        tails(f/8)
    art.save(OUT/'ribbon.png')

def icon():
    # Square adaptive-safe portrait at 4x pixel scale.
    work(Image.new('RGB',(128,128),rgb('233751')),64-388,64-138)
    fog(388,138,81,'5cbfc5',.95)
    disc(388,138,47,'ffaa56')
    disc(388,138,46,'ffda79')
    disc(388,138,43,'ffed95')
    fog(378,119,53,'fffde7',1)
    for x in range(320,465,6):
        pine(x,208,dice(29,63),'395168')
        pine(x+2,208,dice(23,56),'151a35')
    pilgrim()
    tails(0)
    for x,y in [(350,124),(366,111),(409,87),(422,158),(338,154),(430,138)]:
        star(x,y,'fff6c6',2)
    fog(345,138,20,'ff913d',.82)
    fog(345,138,11,'ffad44',.91)
    art.resize((512,512),Image.Resampling.NEAREST).save(OUT/'icon.png')

D = '130f27'
F = 'fff9be'
G = 'ffb54d'

def wander(frame,stance):
    # Body origin. Feet touch y=7. Scarf is independent, drawn along velocity.
    step=sin(frame*pi/4)
    bob=0
    if stance==1: bob=-round(abs(step))
    if stance==0: bob=int(frame==3 or frame==4)
    for side in [-1,1]:
        x=side*2-1
        k=0 if stance==0 else (side if stance==2 else round(step*side*2))
        y=7 if stance==0 else (6 if stance==2 else 7+min(0,k))
        line([(x,3),(x+k,y)],D,2)
        box(x+k,y,3,1,'492741')
        dot(x+k+2,y,'bb675b')
    global dy
    dy+=bob
    poly([(-3,-1),(2,0),(3,4),(-2,6),(-6,4)],'321d47')
    poly([(-3,0),(-1,1),(-2,4),(-5,4)],'7c4490')
    line([(-6,4),(-3,5),(3,4)],'c98780')
    box(-3,1,3,3,'b7543a')
    box(-3,1,3,1,'f88846')
    dot(-2,2,F)
    box(-4,-6,8,5,D)
    box(-3,-4,3,3,'f99465')
    line([(-4,-2),(-2,-4),(-2,-2)],'ffdc89')
    dot(2,-3,F)
    dot(2,-2,G)
    dot(0,-3,F)
    line([(-3,-1),(0,0),(3,-1)],'eb353f',2)
    box(-3,-1,3,1,'ff8e48')
    dot(3,-1,'ffa750')
    # Crooked hat.
    poly([(-8,-7),(-5,-6),(-4,-8),(-4,-10),(-7,-11),
          (-3,-12),(0,-11),(4,-6),(8,-5),(5,-4),(-4,-5)],'291c40')
    line([(-7,-11),(-3,-12),(0,-11),(3,-7)],'bd8184')
    line([(-4,-9),(-1,-10),(2,-8)],'6d4285')
    line([(-5,-7),(-1,-7),(3,-6)],'ed4c49')
    line([(-8,-7),(-5,-6),(4,-5),(7,-5)],'8f5377')
    box(0,-7,2,2,G)
    dot(1,-7,F)
    dot(-7,-10,G)
    dy-=bob

def moth(t):
    flap=sin(t)
    for s in (-1,1):
        x=round(7+s*0+1.25*cos(t))
        y=round(-2+flap*5)
        poly([(s,1),(s*3,y-1),(x*s,y-2),(s*6,y+2),(s*3,2),(s*4,4),(s*2,3)],'942e68')
        poly([(s,0),(s*3,y-1),(x*s,y-2),((x-1)*s,y+1),(s*3,1)],'ed5281')
        line([(s*3,y-1),(x*s,y-2)],'ffa78c')
        dot(s*5,y,D)
        dot(s*3,2,G)
    box(-1,-2,3,6,'622c5e')
    box(-2,-2,5,3,D)
    for s in (-1,1):
        box(s,-1,1,2,'fff494')
        dot(s*2,-3,'ff739a')
        dot(s*3,-4,G)
    dot(0,3,'ff6468')

def toad(t):
    y=round(sin(t))
    disc(-1,0,7,'2c5750',5)
    disc(-2,-2,6,'81b938',3)
    disc(-5,3,4,'68933c',3)
    line([(-8,3),(-6,1),(-4,1)],'cef251')
    box(-7,5,5,2,'40663a')
    box(2,4,2,3,'7ab93e')
    box(3,6,3,1,'d4e44c')
    disc(2,2,4,'bddd49',2)
    disc(3,2,3,'f2f582',1)
    disc(1,y-2,6,'679633',4)
    box(-3,y-1,11,3,'abdb36')
    box(-3,y,12,1,D)
    dot(5,y+1,'d4f862')
    for x in (0,6):
        disc(x,y-4,2,'ccea6e')
        box(x-1,y-5,3,3,D)
        box(x,y-5,2,2,'ffa13d')
        dot(x+1,y-5,F)
    dot(-3,y-3,'496935')
    dot(-5,y-4,'cbe937')
    dot(-6,y-1,'4e6c3c')

def wisp(t):
    for i in range(6):
        a=i*pi/3+t/3
        line([(4*cos(a),4*sin(a)),(7*cos(a-.21),7*sin(a-.21)),(8*cos(a-.49),8*sin(a-.49))],'558cf6')
        dot(8*cos(a-.49),8*sin(a-.49),'9ef9ff')
    disc(0,0,5,'4959c0')
    disc(0,0,4,'82edfc')
    disc(0,0,3,D)
    disc(1,0,2,'9054ca')
    box(1,-2,1,5,'fff5ee')
    dot(3,-1,'ffffff')
    line([(-3,2),(0,4),(3,2)],'63a6ea')

def briar(t):
    for s in (-1,1):
        line([(0,1),(2*s,5),(5*s,5),(6*s,3),(5*s,2)],'597748',2)
        line([(0,3),(5*s,6),(5*s,8),(7*s,8)],'a5ad3f')
        dot(s*5,2,'ffc955')
    line([(0,8),(0,0)],'8e9b36',3)
    line([(0,7),(2,5),(0,3),(1,1)],'ddc649')
    y=round(sin(t))-4
    for i in range(7):
        a=i*2*pi/7+sin(t)*.33
        x1,y1=4*cos(a),y+4*sin(a)
        disc(x1,y1,2,'bd3142')
        dot(x1,y1,'ff9a35')
        dot(6*cos(a),y+6*sin(a),G)
    disc(0,y,4,'f56631')
    disc(0,y,3,'7a2437')
    disc(1,y,2,D)
    box(1,y-1,2,2,'fffda2')
    dot(-1,y-1,'ff4e24')

def owl(t):
    h=round(sin(t)*6)
    for s in (-1,1):
        poly([(s*3,0),(s*6,h-3),(s*10,h-4),(s*9,h),(s*7,h),(s*8,h+2),(s*5,h+3),(s*3,5)],'536bc3')
        line([(s*3,0),(s*6,h-3),(s*10,h-4)],'c0faff',2)
        line([(s*5,1),(s*8,h-1)],'94bbf5')
        dot(s*7,h+2,'fdfefa')
    disc(0,2,5,'5671a5',6)
    disc(1,2,4,'bfe3fa',4)
    for s in (-1,1):
        line([(s*2,6),(s*3,8),(s*4,7)],G)
        poly([(0,-4),(s*6,-8),(s*5,-4),(s*6,-2),(s*4,1),(0,3)],'eefffa')
        disc(s*3,-2,2,'2b204c')
        dot(s*3,-2,'ffe595')
        dot(s*4,-2,'f16965')
        line([(s,-4),(s*4,-5),(s*5,-6)],'629bec')
    line([(-1,0),(0,1),(1,0)],G)
    dot(0,4,'6384d9')

def sovereign(t):
    # Lunar court, a crown of horns floating inside a broken gilded ring.
    for i in range(360):
        if (i+round(3*sin(t)))%45>=7:
            a=i*pi/180
            dot(21*cos(a),21*sin(a)-3,'c57262')
            dot(20*cos(a),20*sin(a)-3,'77405e')
    for i in range(8):
        a=i*pi/4+.22
        x,y=20.5*cos(a),20.5*sin(a)-3
        disc(x,y,2,'7b3763')
        star(x,y,'ffce65' if i%2==0 else 'f66660',2)
    for s in [-1,1]:
        # Wings of brass, trailing robes.
        for i in range(4):
            h=round(sin(t+i*.65)*2)
            p=24-i*3
            y=-6+i*5+h
            poly([(s*3,-1),(s*(p-4),y),(s*p,y-6),(s*(p-2),y+2),(s*(p-6),y+6),(s*5,6)],'74315b')
            line([(s*5,4),(s*(p-4),y+2),(s*p,y-6)],'ec7445',2)
            line([(s*(p-4),y+2),(s*p,y-6)],'ffdf85')
        k=sin(t)*3
        poly([(s*2,0),(s*9,1),(s*15,14),(s*9+k,12),(s*13+k,20),(s*4+k,17),(k,24),(0,1)],'3c1646')
        line([(s*7,0),(s*12,13),(s*9+k,11),(s*13+k,20)],'893456')
        line([(s*2,7),(s*7+k,16),(s*5+k,16),(k,24)],'ff7959')
        line([(s*8,4),(s*13,8+h),(s*18,4+h)],'f1b977',2)
        star(s*18,4+h,'ffeb9e',3)
    disc(0,0,8,'842f54',9)
    disc(0,-3,7,'f9b151',8)
    disc(0,-4,6,D,7)
    disc(0,6,3,'eb5148')
    star(0,6,'fffecd',3)
    for s in [-1,1]:
        poly([(s*2,-7),(s*9,-10),(s*13,-17),(s*13,-10),(s*9,-4),(0,-6)],'ed7643')
        line([(s*3,-9),(s*9,-11),(s*13,-17),(s*12,-10)],'ffe990')
        line([(s*2,-4),(s*6,-6)],'ff5d45',2)
        box(s*3,-4,1,3,'fffbb2')
        line([(s*7,-5),(s*10,-1),(s*12,2)],G)
    poly([(-7,-8),(-3,-12),(-1,-18),(0,-20),(1,-18),(3,-12),(7,-8),(0,-5)],G)
    disc(0,-11,3,'a62244')
    star(0,-11,'fff696',2)
    star(0,-21,'fff3ab',2)

def bell(t):
    # Rope and suspended bronze bell.
    box(-10,7,21,2,'805256')
    box(-8,5,17,2,'bd7762')
    box(-7,6,15,1,'644458')
    for s in (-1,1):
        box(8*s-1,-11,3,16,'77434c')
        box(8*s,-12,1,17,'cb7d51')
        box(8*s-2,2,5,3,'554151')
        box(8*s-2,2,5,1,'c7885f')
        box(8*s-2,-11,5,2,'af6a4d')
        dot(8*s,-13,G)
    box(-9,-13,19,2,'9b5050')
    box(-9,-13,19,1,G)
    line([(-7,-14),(0,-17),(7,-14)],'eb9d50')
    star(0,-17,'ffec9c')
    box(-1,-11,3,5,'70383e')
    shift=round(sin(t)*2)
    box(shift-1,1,3,2,G)
    disc(0,-6,4,'f19138')
    poly([(-4,-6),(4,-6),(4+shift,-3),(6+shift,0),(-6+shift,0),(-4+shift,-3)],'cd632e')
    line([(-3,-6),(-3+shift,-3),(-5+shift,0)],'ffc844',2)
    line([(-1,-8),(-3,-6),(-3+shift,-4)],F)
    box(-5+shift,-1,11,1,'853942')
    box(-6+shift,0,13,1,G)
    dot(shift+1,-4,'ffda5c')

def cache(t):
    # Bottle chest with a shining geometric latch.
    box(-7,-1,15,9,'6d3445')
    box(-6,-3,13,10,'ae4b47')
    box(-5,-2,11,9,'733551')
    box(-5,-2,11,1,'f6784c')
    box(-7,1,15,1,D)
    for s in (-1,1):
        box(s*5,-3,2,10,'ff9c4a')
        box(s*5,-2,1,3,F)
        box(s*5,3,1,4,'ffda61')
    box(-7,6,15,1,'ae4b47')
    box(-7,0,15,1,G)
    box(-2,0,5,4,'ffab5a')
    box(-1,1,3,2,D)
    dot(0,2,F)
    star(round(4*cos(t)), -7+round(sin(t)),F,2)

def gate(t):
    for s in [-1,1]:
        box(13*s-2,-14,5,22,'604256')
        box(13*s-1,-14,2,22,'a96e67')
        box(13*s-4,-16,9,3,'995c58')
        for i in range(4):
            box(s*13-3,-12+5*i,7,1,'3d2841')
            dot(s*13,-9+5*i,G)
        box(s*13-3,4,7,4,'795064')
        box(s*13-3,4,7,1,'ef9759')
        line([(s*13,-15),(s*12,-22),(s*8,-26),(0,-30)],'463451',5)
        line([(s*13,-15),(s*12,-22),(s*8,-26),(0,-30)],'995c58',3)
        line([(s*11,-15),(s*10,-22),(s*7,-25),(0,-28)],G)
        line([(s*16,-14),(s*15,-22),(s*13,-25)],'ce8063')
    box(-17,6,35,3,'614257')
    box(-17,6,35,1,'ffb864')
    box(-20,8,41,2,'805561')
    disc(0,-30,4,'d78050')
    disc(0,-30,3,D)
    star(0,-30,'ffce73',2)
    for i in range(6):
        a=pi*i/3+t/6
        x,y=7*cos(a),-9+10*sin(a)
        dot(x,y,'e7bc8e')

def ram(t):
    # The bronze bell has been swallowed by a floating ram of salt.
    ice,snow,blue,ink='9be5f8','fff9ee','5989c4','343264'
    h=round(sin(t))
    for side in (-1,1):
        def path(pts):
            return [(x*side,y) for x,y in pts]
        # Sweeping horns with staggered striations.
        outline=path([(4,-6),(7,-10),(12,-11),(16,-8),(17,-4),(16,0),(13,2),(11,1),(12,-3)])
        line(outline,ink,6)
        line(outline,blue,4)
        line(path([(4,-7),(7,-11),(12,-12),(16,-9),(18,-4),(17,0),(14,2),(11,2)]),ice,2)
        for x,y,u,v in [(7,-12,9,-9),(12,-13,11,-9),(16,-10,13,-8),(18,-7,15,-5),(18,-3,15,-3),(16,1,14,-1)]:
            line(path([(x,y),(u,v)]),blue)
            dot(side*x,y,snow)
        line(path([(11,1),(11,-2),(13,-4)]),snow)
        poly(path([(4,2),(9,-1),(13,4),(11,10),(7,7),(6,12),(3,10)]),ink)
        poly(path([(5,3),(11,5),(10,8),(6,7),(6,9)]),ice)
        line(path([(7,4),(10,5),(12,8)]),snow)
        # Floating shoulder shards travel against one another.
        k=round(side*sin(t)*2)
        poly(path([(13,6+k),(17,3+k),(17,8+k),(14,11+k)]),blue)
        line(path([(14,10+k),(14,7+k),(17,3+k)]),snow)
        dot(side*16,8+k,ice)
        poly(path([(0,-5),(5,-8),(9,-4),(8,4),(4,9),(3,13),(0,16)]),blue)
        poly(path([(0,-5),(5,-7),(8,-4),(5,5),(2,9),(0,14)]),ice)
        poly(path([(0,-4),(6,-5),(5,1),(3,4),(2,9),(0,10)]),snow)
        poly(path([(1,0),(8,-3),(6,2),(3,3)]),ink)
        line(path([(3,1),(6,-1)]),'2689c7',2)
        line(path([(3,0),(6,-1)]),'54feff')
        dot(side*4,0,snow)
        line(path([(1,7),(3,6),(2,8),(0,9)]),ink)
        line(path([(1,10),(3,10),(4,9)]),ink)
        sparkle=round(11+side*3*sin(t))
        dot(side*sparkle,-11,snow)
        dot(side*sparkle,-13,snow)
        # A three-pointed translucent crown.
        poly(path([(1,-5),(7,-13),(6,-6),(4,-3)]),blue)
        line(path([(2,-6),(7,-13),(6,-8)]),ice)
        dot(side*6,-11,snow)
    poly([(-4,-7),(0,-16),(4,-7),(0,-1)],ink)
    poly([(-3,-7),(0,-15),(3,-7),(0,-3)],ice)
    poly([(0,-12),(2,-7),(0,-4)],blue)
    star(0,-7+h,snow,2)
    dot(0,11,snow)

def orchid(t):
    # Poison seeps off the dangling roots. Each leaf sways out of step.
    shade='712053'
    green,lemon,fern='3d9267','daf74e','96da4e'
    for j in range(5):
        x=(j-2)*4
        y=10+int(5*cos(j*3.1)+3)
        path=[(x*.54+sin(j+t),4),(x+sin(t)*3,9),(x+sin(t+j)*3,y-3),(x+cos(t+j)*3,y)]
        line(path,green,2)
        line(path,fern)
        xx,yy=path[-1]
        dot(xx,yy,lemon)
        if j%2==1:
            dot(xx,yy+3+round(sin(t+j)*3),lemon)
    for side in (-1,1):
        def path(pts):
            return [(x*side,y) for x,y in pts]
        y=round(cos(t+side*.7)*2)
        poly(path([(5,2),(14,2),(17,5+y),(16,12+y),(14,8+y),(10,7),(7,9),(1,8)]),'245860')
        poly(path([(4,5),(12,3),(16,6+y),(16,10+y),(12,6+y),(9,6)]),fern)
        line(path([(4,4),(12,2),(16,4+y)]),lemon)
        dot(15*side,13+y,lemon)
    # Petals and inner star.
    for j in range(7):
        a=-pi/2+j*2*pi/7+sin(t)*.07
        r=15+sin(t+j*1.4)*1.3
        if j==0:r-=1
        def arm(k,w=0):
            return (cos(a)*k-sin(a)*w,-3+sin(a)*k+cos(a)*w)
        poly([arm(1),arm(10,-6),arm(r-1,-4),arm(r,0),arm(r-2,4),arm(10,6)],shade)
        poly([arm(2),arm(10,-5),arm(r-1,-3),arm(r,0),arm(r-3,3),arm(9,4)],'d63875')
        poly([arm(4),arm(9,-3),arm(r-2,-3),arm(r-3,2),arm(9,0)],'fb6188')
        line([arm(10,-5),arm(r-1,-3),arm(r),arm(r-2,2)],'ff9e99')
        line([arm(5),arm(r-4)],'a11e68')
        dot(*arm(r-2,-1),F)
    disc(0,-3,8,shade)
    for i in range(10):
        a=i*pi/5+t*.2
        disc(7*cos(a),-3+7*sin(a),1,'ffc049')
        dot(7*cos(a),-3+7*sin(a),F)
    disc(0,-3,6,D)
    poly([(-5,-3),(-2,-6),(1,-7),(5,-3),(3,-1),(0,1),(-3,-1)],fern)
    poly([(-4,-3),(0,-6),(4,-3),(0,0)],lemon)
    box(-1,-6,3,7,'3a234e')
    dot(1,-5,F)
    dot(-2,-3,F)
    dot(0,1,F)

def raven(t):
    # Gloamwing: bent wings, split pinions and a bolt trapped in each claw.
    violet,lavender,flash='7a43be','ba85ff','dffeff'
    for side in (-1,1):
        def path(pts):
            return [(x*side,y) for x,y in pts]
        h=round(sin(t)*5)
        # Raking wingtips. Only the outside pinions flex with the downbeat.
        for i in range(3,-1,-1):
            x=22-i*2
            y=-11+i*5+h
            poly(path([(3,-3),(x-6,y+3),(x,y-2),(x-1,y+4),(x-7,y+9),(4,5)]),D)
            poly(path([(6,2),(x-3,y+3),(x-1,y+1),(x-2,y+5),(x-6,y+7)]),'442574')
            line(path([(6,2),(x-4,y+2),(x,y-2)]),violet,2)
            line(path([(x-4,y+2),(x,y-2)]),lavender)
            dot(side*x,y-2,flash)
        poly(path([(4,1),(8,-6),(13,-8+h*.4),(18,-7+h),(11,-2),(11,3),(5,8)]),'3d285e')
        line(path([(5,1),(9,-5),(12,-6+h*.4),(15,-6+h)]),violet,2)
        line(path([(8,0),(11,-2+h*.4),(11,0+h*.4),(16,-4+h)]),flash)
        poly(path([(0,3),(6,5),(7,13),(4,11),(3,16),(0,13)]),D)
        line(path([(5,8),(6,12),(3,10),(2,14)]),violet)
        y=round(sin(t+side)*1.5)
        line(path([(3,6),(9,8+y),(8,11+y)]),G)
        star(side*9,10+y,flash,2)
        poly(path([(0,8),(6,5),(8,0),(6,-4),(8,-9),(4,-7),(0,-10)]),'231935')
        poly(path([(0,7),(5,4),(4,2),(7,1),(4,-3),(0,-4)]),'45255e')
        line(path([(1,3),(5,1),(4,4),(7,3)]),violet)
        line(path([(1,6),(4,5)]),lavender)
        poly(path([(1,-5),(7,-6),(4,-2),(1,-1)]),violet)
        line(path([(2,-3),(6,-5)]),'71d8fc',2)
        dot(3*side,-3,flash)
    poly([(-2,-2),(0,-4),(3,-2),(0,3)],'c26753')
    line([(-2,-2),(0,-4),(2,-2),(0,2)],G)
    dot(0,-3,F)
    line([(-6,-8),(-2,-11),(1,-10),(5,-8)],violet)
    star(0,-8,lavender,2)
    dot(0,-8,flash)

def atlas():
    from PIL import ImageFilter
    rows=[None,None,None,moth,toad,wisp,briar,owl,sovereign,bell,cache,gate,gate,ram,orchid,raven]
    sheet=Image.new('RGBA',(512,len(rows)*64))
    for n,paint in enumerate(rows):
        for frame in range(8):
            work(Image.new('RGBA',(64,64)),32,40 if n in [11,12] else 32)
            t=frame*pi/4
            if paint:
                paint(t)
            else:
                wander(frame,n)
            # Dark outline maintains contrast in front of moving terrain.
            a=art.getchannel('A')
            edge=Image.new('RGBA',art.size,rgb('0e0c21'))
            edge.putalpha(a.filter(ImageFilter.MaxFilter(3)))
            edge.alpha_composite(art)
            if n==12:
                x,y=np.mgrid[0:64,0:64]
                c=np.sqrt(((x-30)/15)**2+((y-32)/10)**2)
                opacity=np.clip(1.7-c,0,1)
                m=.5+.5*np.sin(t-c*14+np.arctan2((x-30)*.6,y-32)*2)
                colors=np.array(rgb('3ca7af'))+(np.array(rgb('efffce'))-np.array(rgb('3ca7af')))*((m**2)*.7+.3)[:,:,None]
                aura=Image.fromarray(colors.astype('uint8'))
                aura.putalpha(Image.fromarray((np.clip(c<1,0,1)*opacity*245).astype('uint8')))
                aura.alpha_composite(edge)
                edge=aura
            sheet.paste(edge,(frame*64,n*64))
    sheet.save(OUT/'figures.png')
    white=Image.new('RGBA',sheet.size,(255,255,255))
    white.putalpha(sheet.getchannel('A'))
    white.save(OUT/'glints.png')

# Muted distant scenes are deliberately lighter than the solid terrain but
# darker and less saturated than the interactive layer.
STRATA=[
    ('132139','376578','427773','79a698','a1805d'),
    ('141e39','45628c','6a87a6','bde6d2','afb79b'),
    ('251827','774044','a7523b','ff9c4e','ff9756'),
    ('221934','753d69','9f5c81','e69287','d09954'),
    ('0b2039','1d616c','298695','7ddac1','76adb2'),
    ('201638','493e7e','735690','ccb5cf','ba7ea2'),
    ('281932','70454c','ad6747','ffdb83','eead5d')]

def arch(x,y,w,c):
    h=w//2
    box(x-4,y,8,640-y,c)
    box(x+w-4,y,8,640-y,c)
    box(x-6,y,w+12,4,c)
    for i in range(0,h+1):
        v=round(h-(h*h-(h-i)**2)**.5)
        box(x+i,y,1,v+4,c)
        box(x+w-i,y,1,v+4,c)
    box(x-6,y+h,12,4,c)
    box(x+w-6,y+h,12,4,c)

def mill(x,y,r,c):
    for i in range(720):
        a=i*pi/360
        d=round(r*.24)
        line([(x+cos(a)*(r-d*.5),y+sin(a)*(r-d*.5)),(x+cos(a)*r,y+sin(a)*r)],c)
    for i in range(18):
        a=i*pi/9
        line([(x+r*cos(a),y+r*sin(a)),(x+r*1.07*cos(a),y+r*1.07*sin(a))],c,5)
        if i%3==0:
            line([(x+r*cos(a),y+r*sin(a)),(x,y)],c,d//2)
    disc(x,y,d,c)

def blossom(x,y,r,c,lit):
    line([(x,y),(x-4,y+25),(x+2,y+33),(x+4,y+65)],c,max(3,r//5))
    for _ in range(180):
        i=dice(-r,r)
        j=dice(-r//2,r//2)
        if (i/r)**2+(j/(r*.5))**2>1: continue
        xx,yy=x+i,y+j
        disc(xx,yy,dice(3,7),c,dice(3,6))
        if rand()<.4:
            size=dice(4,39)
            box(xx,yy,1,size,c)
            for _ in range(5):
                box(xx+dice(-2,1),yy+dice(1,size),2,dice(2,4),c)
        if rand()<.3:
            box(xx,yy,dice(1,2),1,lit)

def far(depth):
    dark,mid,lit,moon,lamp=STRATA[depth]
    yy,xx=np.mgrid[0:640,0:1024]
    cx,cy=441,152
    r=np.hypot(xx-cx,yy-cy)
    a=np.clip(1.12-np.abs(yy-231)*.0028,0,1)
    a=np.clip(a+np.sin(xx*.022+yy*.009)*.072+np.sin(xx*.038-yy*.093)*.054,0,1)
    sky=np.array(rgb(dark))+(np.array(rgb(mid))-np.array(rgb(dark)))*a[:,:,None]
    c=np.clip(1-r/184,0,1)**.65
    sky+=(np.array(rgb(lit))-sky)*c[:,:,None]
    dither = (np.random.default_rng(42).random(xx.shape)-.5)*.24
    sky=(sky/3+dither[:,:,None]).round()*3
    work(Image.fromarray(sky.astype('uint8')))
    for i in range(1000):
        x,y=dice(0,1023),dice(60,260)
        dot(x,y,mix(mid,moon,rand()**1.5*.82))
    size=[29,22,40,33,24,28,67][depth]
    disc(cx,cy,size,moon)
    if depth in [1,3,5]:
        disc(cx+size*.42,cy-size*.23,size*.9,lit)
    for r in [size+7,size+11]:
        for i in range(600):
            a=i*pi/300
            if i%50<37:
                dot(cx+r*cos(a),cy+r*sin(a),mix(lit,moon,.45))
    fog(cx,cy,109,moon,.35)
    for _ in range(15):
        cloud(dice(0,1024),dice(145,207),dice(50,145),dice(4,14),mix(mid,lit,.42),mix(mid,moon,.34),1)
    shadow=mix(dark,mid,.46)
    wall=mix(dark,mid,.68)
    edge=mix(dark,lit,.83)
    ridge([(0,152),(180,217),(275,132),(356,194),(411,205),(511,179),(566,148),(657,203),(819,128),(1024,200)],640,wall,4,9 if depth==0 else 0)
    for i in range(30):
        x=dice(0,1023)
        y=dice(152,250)
        if 398<x<490: continue
        spire(x,y,dice(4,12),296-y,dice(10,36),shadow,wall,edge,False)
        for _ in range(10):
            box(x+dice(-4,4),y+dice(0,80),1,dice(1,3),pick([lamp,edge]))
    for x,y in [(377,166),(566,144),(341,191),(650,203),(313,196)]:
        spire(x,y,10,112,40,shadow,wall,edge,False)
        for i in range(4):
            box(x-5+3*i,y+10,2,6,lamp)
    ridge([(0,264),(245,200),(395,259),(457,289),(601,222),(724,214),(1024,252)],640,shadow,3,14 if depth==0 else 0)
    mist(302,87,lit,.8)
    far_wall=mix(dark,mid,.36)
    for x in range(0,1024,50):
        if not 410<x<645 or x>590:
            arch(x,265,50,far_wall)
        elif x<500:
            arch(x,308,50,far_wall)
    for x in range(0,1024,47):
        y=dice(221,355)
        if depth==2:
            y=dice(153,383)
            box(x,y,16,520-y,far_wall)
            box(x-3,y,22,7,far_wall)
            fog(x+8,y,27,lamp,.44)
            if x%2==0:
                mill(x+8,y+20,dice(26,59),shadow)
        elif depth==3:
            blossom(x,y,dice(25,42),far_wall,wall)
        elif depth==1:
            j=dice(10,28)
            poly([(x-j,y+114),(x-6,y+13),(x+2,y),(x+16,y+23),(x+34,y+128)],far_wall)
            line([(x-6,y+13),(x+2,y),(x+7,y+115)],wall)
            for i in range(16):
                box(x+dice(-6,11),y+dice(17,113),dice(1,3),dice(1,2),edge)
        elif depth==4:
            line([(x,0),(x,y)],far_wall)
            box(x-2,y-8,5,12,far_wall)
            disc(x,y-8,6,far_wall)
            box(x-3,y-11,7,6,wall)
            box(x-1,y-9,3,3,lamp)
            fog(x,y-8,13,lamp,.52)
        elif depth==5:
            disc(x,y,6,mid)
            disc(x,y,5,dark)
            disc(x+1,y-2,4,edge)
            line([(x,y+6),(x,dice(389,499))],far_wall)
        elif depth==6:
            y=dice(221,352)
            line([(x,y),(x+9,y+18),(x,402)],far_wall,5)
            disc(x,y,13,far_wall)
            disc(x,y,10,wall)
            star(x,y,lamp,6)
        else:
            pine(x,363,dice(86,165),far_wall)
    mist(346,106,mid,.86)
    ridge([(0,237),(101,286),(239,217),(382,352),(450,322),(528,377),(629,326),(739,292),(855,212),(1024,266)],640,mix(dark,mid,.19),4,23 if depth==0 else 0)
    for i in range(8):
        x=dice(87,902)
        y=dice(289,401)
        for _ in range(75):
            xx,yy=dice(x-65,x+61),dice(y,y+41)
            box(xx,yy,dice(1,2),dice(1,3),pick([shadow,wall,wall,lamp]))
    mist(441,135,mid,.86)
    for i in range(-1,9):
        x=i*137+21
        arch(x,389,137,mix(dark,mid,.27))
    mist(504,186,lit,.66)
    # Watercoloured shafts blend the strata together.
    yy,xx=np.mgrid[0:640,0:1024]
    lum=np.zeros_like(xx,dtype=float)
    for i in range(39):
        w=dice(6,29)
        center=dice(-128,1056)
        lum+=np.clip(1-np.abs(xx+yy*.49-center)/w,0,1)*rand()*.17
    a=np.array(art)
    lum=lum*np.clip(1.28-yy*.002,0,1)
    a=a+(np.array(rgb(moon))-a)*lum[:,:,None]
    work(Image.fromarray(np.clip(a,0,255).astype('uint8')))
    art.save(OUT/f'depth{depth}.png')

def vault():
    work(Image.new('RGBA',(1024,860)))
    c='090a24'
    for k in range(7):
        x=k*183+5
        for j in range(4):
            w=dice(4,14)
            top=dice(63,275)
            a=x+dice(-28,51)
            line([(a,top),(a+4,top+157),(a,419),(a+11,545),(a,860)],c,w)
            for i in range(18):
                y=dice(top,820)
                xx=a+dice(-4,4)
                box(xx-w//2-2,y,w+4,3,c)
        for j in range(15):
            a=x+dice(-27,66)
            b=dice(139,453)
            h=dice(32,169)
            box(a,b,1,h,c)
            for i in range(11):
                xx=a+dice(-3,3)
                yy=b+dice(0,h)
                box(xx,yy,dice(1,3),dice(1,4),c)
        y=dice(212,389)
        arch(x,y,183,c)
        arch(x,563,183,c)
        line([(x,y+8),(x+43,y+34),(x+75,y+43),(x+118,y+46),(x+155,y+31),(x+183,y+22)],c,2)
        line([(x+191,87),(x+143,31),(x+55,27),(x,119)],c,9)
        for i in range(130):
            a=dice(x-32,x+39)
            b=dice(85,212)
            disc(a,b,dice(2,7),c,dice(1,4))
    for x in range(0,1024):
        y=68+round(12*sin(x*.047))
        box(x,0,1,y+dice(1,18),c)
        if rand()<.05:
            poly([(x,y),(x+5,y+dice(31,100)),(x+12,y)],c)
    art.save(OUT/'vault.png')

if __name__=='__main__':
    title()
    icon()
    glow()
    atlas()
    for level in range(7):
        far(level)
    vault()
