#!/usr/bin/env python3
"""Generate the "Matrix" icon theme: phosphor outline folders and file types.

Only Adwaita's full-colour place/mimetype icons are overridden (blue folders,
white pages); everything else is inherited from Adwaita. Outputs are
committed; rerun after editing:  python3 gtk/gen-icons.py
"""
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".local/share/icons/Matrix")
GREEN, MID, DIM, DARK, BG = "#00FF41", "#00B82E", "#008F11", "#06260D", "#020A04"


def svg(body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">'
            '<defs><filter id="g" x="-30%" y="-30%" width="160%" height="160%">'
            '<feGaussianBlur stdDeviation="1.2"/></filter></defs>' + body + '</svg>\n')


def glow(paths, width=2):
    """the outline twice: blurred underneath for the phosphor glow, crisp on top"""
    s = f'fill="none" stroke="{GREEN}" stroke-width="{width}" stroke-linejoin="miter" stroke-linecap="square"'
    return f'<g filter="url(#g)" opacity=".55" {s}>{paths}</g><g {s}>{paths}</g>'


# ── folders ────────────────────────────────────────────────────────────────
FOLDER = (f'<path d="M5 11h14l4 4h20v24H5z" fill="{DARK}"/>'
          + glow('<path d="M5 11h14l4 4h20v24H5z"/>')
          + f'<path d="M5 19h38" stroke="{MID}" stroke-width="1.5"/>')

FOLDER_GLYPHS = {
    "folder": "",
    "user-home": '<path d="M17 33v-7l7-6 7 6v7h-5v-5h-4v5z"/>',
    "folder-download": '<path d="M24 22v11M19 28l5 5 5-5"/>',
    "folder-documents": '<path d="M18 24h12M18 28h12M18 32h8"/>',
    "folder-music": '<path d="M22 32v-9l8-2v9"/><circle cx="20" cy="32" r="2"/><circle cx="28" cy="30" r="2"/>',
    "folder-pictures": '<path d="M17 33l5-6 4 4 3-3 3 5zM28 24h.01"/>',
    "folder-videos": '<path d="M21 23v10l8-5z"/>',
    "folder-publicshare": '<circle cx="18" cy="28" r="2"/><circle cx="30" cy="23" r="2"/><circle cx="30" cy="33" r="2"/><path d="M20 27l8-3M20 29l8 3"/>',
    "folder-templates": '<path d="M18 23h12v10H18zM18 27h12"/>',
    "folder-remote": '<path d="M17 30a7 7 0 0 1 14 0M20 30a4 4 0 0 1 8 0M24 30h.01"/>',
    "user-desktop": '<path d="M17 22h14v9H17zM21 34h6"/>',
    "user-bookmarks": '<path d="M20 22h8v12l-4-3-4 3z"/>',
    "folder-drag-accept": '<path d="M24 22v10M19 27h10"/>',
}
FOLDER_ALIASES = {"inode-directory": "folder", "folder-open": "folder", "network-workgroup": "folder-remote"}

# ── files ──────────────────────────────────────────────────────────────────
PAGE = (f'<path d="M11 4h18l9 9v31H11z" fill="{BG}"/>'
        + glow('<path d="M11 4h18l9 9v31H11z"/><path d="M29 4v9h9"/>'))

FILE_GLYPHS = {
    "text-x-generic": '<path d="M16 21h16M16 26h16M16 31h16M16 36h10"/>',
    "text-x-script": '<path d="M16 24l5 4-5 4M24 34h8"/>',
    "application-x-executable": '<path d="M16 24l5 4-5 4M24 34h8"/>',
    "text-html": '<path d="M19 24l-4 4 4 4M29 24l4 4-4 4M26 22l-4 12"/>',
    "image-x-generic": '<path d="M15 36l6-8 5 5 3-3 5 6zM28 22h.01"/>',
    "audio-x-generic": '<path d="M21 34V22l11-3v12"/><circle cx="18.5" cy="34" r="2.5"/><circle cx="29.5" cy="31" r="2.5"/>',
    "video-x-generic": '<path d="M19 21v14l11-7z"/>',
    "package-x-generic": '<path d="M15 23l9-4 9 4v10l-9 4-9-4zM15 23l9 4 9-4M24 27v10"/>',
    "application-x-generic": '<path d="M15 23l9-4 9 4v10l-9 4-9-4zM15 23l9 4 9-4M24 27v10"/>',
    "x-office-document": '<path d="M16 21h16M16 26h16M16 31h16M16 36h10"/>',
    "font-x-generic": '<path d="M17 36l7-16 7 16M20 30h8"/>',
    "application-certificate": '<circle cx="24" cy="26" r="5"/><path d="M21 30l-2 7 5-2 5 2-2-7"/>',
}

TRASH = (f'<path d="M12 14h24l-2 28H14z" fill="{BG}"/>'
         + glow('<path d="M12 14h24l-2 28H14zM9 14h30M19 14V9h10v5M20 20v16M28 20v16"/>'))


def write(sub, name, data):
    d = os.path.join(OUT, "scalable", sub)
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, name + ".svg"), "w") as f:
        f.write(data)


def main():
    for name, glyph in FOLDER_GLYPHS.items():
        write("places", name, svg(FOLDER + (glow(glyph, 1.6) if glyph else "")))
    for alias, src in FOLDER_ALIASES.items():
        sub = "mimetypes" if alias == "inode-directory" else "places"
        write(sub, alias, svg(FOLDER + (glow(FOLDER_GLYPHS[src], 1.6) if FOLDER_GLYPHS[src] else "")))
    for name, glyph in FILE_GLYPHS.items():
        write("mimetypes", name, svg(PAGE + glow(glyph, 1.6)))
    write("places", "user-trash", svg(TRASH))
    with open(os.path.join(OUT, "index.theme"), "w") as f:
        f.write("[Icon Theme]\nName=Matrix\nComment=Phosphor outlines over Adwaita\n"
                "Inherits=Adwaita,hicolor\nDirectories=scalable/places,scalable/mimetypes\n\n"
                "[scalable/places]\nSize=48\nMinSize=8\nMaxSize=512\nType=Scalable\nContext=Places\n\n"
                "[scalable/mimetypes]\nSize=48\nMinSize=8\nMaxSize=512\nType=Scalable\nContext=MimeTypes\n")
    n = sum(len(fs) for _, _, fs in os.walk(OUT)) - 1
    print(f"{n} icons -> {OUT}")


if __name__ == "__main__":
    main()
