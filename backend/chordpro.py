"""Pure helpers for converting scraped chord sheets to inline ChordPro."""
import re

CHORD_TAG_RE = re.compile(r"\[ch\](.*?)\[/ch\]", re.IGNORECASE)
BRACE_RE = re.compile(r"\{([^{}]+)\}")
TAB_TAG_RE = re.compile(r"\[/?tab\]", re.IGNORECASE)
STRUM_RE = re.compile(
    r"(?i)^\s*(suggested\s+)?"
    r"(strumm?ing(?:\s+pattern)?|бой|схема\s+боя)(\s*:|\s*$)"
)
TAB_LINE_RE = re.compile(r"^\s*[eEADGBeadgb]\s*\|")
TAB_BAR_RE = re.compile(r"\|[-0-9hp/\\xX~ ]{4,}\|")
STRING_NAMES_RE = re.compile(r"^[eEADGBeadgb](\s*-\s*[eEADGBeadgb])+$")
CHORD_FRET_RE = re.compile(
    r"^[A-G][#b]?[A-Za-z0-9]*(?:/[A-G][#b]?)?\s+(?:[xX0-9]{1,2}\s*-\s*){3,}[xX0-9]"
)
FRET_ONLY_RE = re.compile(r"^[xX0-9]{1,2}(?:\s*-\s*[xX0-9]{1,2}){3,}")


def looks_like_tab(text: str) -> bool:
    line = text.strip()
    if not line:
        return False
    return bool(
        TAB_LINE_RE.match(line)
        or TAB_BAR_RE.search(line)
        or STRING_NAMES_RE.match(line)
        or CHORD_FRET_RE.match(line)
        or FRET_ONLY_RE.match(line)
    )


def has_tag_chords(text: str) -> bool:
    return CHORD_TAG_RE.search(text) is not None


def is_chord_only_tag_line(text: str) -> bool:
    if not has_tag_chords(text):
        return False
    return CHORD_TAG_RE.sub("", text).strip() == ""


def convert_tag_chords(text: str) -> str:
    return CHORD_TAG_RE.sub(r"{\1}", text)


def insert_braces(text: str, chords):
    """Insert {Chord} markers at character positions into text."""
    result = []
    last = 0
    for position, chord in sorted(chords, key=lambda item: item[0]):
        position = max(0, min(position, len(text)))
        while position < len(text) and text[position] == " ":
            position += 1
        if position < last:
            position = last
        if position > last:
            result.append(text[last:position])
            last = position
        result.append("{" + chord + "}")
    result.append(text[last:])
    return "".join(result)


def wrap_existing_chords(text: str, chords):
    """Wrap chord names already present in text with {Chord} markers."""
    result = []
    last = 0
    for position, chord in sorted(chords, key=lambda item: item[0]):
        position = max(0, min(position, len(text)))
        if position < last:
            position = last
        if position > last:
            result.append(text[last:position])
            last = position
        end = position + len(chord)
        if text[position:end] == chord:
            result.append("{" + chord + "}")
            last = end
        else:
            result.append("{" + chord + "}")
    result.append(text[last:])
    return "".join(result)


def chord_line_display(chord_line: str):
    """Return the visible chord line and [(column, chord)] positions.

    UG markup ([ch]X[/ch]) must not count toward alignment columns.
    """
    parts = []
    chords = []
    length = 0
    last = 0
    for match in CHORD_TAG_RE.finditer(chord_line):
        prefix = chord_line[last:match.start()]
        parts.append(prefix)
        length += len(prefix)
        chord = match.group(1)
        chords.append((length, chord))
        parts.append(chord)
        length += len(chord)
        last = match.end()
    parts.append(chord_line[last:])
    return "".join(parts), chords


def merge_tag_chord_line(chord_line: str, lyric_line: str) -> str:
    """Merge a UG chord-only line with the lyric line below it."""
    _, chords = chord_line_display(chord_line)
    if not chords:
        return lyric_line
    return insert_braces(lyric_line, chords)


def strip_tab_tags(line: str, in_tab: bool):
    """Remove inline [tab]/[/tab] tags and return (line, new_state, is_tab)."""
    has_open = re.search(r"\[tab\]", line, re.IGNORECASE) is not None
    has_close = re.search(r"\[/tab\]", line, re.IGNORECASE) is not None
    is_tab = in_tab or has_open or has_close
    cleaned = TAB_TAG_RE.sub("", line)

    new_state = in_tab
    if has_open:
        new_state = True
    if has_close:
        new_state = False
    return cleaned, new_state, is_tab


def detect_line_type(text: str) -> str:
    return "strumming" if STRUM_RE.search(text) else "lyrics"


def parse_tag_content(content: str, romanize=None):
    """Convert UG wiki content (with [ch]/[tab] markup) to API lines."""
    if romanize is None:
        romanize = lambda _text: ""

    lines = []
    in_tab = False
    raw_lines = content.split("\n")
    i = 0

    while i < len(raw_lines):
        cleaned, next_tab, is_tab = strip_tab_tags(raw_lines[i], in_tab)
        cleaned = cleaned.rstrip()
        merged = cleaned

        if is_tab and has_tag_chords(cleaned) and looks_like_tab(
            CHORD_TAG_RE.sub(r"\1", cleaned)
        ):
            # String labels inside tab blocks are marked up as chords
            # (e.g. [ch]B[/ch]|--X--|). Keep them as plain tab lines so the
            # whole block stays tablature instead of leaking into lyrics.
            merged = CHORD_TAG_RE.sub(r"\1", cleaned)
            line_type = "tab"
            in_tab = next_tab
            i += 1
        elif is_tab and not has_tag_chords(cleaned) and (
            looks_like_tab(cleaned) or not cleaned.strip()
        ):
            line_type = "tab"
            in_tab = next_tab
            i += 1
        elif is_chord_only_tag_line(cleaned) and i + 1 < len(raw_lines):
            next_cleaned, next_state, next_is_tab = strip_tab_tags(
                raw_lines[i + 1], in_tab
            )
            next_cleaned = next_cleaned.rstrip()
            next_is_real_tab = next_is_tab and (
                looks_like_tab(next_cleaned) or not next_cleaned.strip()
            )
            _, positions = chord_line_display(cleaned)
            max_position = max((pos for pos, _ in positions), default=0)
            can_merge = (
                not next_is_real_tab
                and bool(next_cleaned.strip())
                and not next_cleaned.lstrip().startswith("[")
                and not is_chord_only_tag_line(next_cleaned)
                and not has_tag_chords(next_cleaned)
                and max_position <= len(next_cleaned)
            )
            if can_merge:
                merged = merge_tag_chord_line(cleaned, next_cleaned)
                line_type = detect_line_type(merged)
                in_tab = next_state
                i += 2
            else:
                display, chords = chord_line_display(cleaned)
                merged = wrap_existing_chords(display.rstrip(), chords)
                line_type = detect_line_type(merged)
                in_tab = next_tab
                i += 1
        else:
            merged = convert_tag_chords(cleaned)
            line_type = detect_line_type(merged)
            in_tab = next_tab
            i += 1

        lines.append({
            "original": merged,
            "romaji": romanize(merged),
            "type": line_type,
        })

    return lines
