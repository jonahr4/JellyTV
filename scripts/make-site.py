#!/usr/bin/env python3
"""Writes the website the App Store asks for (home, privacy, support) to AppStore/site."""
import html, pathlib, shutil
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE = ROOT / "AppStore/site"
ISSUES = "https://github.com/jonahr4/JellyTV/issues"
STYLE = """
:root { color-scheme: dark; }
* { box-sizing: border-box; }
body { margin: 0; background: #0b0704; color: #fbf1e0; font: 18px/1.6 "Avenir Next", system-ui, sans-serif; }
main { max-width: 1040px; margin: 0 auto; padding: 40px 24px 72px; }
nav { display: flex; flex-wrap: wrap; gap: 24px; align-items: center; margin-bottom: 56px; }
nav a:first-child { margin-right: auto; display: flex; gap: 14px; align-items: center; font: 700 24px Charter, Georgia, serif; color: #fbf1e0; text-decoration: none; }
nav img { width: 72px; border-radius: 9px; display: block; }
a { color: #f2c879; }
h1, h2 { font-family: Charter, Georgia, serif; line-height: 1.15; text-wrap: balance; }
h1 { font-size: clamp(36px, 6vw, 62px); margin: 0 0 16px; }
h2 { font-size: 28px; margin: 48px 0 8px; }
p, li { max-width: 68ch; color: #e3d2b4; }
figure { margin: 40px 0 0; }
figure img { width: 100%; height: auto; display: block; border-radius: 12px; border: 1px solid #5a4124; }
footer { margin-top: 72px; font-size: 14px; color: #a8926d; }
footer p { color: inherit; }
"""

def page(name, title, body):
    (SITE / name).write_text(f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<meta name="description" content="NightFin is a native Apple TV app for your own Jellyfin library.">
<meta property="og:image" content="share.jpg">
<link rel="icon" href="icon.jpg">
<style>{STYLE}</style>
</head>
<body>
<main>
<nav><a href="index.html"><img src="icon.jpg" alt="" width="72" height="43">NightFin</a><a href="support.html">Support</a><a href="privacy.html">Privacy</a></nav>
{body}
<footer>
<p>NightFin is an independent app. It is not made or endorsed by the Jellyfin project.</p>
<p>Apple TV is a trademark of Apple Inc., registered in the U.S. and other countries and regions.</p>
</footer>
</main>
</body>
</html>
""")

def picture(source, name, width):
    image = Image.open(ROOT / "AppStore" / source)
    image.resize((width, round(width * image.height / image.width)), Image.Resampling.LANCZOS).save(SITE / name, quality=88, optimize=True)

def shot(name, alt):
    return f'<figure><img src="{name}" alt="{alt}" width="1600" height="900" loading="lazy"></figure>'

shutil.rmtree(SITE, ignore_errors=True)
SITE.mkdir(parents=True)
picture("ads/icon-1280x768.jpg", "icon.jpg", 320)
picture("ads/native-link-1200x628.jpg", "share.jpg", 1200)
for source, name in [("01-home", "home.jpg"), ("03-movie", "movie.jpg"), ("04-episodes", "show.jpg")]:
    picture(f"screenshots/plain/{source}.jpg", name, 1600)

page("index.html", "NightFin for Apple TV", f"""<h1>Your movies, at home on Apple TV.</h1>
<p>NightFin gives your own Jellyfin library that movie store feel. It's a native app with big artwork, a real page for every movie, and the player you already know.</p>
{shot("home.jpg", "NightFin's Home screen with rows of movies and shows")}
<h2>Every movie gets a real page</h2>
<p>See the cast, related movies, and details about the file. Pick the version, audio, and subtitles before you press Play.</p>
{shot("movie.jpg", "A movie page with full-screen artwork of a lighthouse")}
<h2>Shows pick up where you left off</h2>
<p>Seasons and episodes share one page, and the next episode can start by itself.</p>
{shot("show.jpg", "A show page with a row of episodes")}
<h2>What you need</h2>
<p>An Apple TV with tvOS 26 or later, and your own Jellyfin server, version 12.1 or later. No server yet? The app has a demo.</p>""")

policy = [p.strip() for p in (ROOT / "App/PrivacyPolicy.txt").read_text().split("\n\n") if p.strip()]
short = "github.com/jonahr4/JellyTV/issues"
page("privacy.html", "NightFin Privacy Policy", "<h1>Privacy policy</h1>\n" + "\n".join(
    f"<p>{html.escape(p).replace(short, f'<a href={chr(34)}{ISSUES}{chr(34)}>{short}</a>')}</p>" for p in policy))

page("support.html", "NightFin Support", f"""<h1>Support</h1>
<p>Found a problem or have an idea? <a href="{ISSUES}">Open an issue on GitHub</a>. Issues are public, so please leave out your server's address, passwords, and anything personal.</p>
<h2>NightFin can't reach my server</h2>
<p>Check that the server is running and that your Apple TV is on the same network. Type the address the way you would in a browser, including the port, such as 192.168.1.10:8096. If you use a VPN to reach your server, it has to be on for the Apple TV too.</p>
<h2>How do I sign in without typing a password?</h2>
<p>NightFin shows a code. On your phone or computer, open Jellyfin, choose your profile, then Quick Connect, and enter the code. If Quick Connect is off on your server, choose Use a Password.</p>
<h2>It says my server needs an update</h2>
<p>NightFin needs Jellyfin 12.1 or later.</p>
<h2>A movie won't play or keeps stopping</h2>
<p>Set Quality to Original in Settings. Lower quality makes the server convert the video while you watch, which many small servers can't do fast enough.</p>
<h2>Some subtitles are missing</h2>
<p>NightFin shows text subtitles, such as SRT. Picture subtitles, common on discs, aren't supported yet.</p>""")
print("Wrote", SITE.relative_to(ROOT))
