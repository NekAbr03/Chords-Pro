import unittest

from chordpro import (
    chord_line_display,
    detect_line_type,
    insert_braces,
    is_chord_only_tag_line,
    looks_like_tab,
    merge_tag_chord_line,
    parse_tag_content,
    strip_tab_tags,
    wrap_existing_chords,
)


class ChordProHelpersTest(unittest.TestCase):
    def test_chord_line_display_ignores_markup_width(self):
        line = "[ch]Em[/ch]   [ch]G[/ch]   [ch]D[/ch]"
        text, chords = chord_line_display(line)
        self.assertEqual(text, "Em   G   D")
        self.assertEqual(chords, [(0, "Em"), (5, "G"), (9, "D")])

    def test_merge_chord_line_into_lyrics(self):
        chord_line = "[ch]Em[/ch]   [ch]G[/ch]   [ch]D[/ch]"
        lyric = "Today is gonna be the day"
        merged = merge_tag_chord_line(chord_line, lyric)
        self.assertEqual(merged, "{Em}Today {G}is {D}gonna be the day")

    def test_insert_multiple_braces(self):
        self.assertEqual(
            insert_braces("Hello world", [(0, "C"), (6, "G")]),
            "{C}Hello {G}world",
        )

    def test_wrap_existing_chords(self):
        self.assertEqual(
            wrap_existing_chords("Em   G", [(0, "Em"), (5, "G")]),
            "{Em}   {G}",
        )

    def test_inline_tab_tags(self):
        self.assertEqual(
            strip_tab_tags("[tab][Intro]", False),
            ("[Intro]", True, True),
        )
        self.assertEqual(
            strip_tab_tags("Cm 8-10[/tab]", True),
            ("Cm 8-10", False, True),
        )
        self.assertEqual(
            strip_tab_tags("plain lyrics", False),
            ("plain lyrics", False, False),
        )

    def test_chord_only_detection(self):
        self.assertTrue(is_chord_only_tag_line("[ch]G[/ch]   [ch]B[/ch]"))
        self.assertFalse(is_chord_only_tag_line("[ch]G[/ch] lyric"))
        self.assertFalse(is_chord_only_tag_line("plain lyric"))

    def test_strumming_detection(self):
        self.assertEqual(detect_line_type("Strumming pattern: D DU"), "strumming")
        self.assertEqual(detect_line_type("Suggested Strumming: DU,DU"), "strumming")
        self.assertEqual(detect_line_type("Бой: D DU UDU"), "strumming")
        self.assertEqual(detect_line_type("Схема боя: D DU"), "strumming")
        self.assertEqual(detect_line_type("Просто текст"), "lyrics")
        self.assertEqual(detect_line_type("Идёт последний бой"), "lyrics")
        self.assertEqual(detect_line_type("Прибой шумит"), "lyrics")

    def test_tab_detection_patterns(self):
        self.assertTrue(looks_like_tab("e|--0--|"))
        self.assertTrue(looks_like_tab("G 3-5-5-4-3-3"))
        self.assertTrue(looks_like_tab("Em 0-2-2-0-3(3) (= Em7)"))
        self.assertTrue(looks_like_tab("Dsus4 x-x-0-2-3-3 or x-x-0-0-3-3"))
        self.assertTrue(looks_like_tab("E-A-D-G-B-e"))
        self.assertFalse(looks_like_tab("Просто текст"))
        self.assertFalse(looks_like_tab("1-2-3"))

    def test_insert_braces_past_end_does_not_nest_markers(self):
        self.assertEqual(
            insert_braces(".", [(0, "Cm"), (5, "Fm")]),
            "{Cm}.{Fm}",
        )

    def test_ug_tab_block_merges_chords_and_lyrics(self):
        content = "\n".join([
            "[tab][Verse]",
            "[ch]C[/ch] [ch]F[/ch]",
            "Right at home",
            "e|--0--|",
            "[/tab]",
        ])
        lines = parse_tag_content(content)
        self.assertEqual(lines[0]["original"], "[Verse]")
        self.assertEqual(lines[0]["type"], "lyrics")
        self.assertIn("{C}", lines[1]["original"])
        self.assertIn("{F}", lines[1]["original"])
        self.assertEqual(lines[1]["type"], "lyrics")
        self.assertEqual(lines[2]["type"], "tab")

    def test_ug_tab_string_labels_are_kept_as_tab(self):
        content = "\n".join([
            "[tab]e|---------------X---------------|",
            "[ch]B[/ch]|-----------X-------X-----------|",
            "[ch]G[/ch]|-------X---------------X-------|",
            "D|-------------------------------|",
            "[ch]A[/ch]|---X---------------------------|",
            "E|-------------------------------|[/tab]",
        ])
        lines = parse_tag_content(content)
        self.assertEqual([line["type"] for line in lines], ["tab"] * 6)
        self.assertEqual(
            lines[1]["original"],
            "B|-----------X-------X-----------|",
        )

    def test_ug_content_pipeline(self):
        content = "\n".join([
            "[Intro]",
            "[ch]Em[/ch]   [ch]G[/ch]",
            "Today is gonna be the day",
            "[tab][Verse]",
            "e|--0--|",
            "B|--1--|",
            "[/tab]",
            "Strumming pattern: D DU",
        ])
        lines = parse_tag_content(content)

        self.assertEqual(lines[0]["original"], "[Intro]")
        self.assertEqual(lines[0]["type"], "lyrics")
        self.assertEqual(
            lines[1]["original"],
            "{Em}Today {G}is gonna be the day",
        )
        self.assertEqual(lines[1]["type"], "lyrics")
        self.assertEqual(lines[2]["original"], "[Verse]")
        self.assertEqual(lines[2]["type"], "lyrics")
        self.assertEqual(lines[3]["type"], "tab")
        self.assertEqual(lines[4]["type"], "tab")
        self.assertEqual(lines[5]["original"], "")
        self.assertEqual(lines[6]["type"], "strumming")

    def test_chord_line_is_not_merged_into_section_header(self):
        content = "[ch]Em[/ch]\n[Verse]\nSome lyrics"
        lines = parse_tag_content(content)
        self.assertEqual(lines[0]["original"], "{Em}")
        self.assertEqual(lines[1]["original"], "[Verse]")
        self.assertEqual(lines[2]["original"], "Some lyrics")


if __name__ == "__main__":
    unittest.main()
