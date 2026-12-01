"""Pure helpers for converting scraped chord sheets to inline ChordPro."""
import re

CHORD_TAG_RE = re.compile(r"\[ch\](.*?)\[/ch\]", re.IGNORECASE)
BRACE_RE = re.compile(r"\{([^{}]+)\}")
TAB_TAG_RE = re.compile(r"\[/?tab\]", re.IGNORECASE)
STRUM_RE = re.compile(
    r"(?i)^\s*(strumm?ing(?:\s+pattern)?|бой|схема\s+боя)(\s*:|\s*$)"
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
    result = text
    # Insert from the end so earlier positions stay valid.
    for position, chord in reversed(sorted(chords, key=lambda item: item[0])):
        position = max(0, min(position, len(result)))
        result = result[:position] + "{" + chord + "}" + result[position:]
    return result


def wrap_existing_chords(text: str, chords):
    """Wrap chord names already present in text with {Chord} markers."""
    result = text
    for position, chord in reversed(sorted(chords, key=lambda item: item[0])):
        position = max(0, min(position, len(result)))
        end = position + len(chord)
        if result[position:end] == chord:
            result = result[:position] + "{" + chord + "}" + result[end:]
        else:
            result = result[:position] + "{" + chord + "}" + result[position:]
    return result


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

        if is_tab:
            line_type = "tab"
            in_tab = next_tab
            i += 1
        elif is_chord_only_tag_line(cleaned) and i + 1 < len(raw_lines):
            next_cleaned, next_state, next_is_tab = strip_tab_tags(
                raw_lines[i + 1], in_tab
            )
            next_cleaned = next_cleaned.rstrip()
            can_merge = (
                not next_is_tab
                and bool(next_cleaned.strip())
                and not next_cleaned.lstrip().startswith("[")
                and not is_chord_only_tag_line(next_cleaned)
                and not has_tag_chords(next_cleaned)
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
