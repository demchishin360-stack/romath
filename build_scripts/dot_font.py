"""Builds the Romath dot-matrix fonts. Standard library only.

RomathDot:     interface face. Lowercase letters share the capital glyphs.
RomathDotText: monospaced face with real lowercase letters for input and code,
               where the letter case is data.

RomathIcons:   navigation icons on an 11 x 11 dot grid.

Usage: python build_scripts/dot_font.py [output directory]
"""

import struct
import sys
from pathlib import Path

PITCH = 100  # Font units between dot centres; a capital is seven dots tall.
UNITS = 1000
ASCENT, DESCENT = 950, 250  # Centres capitals in the line box.
WEIGHTS = {"Regular": (400, 43), "Bold": (700, 52)}

# A glyph is one base-32 digit per row, top to bottom; each digit is five dots.
# Rows eight and nine are below the baseline.
SHARED = {
    "0": "ehhhhhe", "1": "4c4444e", "2": "eh1248v", "3": "v2421he",
    "4": "26aiv22", "5": "vgu11he", "6": "68guhhe", "7": "v124888",
    "8": "ehhehhe", "9": "ehhf12c",
    "A": "ehhvhhh", "B": "uhhuhhu", "C": "ehggghe", "D": "sihhhis",
    "E": "vgguggv", "F": "vgguggg", "G": "ehgnhhf", "H": "hhhvhhh",
    "I": "e44444e", "J": "72222ic", "K": "hikokih", "L": "ggggggv",
    "M": "hrllhhh", "N": "hhpljhh", "O": "ehhhhhe", "P": "uhhuggg",
    "Q": "ehhhlid", "R": "uhhukih", "S": "fgge11u", "T": "v444444",
    "U": "hhhhhhe", "V": "hhhhha4", "W": "hhhllla", "X": "hha4ahh",
    "Y": "hhha444", "Z": "v1248gv",
    "Б": "vgguhhu", "Г": "vgggggg", "Д": "eaaaavh", "Ё": "a0vgugv",
    "Ж": "lle4ell", "З": "eh161he", "И": "hhjlphh", "Й": "a4hjlph",
    "Л": "799999h", "П": "vhhhhhh", "У": "hhhf11e", "Ф": "4ellle4",
    "Ц": "iiiiiv1", "Ч": "hhhf111", "Ш": "llllllv", "Щ": "lllllv1",
    "Ъ": "o88e99e", "Ы": "hhhpllp", "Ь": "ggguhhu", "Э": "eh171he",
    "Ю": "illtlli", "Я": "fhhf59h", "Є": "ehgsghe", "Ї": "a0e444e",
    "Ґ": "1vggggg", "Ў": "a4hhf1e",
    "!": "4444404", '"': "aa00000", "#": "aavavaa", "$": "4fke5u4",
    "%": "op248j3", "&": "cik8lid", "'": "4400000", "(": "2488842",
    ")": "8422248", "*": "04lel40", "+": "044v440", ",": "00000448",
    "-": "000e000", ".": "00000cc", "/": "01248g0", ":": "0cc0cc0",
    ";": "0cc0c48", "<": "248g842", "=": "00v0v00", ">": "8421248",
    "?": "eh12404", "@": "ehnlnge", "[": "e88888e", "\\": "0g84210",
    "]": "e22222e", "^": "4ah0000", "_": "000000v", "`": "8400000",
    "{": "2448442", "|": "4444444", "}": "8442448", "~": "008l200",
    "«": "005aka5", "»": "00ka5ak", "—": "000v000", "…": "000000l",
    "•": "00eee00", "·": "0004000", "×": "00ha4ah", "→": "042v240",
    "←": "048v840", "↑": "4el4444", "↓": "4444le4", "°": "6996000",
}

LOWER = {
    "a": "00e1fhf", "b": "ggmphhu", "c": "00egghe", "d": "11djhhf",
    "e": "00ehvge", "f": "698s888", "g": "00fhhf1e", "h": "ggmphhh",
    "i": "40c444e", "j": "2062222ic", "k": "ggikoki", "l": "c44444e",
    "m": "00qllll", "n": "00mphhh", "o": "00ehhhe", "p": "00uhhugg",
    "q": "00fhhf11", "r": "00mpggg", "s": "00fge1u", "t": "88s8896",
    "u": "00hhhjd", "v": "00hhha4", "w": "00hhlla", "x": "00ha4ah",
    "y": "00hhhf1e", "z": "00v248v",
    "б": "1eguhhe", "в": "00uhuhu", "г": "00vgggg", "д": "006aaavh",
    "ё": "a0ehvge", "ж": "00le4el", "з": "00u1e1u", "и": "00hjlph",
    "й": "40hjlph", "к": "00ikoki", "л": "007999h", "м": "00hrllh",
    "н": "00hhvhh", "п": "00vhhhh", "т": "00v4444", "ф": "44ellle44",
    "ц": "00iiiiv1", "ч": "00hhf11", "ш": "00llllv", "щ": "00llllv1",
    "ъ": "00o8e9e", "ы": "00hhplp", "ь": "00gguhu", "э": "00u1f1u",
    "ю": "00iltli", "я": "00fhf9h", "є": "00egsge", "ї": "a0c444e",
    "ґ": "01vgggg", "ў": "40hhhf1e",
    # Keeps zero apart from the letter O in keys and addresses.
    "0": "ehjlphe",
}

