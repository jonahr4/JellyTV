#!/usr/bin/env python3
"""Makes the App Store screenshots and the ads from build/store-raw. `make store` runs it.

Every app picture comes from the made-up demo library, so nothing here needs anyone's permission.
"""
import pathlib
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW, OUT = ROOT / "build/store-raw", ROOT / "AppStore"
ICON = ROOT / "App/Assets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon - App Store.imagestack"
CREAM, GOLD, SAND = "#FBF1E0", "#F2C879", "#E3D2B4"

SCREENS = [
    ("home", "Your movies, at home on Apple TV.", "A native home for your Jellyfin library."),
    ("movies", "That movie store feel.", "Big posters, made for browsing from the couch. All from your library."),
    ("movie", "Every movie gets a real page.", "Artwork, details, cast, and related movies from your library."),
    ("episodes", "Pick up where you left off.", "Seasons and episodes, with the next one ready to play."),
    ("version", "Choose before you press Play.", "Version, audio, and subtitles, right on the page."),
    ("player", "The player you already know.", "The built-in Apple TV player, with your place saved."),
    ("next-episode", "One more episode?", "The next one is a click away, or starts by itself."),
    ("related", "Find something good tonight.", "More like it, from movies you already have."),
]

def font(kind, size):
    path, index = {
        "head": ("/System/Library/Fonts/Supplemental/Charter.ttc", None),
        "text": ("/System/Library/Fonts/Avenir Next.ttc", None),
    }[kind]
    want = {"head": "Bold", "text": "Medium"}[kind]
    for index in range(20):
        try:
            face = ImageFont.truetype(path, size, index=index)
        except OSError:
            break
        if face.getname()[1] == want:
            return face
    raise SystemExit(f"No {want} face in {path}")

