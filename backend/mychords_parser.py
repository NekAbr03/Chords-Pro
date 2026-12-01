"""MyChords HTML -> line list converter (no network dependencies)."""
from chordpro import detect_line_type, insert_braces, wrap_existing_chords


def collect_subline(node):
    """Return (plain text, [(column, chord)]) for one .subline node."""
    parts = []
    chords = []
    length = 0

    def walk(element):
        nonlocal length
        for child in element.contents:
            if isinstance(child, str):
                text = child.replace("\xa0", " ")
                parts.append(text)
                length += len(text)
            elif getattr(child, "name", None):
                classes = child.get("class") or []
                if "b-accord__symbol" in classes:
                    chord = child.get_text(strip=True)
                    if chord:
                        chords.append((length, chord))
                        parts.append(chord)
                        length += len(chord)
                else:
                    walk(child)

    walk(node)
    return "".join(parts), chords


def _append(lines, text, line_type):
    clean = text.replace("\xa0", " ").rstrip()
    if clean.strip():
        lines.append({"original": clean, "type": line_type})
    elif lines and lines[-1]["original"] != "":
        lines.append({"original": "", "type": "lyrics"})


def parse_mychords_container(container):
    """Convert a MyChords itemprop=text container to API-style lines."""
    lines = []
    if container is None:
        return lines

    for row in container.find_all("div", recursive=False):
        classes = row.get("class") or []

        if "single-line" in classes:
            plain, chords = collect_subline(row)
            _append(lines, wrap_existing_chords(plain, chords), detect_line_type(plain))

        elif "pline" in classes:
            candidates = [
                collect_subline(sub)
                for sub in row.find_all(class_="subline")
            ]
            index = 0
            while index < len(candidates):
                plain, chords = candidates[index]
                merged = None

                if chords and index + 1 < len(candidates):
                    next_plain, next_chords = candidates[index + 1]
                    max_position = max(position for position, _ in chords)
                    if (
                        not next_chords
                        and next_plain.strip()
                        and not next_plain.lstrip().startswith("[")
                        and max_position <= len(next_plain)
                    ):
                        merged = insert_braces(next_plain.rstrip(), chords)
                        index += 2

                if merged is None:
                    merged = wrap_existing_chords(plain.rstrip(), chords)
                    index += 1

                _append(lines, merged, detect_line_type(merged))

        elif "subline" in classes:
            tab_row = row.find(class_="b-words__tab-row")
            if tab_row is not None:
                _append(lines, tab_row.get_text(), "tab")
            else:
                plain, chords = collect_subline(row)
                _append(
                    lines,
                    wrap_existing_chords(plain, chords),
                    detect_line_type(plain),
                )

        else:
            text = row.get_text()
            if not text.strip():
                _append(lines, "", "lyrics")

    return lines