ICONS = [
    # Home, servers, settings: U+E000 onwards, mirrored in lib/pages/theme/icons.dart
    ".....#.....|....#.#....|...#...#...|..#.....#..|.#.......#.|#.........#|"
    ".#.......#.|.#..###..#.|.#..#.#..#.|.#..#.#..#.|.#########.",
    "###########|#.........#|#.#.#.....#|#.........#|###########|...........|"
    "###########|#.........#|#.#.#.....#|#.........#|###########",
    "..###......|###.#######|..###......|...........|......###..|#######.###|"
    "......###..|...........|.###.......|##.########|.###.......",
]

SAME_CAPITAL = dict(zip("АВЕКМНОРСТХІЅЈ", "ABEKMHOPCTXISJ"))
SAME_LOWER = dict(zip("аеосрхуіѕј", "aeocpxyisj"))
ALIASES = {"“": '"', "”": '"', "„": '"', "‘": "'", "’": "'", "–": "—",
           "−": "—", "‑": "-"}


def glyph_map(text_face):
    glyphs = dict(SHARED)
    for copy, source in SAME_CAPITAL.items():
        glyphs[copy] = glyphs[source]
    if text_face:
        glyphs |= LOWER
        for copy, source in SAME_LOWER.items():
            glyphs[copy] = glyphs[source]
    else:
        for char in list(glyphs):
            if len(char.lower()) == 1:
                glyphs.setdefault(char.lower(), glyphs[char])
    for copy, source in ALIASES.items():
        glyphs[copy] = glyphs[source]
    return glyphs


def dot(cx, cy, r):
    return [
        (cx - r, cy, 1), (cx - r, cy + r, 0), (cx, cy + r, 1),
        (cx + r, cy + r, 0), (cx + r, cy, 1), (cx + r, cy - r, 0),
        (cx, cy - r, 1), (cx - r, cy - r, 0),
    ]


def outline(code, radius, monospaced, digit):
    """Returns (advance, contours); a contour is (x, y, on_curve) points."""
    rows = [int(value, 32) for value in code]
    used = [bit for bit in range(5) if any(row >> (4 - bit) & 1 for row in rows)]
    first, last = (0, 4) if monospaced or digit else (used[0], used[-1])
    contours = []
    for y, row in enumerate(rows):
        for bit in range(5):
            if not row >> (4 - bit) & 1:
                continue
            cx = (bit - first) * PITCH + PITCH
            cy = (6 - y) * PITCH + PITCH // 2
            contours.append(dot(cx, cy, radius))
    return (last - first + 2) * PITCH, contours


def encode_glyph(contours):
    if not contours:
        return b"", (0, 0, 0, 0)
    points = [point for contour in contours for point in contour]
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    box = (min(xs), min(ys), max(xs), max(ys))
    data = struct.pack(">hhhhh", len(contours), *box)
    end = -1
    for contour in contours:
        end += len(contour)
        data += struct.pack(">H", end)
    data += struct.pack(">H", 0) + bytes(point[2] for point in points)
    for axis in (0, 1):
        previous = 0
        for point in points:
            data += struct.pack(">h", point[axis] - previous)
            previous = point[axis]
    return data + b"\0" * (-len(data) % 4), box


def cmap_table(mapping):
    segments = []
    for code, glyph in sorted(mapping.items()):
        if segments and code == segments[-1][1] + 1 and (
            glyph - code == segments[-1][2]
        ):
            segments[-1][1] = code
        else:
            segments.append([code, code, glyph - code])
    segments.append([0xFFFF, 0xFFFF, 1])
    count = len(segments)
    power = 1
    while power * 2 <= count:
        power *= 2
    body = struct.pack(">HHHH", count * 2, power * 2,
                       power.bit_length() - 1, (count - power) * 2)
    body += b"".join(struct.pack(">H", s[1]) for s in segments) + b"\0\0"
    body += b"".join(struct.pack(">H", s[0]) for s in segments)
    body += b"".join(struct.pack(">H", s[2] & 0xFFFF) for s in segments)
    body += b"\0\0" * count
    table = struct.pack(">HHH", 4, len(body) + 6, 0) + body
    return struct.pack(">HHHHI", 0, 1, 3, 1, 12) + table


def name_table(family, style):
    names = {1: family, 2: style, 3: f"{family}-{style}",
             4: f"{family} {style}", 5: "Version 1.0", 6: f"{family}-{style}"}
    records, storage = b"", b""
    for key, value in names.items():
        encoded = value.encode("utf-16-be")
        records += struct.pack(">HHHHHH", 3, 1, 0x409, key, len(encoded),
                               len(storage))
        storage += encoded
    return struct.pack(">HHH", 0, len(names), 6 + len(records)) + (
        records + storage)


