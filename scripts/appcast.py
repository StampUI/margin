#!/usr/bin/env python3
"""Write appcast.xml, the small file installed copies read to find a new version.

    scripts/appcast.py <dmg> <Margin.app> <private key file> <output>

It holds one item: this version, its notes from CHANGELOG.md, and the signature of the disk image.
Set MARGIN_DOWNLOAD_BASE to point it at another place than the GitHub release, for a local test.
"""
import email.utils, os, pathlib, plistlib, re, subprocess, sys
from html import escape

root = pathlib.Path(__file__).resolve().parent.parent
dmg, app, key, out = map(pathlib.Path, sys.argv[1:5])
info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
version, build = info["CFBundleShortVersionString"], info["CFBundleVersion"]
base = os.environ.get("MARGIN_DOWNLOAD_BASE", f"https://github.com/StampUI/margin/releases/download/v{version}")

tool = next((root / ".build/artifacts").glob("**/bin/sign_update"), None)
if not tool:
    sys.exit("sign_update not found. Run `swift package resolve` first")
sign = subprocess.run([tool, "--ed-key-file", key, "-p", dmg], capture_output=True, text=True)
signature = sign.stdout.strip()
if sign.returncode or not re.fullmatch(r"[A-Za-z0-9+/]{86}==", signature):
    sys.exit(f"Could not sign {dmg.name}: {sign.stderr.strip()}")
# The key must be the other half of the one in the app, or nobody could install this update.
swift = f'''import CryptoKit
import Foundation
let key = try Curve25519.Signing.PublicKey(rawRepresentation: Data(base64Encoded: "{info["SUPublicEDKey"]}")!)
let ok = key.isValidSignature(Data(base64Encoded: "{signature}")!, for: try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
exit(ok ? 0 : 1)'''
if subprocess.run(["swift", "-", str(dmg)], input=swift, text=True).returncode:
    sys.exit("The update key does not match packaging/sparkle.pub")

section = re.search(rf"^## \[{re.escape(version)}\][^\n]*\n(.*?)(?=^## \[|^\[|\Z)", (root / "CHANGELOG.md").read_text(), re.M | re.S)
if not section:
    sys.exit(f"CHANGELOG.md has no [{version}] section")


def inline(text):
    text = re.sub(r"\[([^\]]+)\]\((https://[^)\s]+)\)", r'<a href="\2">\1</a>', escape(text))
    return re.sub(r"`([^`]+)`", r"<code>\1</code>", text)


html, listing = [], False
for line in section[1].strip().splitlines():
    item = line.startswith("- ")
    if listing and line.strip() and not item:
        html.append("</ul>"); listing = False
    if item:
        if not listing:
            html.append("<ul>"); listing = True
        html.append(f"<li>{inline(line[2:])}</li>")
    elif line.startswith("### "):
        html.append(f"<h3>{inline(line[4:])}</h3>")
    elif line.strip():
        html.append(f"<p>{inline(line)}</p>")
if listing:
    html.append("</ul>")
style = "<style>:root{color-scheme:light dark}body{font:13px/1.5 -apple-system;margin:14px 16px}h3{font-size:13px;margin:12px 0 4px}ul{margin:0;padding-left:18px}li{margin:5px 0}</style>"

out.write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Margin</title>
    <item>
      <title>Margin {version}</title>
      <pubDate>{email.utils.formatdate(localtime=True)}</pubDate>
      <sparkle:version>{build}</sparkle:version>
      <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>{info["LSMinimumSystemVersion"]}</sparkle:minimumSystemVersion>
      <description><![CDATA[{style}{"".join(html)}]]></description>
      <enclosure url="{base}/{dmg.name}" length="{dmg.stat().st_size}" type="application/octet-stream" sparkle:edSignature="{signature}"/>
    </item>
  </channel>
</rss>
""")
print(f"Wrote {out.name} for {version} ({build})")
