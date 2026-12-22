# Draws the Hexbound launcher icons and boot splash (Neon Arcane palette).
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont
OUT = sys.argv[1]
DEEP, PURPLE, PINK, CYAN, ORANGE = "#1a0f33", "#7a1fa2", "#ff3df2", "#3de1ff", "#ff9f1c"

def glow_layer(size, draw_fn, radius):
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(layer))
    blurred = layer.filter(ImageFilter.GaussianBlur(radius))
    return Image.alpha_composite(blurred, layer)

def emblem(S):
    """Witch hat, crescent moon and a spark, on transparent S x S."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    u = S / 100.0
    def hat(d, fill, outline, w):
        d.polygon([(50*u, 14*u), (30*u, 66*u), (70*u, 66*u)], fill=fill, outline=outline, width=int(w*u))
        d.rounded_rectangle([14*u, 62*u, 86*u, 74*u], radius=6*u, fill=fill, outline=outline, width=int(w*u))
        d.rectangle([31*u, 56*u, 69*u, 62*u], fill=CYAN)
    img = Image.alpha_composite(img, glow_layer((S, S), lambda d: hat(d, PURPLE, PINK, 2.2), 3*u))
    def moon(d):
        d.ellipse([60*u, 10*u, 84*u, 34*u], fill=CYAN)
        d.ellipse([66*u, 6*u, 90*u, 30*u], fill=(0, 0, 0, 0))
    m = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dm = ImageDraw.Draw(m)
    dm.ellipse([60*u, 10*u, 84*u, 34*u], fill=CYAN)
    cut = Image.new("L", (S, S), 0)
    ImageDraw.Draw(cut).ellipse([66*u, 6*u, 90*u, 30*u], fill=255)
    m.putalpha(Image.eval(Image.composite(Image.new("L", (S, S), 0), m.getchannel("A"), cut), lambda v: v))
    mg = m.filter(ImageFilter.GaussianBlur(2.5*u))
    img = Image.alpha_composite(img, Image.alpha_composite(mg, m))
    def spark(d):
        cx, cy, r = 24*u, 30*u, 7*u
        d.polygon([(cx, cy-r), (cx+r*0.25, cy-r*0.25), (cx+r, cy), (cx+r*0.25, cy+r*0.25),
                   (cx, cy+r), (cx-r*0.25, cy+r*0.25), (cx-r, cy), (cx-r*0.25, cy-r*0.25)], fill=ORANGE)
    img = Image.alpha_composite(img, glow_layer((S, S), spark, 2*u))
    return img

def background(S, rounded):
    bg = Image.new("RGBA", (S, S), DEEP)
    rad = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(rad).ellipse([S*0.1, S*0.1, S*0.9, S*0.9], fill=(122, 31, 162, 170))
    bg = Image.alpha_composite(bg, rad.filter(ImageFilter.GaussianBlur(S*0.12)))
    if rounded:
        mask = Image.new("L", (S, S), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, S-1, S-1], radius=int(S*0.22), fill=255)
        bg.putalpha(mask)
    return bg

# Full icon (store 512, launcher 192, project icon 256).
for S, name in [(512, "icon_512.png"), (192, "icon_192.png"), (256, "icon.png")]:
    big = 1024
    im = Image.alpha_composite(background(big, True), emblem(big))
    im.resize((S, S), Image.LANCZOS).save(f"{OUT}/{name}")
# Adaptive icon: foreground keeps the emblem inside the 66% safe zone.
big = 1296
fg = Image.new("RGBA", (big, big), (0, 0, 0, 0))
e = emblem(int(big * 0.62))
fg.paste(e, (int(big*0.19), int(big*0.19)), e)
fg.resize((432, 432), Image.LANCZOS).save(f"{OUT}/icon_fg_432.png")
background(432, False).save(f"{OUT}/icon_bg_432.png")
# Boot splash: emblem over the title.
W, H = 1280, 720
sp = Image.new("RGBA", (W, H), DEEP)
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([W/2-360, 40, W/2+360, 620], fill=(122, 31, 162, 140))
sp = Image.alpha_composite(sp, glow.filter(ImageFilter.GaussianBlur(120)))
e = emblem(380)
sp.paste(e, (W//2 - 190, 70), e)
font = ImageFont.truetype("/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf", 110)
t = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(t)
txt = "HEXBOUND"
w = d.textlength(txt, font=font)
d.text(((W-w)/2, 470), txt, font=font, fill=PINK)
sp = Image.alpha_composite(sp, t.filter(ImageFilter.GaussianBlur(8)))
d2 = ImageDraw.Draw(sp)
d2.text(((W-w)/2, 470), txt, font=font, fill="#f4ecff")
sp.convert("RGB").save(f"{OUT}/splash.png")
print("ok")