def room(size, light=(0.5, 0.5), reach=0.75):
    """The icon's dark room, lit in gold from one point."""
    w, h = size
    small = Image.new("RGB", (w // 8 + 1, h // 8 + 1))
    stops = [(0, (138, 92, 38)), (0.45, (62, 39, 18)), (1, (11, 7, 4))]
    span = max(small.size) * reach
    cx, cy = small.width * light[0], small.height * light[1]
    data = []
    for y in range(small.height):
        for x in range(small.width):
            d = min(1, ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / span)
            for (a, ca), (b, cb) in zip(stops, stops[1:]):
                if d <= b:
                    t = (d - a) / (b - a)
                    data.append(tuple(round(p + (q - p) * t) for p, q in zip(ca, cb)))
                    break
    small.putdata(data)
    return small.resize(size, Image.Resampling.BICUBIC)

def rounded(image, radius):
    mask = Image.new("L", (image.width * 2, image.height * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius * 2, fill=255)
    return mask.resize(image.size, Image.Resampling.LANCZOS)

def screen(canvas, name, x, y, width):
    """A plain television, not a picture of any real product."""
    shot = Image.open(RAW / f"store-{name}.png").convert("RGB")
    height = round(width * 9 / 16)
    shot = shot.resize((round(width), height), Image.Resampling.LANCZOS)
    edge, radius = max(4, round(width * 0.006)), round(width * 0.014)
    frame = Image.new("RGB", (shot.width + edge * 2, height + edge * 2), "#17110B")
    shadow = Image.new("L", canvas.size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle((x - edge, y + edge * 4, x + width + edge, y + height + edge * 7), radius, fill=190)
    canvas.paste((0, 0, 0), (0, 0), shadow.filter(ImageFilter.GaussianBlur(width * 0.02)))
    canvas.paste(frame, (round(x - edge), round(y - edge)), rounded(frame, radius))
    canvas.paste(shot, (round(x), round(y)), rounded(shot, max(1, radius - edge)))
    ImageDraw.Draw(canvas).rounded_rectangle(
        (round(x - edge), round(y - edge), round(x + width + edge), round(y + height + edge)), radius, outline="#8A6436", width=max(1, edge // 4)
    )
    return height

def icon(width):
    whole = Image.new("RGBA", (1280, 768))
    for layer in ("Back", "Middle", "Front"):
        whole.alpha_composite(Image.open(ICON / f"{layer}.imagestacklayer/Content.imageset/1x.png").convert("RGBA"))
    return whole.convert("RGB").resize((width, round(width * 0.6)), Image.Resampling.LANCZOS)

def wrap(draw, text, face, width):
    lines = []
    for part in text.split("\n"):
        line = ""
        for word in part.split():
            trial = f"{line} {word}".strip()
            if line and draw.textlength(trial, font=face) > width:
                lines.append(line)
                line = word
            else:
                line = trial
        lines.append(line)
    return lines

def words(canvas, text, face, x, y, width, fill, center=False, leading=1.16):
    """Returns the y just under the last line."""
    draw = ImageDraw.Draw(canvas)
    for line in wrap(draw, text, face, width):
        left = x + (width - draw.textlength(line, font=face)) / 2 if center else x
        draw.text((left, y), line, font=face, fill=fill)
        y += face.size * leading
    return y

def tall(canvas, text, face, width, leading=1.16):
    return len(wrap(ImageDraw.Draw(canvas), text, face, width)) * face.size * leading

def badge(canvas, x, y, width):
    """Icon and name side by side."""
    art = icon(width)
    canvas.paste(art, (round(x), round(y)), rounded(art, round(width * 0.08)))
    face = font("head", round(width * 0.34))
    ImageDraw.Draw(canvas).text((x + width * 1.14, y + art.height / 2), "NightFin", font=face, fill=CREAM, anchor="lm")

CREDIT = "Apple TV is a trademark of Apple Inc., registered in the U.S. and other countries and regions."

def credit(canvas, size, x=None):
    """Apple asks for this wherever an ad names one of its products."""
    place, anchor = (canvas.width / 2, "mb") if x is None else (x, "lb")
    ImageDraw.Draw(canvas).text((place, canvas.height - size), CREDIT, font=font("text", size), fill="#9A835F", anchor=anchor)

def save(image, path, quality=93):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.convert("RGB").save(path, quality=quality, subsampling=0, optimize=True)

def screenshots():
    size = (3840, 2160)
    ground = room(size, (0.5, 0.42), 0.62)
    for number, (name, head, text) in enumerate(SCREENS, 1):
        page = ground.copy()
        y = words(page, head, font("head", 168), 120, 96, 3600, CREAM, center=True)
        words(page, text, font("text", 76), 120, y + 16, 3600, SAND, center=True)
        screen(page, name, (3840 - 2860) / 2, 458, 2860)
        save(page, OUT / f"screenshots/{number:02}-{name}.jpg")
        # The same screens with nothing added, in case App Review asks for them.
        plain = Image.open(RAW / f"store-{name}.png").convert("RGB")
        assert plain.size == size, f"{name} is {plain.size}"
        save(plain, OUT / f"screenshots/plain/{number:02}-{name}.jpg", 90)

ADS = [
    ("native", "movies", "Your movies deserve a native app.", "A native app for Apple TV. Works with Jellyfin."),
    ("store", "movie", "That movie store feel, for your movies.", "Big artwork and a player you know."),
    ("shows", "episodes", "One more episode?\nIt's ready.", "Seasons, episodes, and your place saved."),
]

def ads():
    for name, shot, head, text in ADS:
        for label, size in {"square": (1080, 1080), "portrait": (1080, 1350), "story": (1080, 1920)}.items():
            w, h = size
            page = room(size, (0.5, 0.62), 0.7)
            big, small = font("head", {1080: 74, 1350: 92}.get(h, 104)), font("text", 38 if h < 1900 else 44)
            pad, gap = 70, 34
            frame = w - pad * 2 - (90 if h == 1080 else 0)
            picture = round(frame * 9 / 16)
            total = 120 + gap * 1.5 + tall(page, head, big, w - pad * 2) + gap + tall(page, text, small, w - pad * 2) + gap * 2 + picture
            y = (h - total) / 2 - 12
            badge(page, pad, y, 200)
            y += 120 + gap * 1.5
            y = words(page, head, big, pad, y, w - pad * 2, CREAM) + gap * 0.6
            y = words(page, text, small, pad, y, w - pad * 2, SAND) + gap * 1.6
            screen(page, shot, pad, y, frame)
            credit(page, 14 if h < 1200 else 18)
            save(page, OUT / f"ads/{name}-{label}-{w}x{h}.jpg")
        for label, size in {"link": (1200, 628), "wide": (1920, 1080)}.items():
            w, h = size
            page = room(size, (0.7, 0.5), 0.6)
            unit = w / 1200
            big, small = font("head", round(58 * unit)), font("text", round(25 * unit))
            column = 420 * unit
            total = 90 * unit + 34 * unit + tall(page, head, big, column) + 14 * unit + tall(page, text, small, column)
            y = (h - total) / 2
            badge(page, 60 * unit, y, round(150 * unit))
            y = words(page, head, big, 60 * unit, y + 124 * unit, column, CREAM) + 14 * unit
            words(page, text, small, 60 * unit, y, column, SAND)
            # Runs off the edge, so it reads as a bigger screen.
            width = 800 * unit
            screen(page, shot, 520 * unit, (h - width * 9 / 16) / 2, width)
            credit(page, 14 if h < 1200 else 18)
            save(page, OUT / f"ads/{name}-{label}-{w}x{h}.jpg")
    page = room((1500, 500), (0.72, 0.5), 0.55)
    badge(page, 90, 120, 190)
    words(page, "Your movies, at home on Apple TV.", font("head", 54), 90, 262, 560, CREAM)
    screen(page, "home", 740, 60, 760)
    credit(page, 11, x=90)
    save(page, OUT / "ads/header-1500x500.jpg")
    art = icon(1280)
    save(art, OUT / "ads/icon-1280x768.jpg", 96)

screenshots()
ads()
print("Made", len(list(OUT.glob("screenshots/*.jpg"))), "screenshots and", len(list(OUT.glob("ads/*.jpg"))), "ads")
