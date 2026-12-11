"""Lists app text that has no Tamil translation yet.

Run from the project folder: python tool/words.py
It finds text given to tr() and to the shared widgets that translate their own text. Words inside lists and
enums are found by the second pattern, which also catches some text that never needs a translation.
"""
import glob
import re

QUOTED = r"""(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")"""
JOINED = rf"({QUOTED}(?:\s*{QUOTED})*)"
PATTERNS = [
    rf"\btr\(\s*{JOINED}",
    rf"\b(?:title|detail|label|text|action|advice):\s*{JOINED}",
    rf"\b(?:Pill|SectionTitle)\(\s*{JOINED}",
    rf"[?:]\s*{JOINED}\s*[,):;\n]",
    rf"\(\s*(?:Icons\.\w+,\s*)?(?:Tone\.\w+,\s*)?{JOINED},",
    rf"\b(?:first|stay|name):\s*{JOINED}",
    rf"=>\s*{JOINED}",
    rf"^\s*{JOINED},$",
]


def plain(joined):
    parts = re.findall(QUOTED, joined)
    return "".join(re.sub(r"\\(.)", r"\1", p[1:-1]) for p in parts)


def main():
    done = {plain(m[1]) for m in re.finditer(rf"^\s*{JOINED}\s*:", open("lib/core/tamil.dart", encoding="utf8").read(), re.M)}
    missing = {}
    for path in glob.glob("lib/**/*.dart", recursive=True):
        if path.endswith(("tamil.dart", "map_style.dart", "guides_data.dart")):
            continue
        source = re.sub(r"^\s*(?:///?|import ).*$", "", open(path, encoding="utf8").read(), flags=re.M)
        for pattern in PATTERNS:
            for m in re.finditer(pattern, source, re.M):
                text = plain(m[1])
                if text not in done and re.search(r"[A-Za-z]{2}", text) and "$" not in text and not re.fullmatch(r"[a-z_\-/.]+", text):
                    missing.setdefault(text, path)
    for text, path in sorted(missing.items(), key=lambda item: item[1]):
        print(f"{path.split(chr(92))[-1]}: {text}")
    print(len(missing), "without Tamil,", len(done), "done")


if __name__ == "__main__":
    main()
