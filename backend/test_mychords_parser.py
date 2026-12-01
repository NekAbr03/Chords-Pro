import unittest

from bs4 import BeautifulSoup

from mychords_parser import parse_mychords_container


class MyChordsParserTest(unittest.TestCase):
    def test_single_line_chords_keep_spaces(self):
        html = (
            '<div itemprop="text">'
            '<div class="single-line">'
            '<span class="b-lr-section">Chorus</span>:'
            '<span class="b-accord__symbol">Fadd9</span> '
            '<span class="b-accord__symbol">B</span> '
            '<span class="b-accord__symbol">B</span>'
            '</div>'
            '</div>'
        )
        soup = BeautifulSoup(html, "html.parser")
        lines = parse_mychords_container(soup.find("div", itemprop="text"))

        self.assertEqual(len(lines), 1)
        self.assertEqual(lines[0]["original"], "Chorus:{Fadd9} {B} {B}")
        self.assertNotIn("Fadd9BB", lines[0]["original"])
        self.assertEqual(lines[0]["type"], "lyrics")

    def test_tab_subline_is_kept_as_tab(self):
        html = (
            '<div itemprop="text">'
            '<div class="subline">'
            '<span class="b-words__tab-row">---|--2--|--0--|</span>'
            '</div>'
            '<div class="subline">'
            '<span class="b-words__tab-row">---|--3--|-----|</span>'
            '</div>'
            '</div>'
        )
        soup = BeautifulSoup(html, "html.parser")
        lines = parse_mychords_container(soup.find("div", itemprop="text"))

        self.assertEqual(len(lines), 2)
        self.assertEqual(lines[0]["type"], "tab")
        self.assertTrue(lines[0]["original"].startswith("---|--2--"))
        self.assertEqual(lines[1]["type"], "tab")

    def test_pline_chord_and_lyric_are_merged(self):
        html = (
            '<div itemprop="text">'
            '<div class="pline">'
            '<div class="subline">'
            '<span class="b-accord__symbol">Am</span> '
            '<span class="b-accord__symbol">C</span>'
            '</div>'
            '<div class="subline">Hello world</div>'
            '</div>'
            '</div>'
        )
        soup = BeautifulSoup(html, "html.parser")
        lines = parse_mychords_container(soup.find("div", itemprop="text"))

        self.assertEqual(len(lines), 1)
        self.assertIn("{Am}", lines[0]["original"])
        self.assertIn("{C}", lines[0]["original"])
        self.assertIn("lo world", lines[0]["original"])

    def test_short_lyric_is_not_merged_into_chords(self):
        html = (
            '<div itemprop="text">'
            '<div class="pline"><div class="c-subline">'
            '<span class="subline">  '
            '<span class="b-accord__symbol">Cm</span> '
            '<span class="b-accord__symbol">Fm</span>'
            '</span>'
            '<span class="subline"> .</span>'
            '</div></div>'
            '</div>'
        )
        soup = BeautifulSoup(html, "html.parser")
        lines = parse_mychords_container(soup.find("div", itemprop="text"))

        self.assertEqual(len(lines), 2)
        self.assertIn("{Cm}", lines[0]["original"])
        self.assertIn("{Fm}", lines[0]["original"])
        self.assertNotIn("{F{", lines[0]["original"])
        self.assertEqual(lines[1]["original"].strip(), ".")


if __name__ == "__main__":
    unittest.main()
