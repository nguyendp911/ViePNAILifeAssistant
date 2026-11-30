"""Trim each approved theme along its actual lower torn-paper contour.
The archive is immutable. Only the unpacked build assets are changed.
All upper pixels and all seven individual silhouettes are preserved.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageChops
from statistics import median

ROOT = Path("ViePNPlus/Assets.xcassets")
THEMES = ("original","spring","summer","autumn","christmas","mai","lantern")
audit = Path("edge-audit")
audit.mkdir(exist_ok=True)
for name in THEMES:
    path = ROOT / ("theme_" + name + ".imageset") / "theme.png"
    im = Image.open(path).convert("RGBA")
    w,h = im.size
    px = im.load()
    # The lowest paper layer is scarlet, or golden yellow for summer.
    # Search only the observed torn-edge band, not the calendar illustrations.
    lo,hi = round(h*.425),round(h*.510)
    edges = []
    for x in range(w):
        found = None
        for y in range(hi,lo-1,-1):
            r,g,b,a = px[x,y]
            if a < 100:
                continue
            mx = max(r,g,b)
            sat = (mx-min(r,g,b))/max(mx,1)
            if name == "summer":
                match = sat>.48 and r>b*1.3 and g>b*1.15
            else:
                match = sat>.40 and r>g*1.26 and r>b*1.3
            if match:
                found=y
                break
        edges.append(found)
    good = [i for i,y in enumerate(edges) if y is not None]
    assert len(good)>=w*.95, (name,"edge detection coverage",len(good),w)
    # Interpolate only isolated missing columns; never replace the contour with a straight line.
    k=0
    for x in range(w):
        while k+1<len(good) and good[k+1]<=x:
            k+=1
        if edges[x] is not None:
            continue
        a=good[k]
        b=good[min(k+1,len(good)-1)]
        edges[x]=round(edges[a]+(edges[b]-edges[a])*(x-a)/(b-a)) if a!=b and a<=x<=b else edges[a if x>=a else good[0]]
    # Preserve the narrow pale torn-fibre rim immediately after the colored paper.
    # A 3-column median removes isolated chroma noise without flattening the torn curves.
    curve = [int(median(edges[max(0,x-1):min(w,x+2)])) for x in range(w)]
    assert max(curve)-min(curve)>h*.015, (name,"unexpected straight edge")
    assert max(curve)<h*.515 and min(curve)>h*.42, (name,"unexpected contour range")
    mask=Image.new("L",(w,h),0)
    draw=ImageDraw.Draw(mask)
    for x,y in enumerate(curve):
        # Extend 5 source pixels to retain the white fibre rim. A 2px
        # alpha taper suppresses the matte without washing out the artwork.
        end=min(h-3,y+5)
        draw.line((x,0,x,end),fill=255)
        draw.point((x,end+1),fill=170)
        draw.point((x,end+2),fill=65)
    alpha=ImageChops.multiply(im.getchannel("A"),mask)
    assert alpha.crop((0,round(h*.53),w,h)).getbbox() is None
    result=im.copy()
    result.putalpha(alpha)
    # Verify pixels above the search band were not changed.
    assert ImageChops.difference(im.getchannel("A").crop((0,0,w,lo-1)),alpha.crop((0,0,w,lo-1))).getbbox() is None
    result.save(path,optimize=True)
    # Audit: actual cut PNG over a contrasting blue ground, no matte hiding the edge.
    preview=Image.new("RGBA",(w,h),(88,128,155,255))
    preview.alpha_composite(result)
    preview=preview.crop((0,round(h*.35),w,round(h*.56))).convert("RGB")
    preview.thumbnail((720,360))
    preview.save(audit/(name+".png"))
    print("PASS",name,"edge",min(curve),max(curve),"transparent below",round(h*.53))