def checksum(data):
    data += b"\0" * (-len(data) % 4)
    return sum(struct.unpack(f">{len(data) // 4}I", data)) & 0xFFFFFFFF


def build_text(family, style, weight, radius, monospaced):
    space = 6 * PITCH if monospaced else 4 * PITCH
    # Glyph 0 is the box shown for a character that no fallback font has.
    glyphs = [outline("vhhhhhv", radius, True, False), (space, [])]
    mapping = {0x20: 1, 0xA0: 1, 0x202F: 1}
    known = {}
    for char, code in glyph_map(monospaced).items():
        key = (code, char.isdigit())
        if key not in known:
            known[key] = len(glyphs)
            glyphs.append(outline(code, radius, monospaced, char.isdigit()))
        mapping[ord(char)] = known[key]
    return build(family, style, weight, glyphs, mapping, monospaced)


def build_icons():
    glyphs = [(11 * PITCH, [])]
    for rows in ICONS:
        glyphs.append((11 * PITCH, [
            dot(x * PITCH + 50, (10 - y) * PITCH + 50, 48)
            for y, row in enumerate(rows.split("|"))
            for x, cell in enumerate(row) if cell == "#"
        ]))
    mapping = {0xE000 + index: index + 1 for index in range(len(ICONS))}
    return build("RomathIcons", "Regular", 400, glyphs, mapping, True,
                 units=11 * PITCH, ascent=11 * PITCH, descent=0)


def build(family, style, weight, glyphs, mapping, monospaced,
          units=UNITS, ascent=ASCENT, descent=DESCENT):
    glyf, offsets, boxes, metrics = b"", [0], [], b""
    for advance, contours in glyphs:
        data, box = encode_glyph(contours)
        glyf += data
        offsets.append(len(glyf))
        if contours:
            boxes.append(box)
        metrics += struct.pack(">Hh", advance, box[0])
    bounds = (min(b[0] for b in boxes), min(b[1] for b in boxes),
              max(b[2] for b in boxes), max(b[3] for b in boxes))
    widest = max(advance for advance, _ in glyphs)
    dots = max(len(contours) for _, contours in glyphs)
    bold = weight >= 700
    tables = {
        b"OS/2": struct.pack(
            ">HhHHHhhhhhhhhhhh10s4I4sHHHhhhHHIIhhHHH", 4, 5 * PITCH, weight, 5,
            0, 650, 600, 0, 75, 650, 600, 0, 350, 50, 300, 0,
            bytes([2, 0, 5, 9 if monospaced else 3] + [0] * 6),
            0x201, 0, 0, 0, b"RMTH", 0x20 if bold else 0x40,
            min(mapping), max(mapping), ascent, -descent, 0, ascent, descent,
            5, 0, 5 * PITCH, 7 * PITCH, 0, 0x20, 0),
        b"cmap": cmap_table(mapping),
        b"glyf": glyf,
        b"head": struct.pack(
            ">IIIIHHQQhhhhHHhhh", 0x10000, 0x10000, 0, 0x5F0F3CF5, 3, units,
            0, 0, *bounds, 1 if bold else 0, 7, 2, 1, 0),
        b"hhea": struct.pack(
            ">IhhhHhhhhhhhhhhhH", 0x10000, ascent, -descent, 0, widest, 0, 0,
            bounds[2], 1, 0, 0, 0, 0, 0, 0, 0, len(glyphs)),
        b"hmtx": metrics,
        b"loca": struct.pack(f">{len(offsets)}I", *offsets),
        b"maxp": struct.pack(">I14H", 0x10000, len(glyphs), dots * 8, dots,
                             0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0),
        b"name": name_table(family, style),
        b"post": struct.pack(">IIhhIIIII", 0x30000, 0, -100, 50,
                             int(monospaced), 0, 0, 0, 0),
    }
    offset = 12 + 16 * len(tables)
    power = 8
    directory = struct.pack(">IHHHH", 0x10000, len(tables), power * 16, 3,
                            (len(tables) - power) * 16)
    body, head_at = b"", 0
    for tag, data in sorted(tables.items()):
        if tag == b"head":
            head_at = offset + len(body)
        directory += struct.pack(">4sIII", tag, checksum(data),
                                 offset + len(body), len(data))
        body += data + b"\0" * (-len(data) % 4)
    font = bytearray(directory + body)
    struct.pack_into(">I", font, head_at + 8,
                     (0xB1B0AFBA - checksum(bytes(font))) & 0xFFFFFFFF)
    return bytes(font)


def main():
    root = Path(__file__).resolve().parent.parent
    output = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "assets/fonts"
    output.mkdir(parents=True, exist_ok=True)
    for family, monospaced in (("RomathDot", False), ("RomathDotText", True)):
        for style, (weight, radius) in WEIGHTS.items():
            path = output / f"{family}-{style}.ttf"
            path.write_bytes(build_text(family, style, weight, radius,
                                        monospaced))
    (output / "RomathIcons.ttf").write_bytes(build_icons())


if __name__ == "__main__":
    main()
