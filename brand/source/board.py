"""Builds board.html and renders every PNG with Chrome. Usage: python board.py [chrome.exe]"""
import math, os, re, subprocess, sys, tempfile
import logo
HERE = logo.HERE; ROOT = os.path.join(HERE, "..")
CHROME = sys.argv[1] if len(sys.argv) > 1 else r"C:\Program Files\Google\Chrome\Application\chrome.exe"
TEMP = tempfile.mkdtemp()

def shoot(url, out, w, h, scale=1, clear=False):
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files", f"--user-data-dir={TEMP}/chrome", f"--window-size={w},{h}",
        f"--force-device-scale-factor={scale}", "--virtual-time-budget=3000"] + (["--default-background-color=00000000"] if clear else []) + [f"--screenshot={os.path.abspath(out)}", url], check=True, capture_output=True)

def construction():
    k, ox, oy = 1.12, 243, 60
    X = lambda x: ox + x * k
    Y = lambda y: oy + y * k
    line = lambda a, b, c, d, extra="": f'<line x1="{a:.1f}" y1="{b:.1f}" x2="{c:.1f}" y2="{d:.1f}" stroke="#B38A4D" stroke-width="1.5" {extra}/>'
    out = [line(X(-85), Y(y), X(325), Y(y), 'opacity=".55"') for r in (37, 112, 187, 262) for y in (r, r + 21)]
    out += [line(X(x), 24, X(x), 442, 'opacity=".55"') for x in (45, 70, 170, 195)]
    ghost = f'<rect x="{X(70):.1f}" y="{Y(112):.1f}" width="{100 * k:.1f}" height="{21 * k:.1f}" fill="none" stroke="#FFDB8C" stroke-width="2" stroke-dasharray="7 6"/>'
    cx, cy = X(120), Y(134); r = 205; a = math.radians(24)
    arc = f'<path d="M{cx + r:.1f} {cy:.1f}A{r} {r} 0 0 0 {cx + r * math.cos(a):.1f} {cy - r * math.sin(a):.1f}" fill="none" stroke="#E8383B" stroke-width="3"/>'
    arc += line(cx, cy, cx + r + 22, cy).replace("#B38A4D", "#E8383B")
    text = f'<text x="{cx + r + 14:.1f}" y="{cy - 34:.1f}" fill="#E8383B" font-family="Alegreya Sans" font-weight="700" font-size="30">24°</text>'
    return "".join(out) + logo.mark(logo.GOLD, logo.BLADE, at=f'transform="translate({ox} {oy}) scale({k})"') + ghost + arc + text

DOORS = '[["fight","#E8383B"],["skull","#F28A1E"],["chest_box","#D9A520"],["temper","#2F86DB"],["shop","#2FA84F"],["shrine","#9450D6"]]'
page = open(os.path.join(HERE, "board.template.html"), encoding="utf8").read().replace("DOORS;", DOORS + ";").replace('id="b"></svg>', 'id="b">' + construction() + "</svg>")
board = os.path.join(HERE, "board.html"); open(board, "w", encoding="utf8", newline="\n").write(page)
shoot("file:///" + os.path.abspath(board).replace("\\", "/"), os.path.join(ROOT, "brand-board.png"), 2400, 1500, 1.6)
if "--board" not in sys.argv:
    os.makedirs(os.path.join(ROOT, "png"), exist_ok=True)
    jobs = [("app-icon", 1024), ("app-icon", 256), ("app-icon", 64), ("app-icon", 32), ("mark-color", 1024), ("mark-white", 1024), ("stacked-color", 1600), ("lettering-color", 1200), ("stacked-white", 1600), ("stacked-on-light", 1600), ("wide-color", 2400), ("wide-white", 2400), ("wide-on-light", 2400)]
    for name, wide in jobs:
        src = open(os.path.join(ROOT, "logo", name + ".svg"), encoding="utf8").read()
        w, h = map(float, re.search(r'viewBox="0 0 (\S+) (\S+)"', src).groups())
        big = 1024 if wide < 600 else wide; high = round(big * h / w)
        f = os.path.join(TEMP, "one.html"); open(f, "w", encoding="utf8").write(f"<body style='margin:0'><div style='width:{big}px;height:{high}px'>{src}</div>")
        out = os.path.join(ROOT, "png", f"{name}-{wide}.png"); shoot("file:///" + f.replace("\\", "/"), out, big, high, 1, True)
        if big != wide:
            from PIL import Image
            Image.open(out).resize((wide, wide), Image.LANCZOS).save(out)
