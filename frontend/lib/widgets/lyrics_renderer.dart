import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/music_theory.dart';
import '../utils/platform_utils.dart';

class ChordLyricsLine extends StatelessWidget {
  final String line;
  final bool showChords;
  final int transposeLevel;
  final Function(String) onChordTap;

  const ChordLyricsLine({
    super.key,
    required this.line,
    required this.showChords,
    this.transposeLevel = 0,
    required this.onChordTap,
  });

  @override
  Widget build(BuildContext context) {
    if (!showChords) {
      return Text(line, style: _lyricStyle(context));
    }

    final words = _tokenize(line);
    if (words.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: _spaceWidth(context),
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        for (final word in words) _buildWord(context, word),
      ],
    );
  }

  double _spaceWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: _lyricStyle(context)),
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }

  Widget _buildWord(BuildContext context, _Word word) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final part in word.parts) _buildPart(context, part),
      ],
    );
  }

  Widget _buildPart(BuildContext context, _Part part) {
    final lyric = part.text.isEmpty
        ? null
        : Text(part.text, style: _lyricStyle(context));

    if (part.chord == null) {
      return lyric ?? const SizedBox.shrink();
    }

    final displayChord = MusicTheory.transposeChord(
      part.chord!,
      transposeLevel,
    );

    final chordLabel = Padding(
      padding: const EdgeInsets.only(bottom: 2, right: 4),
      child: Text(
        displayChord,
        style: _chordStyle(context),
      ),
    );

    // InkWell requires a Material ancestor and crashes inside CupertinoApp on iOS.
    final Widget tappableChord = isCupertinoPlatform
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChordTap(part.chord!),
            child: chordLabel,
          )
        : InkWell(
            onTap: () => onChordTap(part.chord!),
            borderRadius: BorderRadius.circular(4),
            child: chordLabel,
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tappableChord,
        if (lyric != null) lyric,
      ],
    );
  }

  TextStyle _chordStyle(BuildContext context) {
    if (isCupertinoPlatform) {
      return TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: CupertinoTheme.of(context).primaryColor,
      );
    }
    return GoogleFonts.roboto(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: Theme.of(context).colorScheme.primary,
    );
  }

  TextStyle _lyricStyle(BuildContext context) {
    if (isCupertinoPlatform) {
      return TextStyle(
        fontSize: 16,
        height: 1.5,
        color: CupertinoDynamicColor.resolve(CupertinoColors.label, context),
      );
    }
    return GoogleFonts.roboto(
      fontSize: 16,
      height: 1.5,
      color: Theme.of(context).colorScheme.onSurface,
    );
  }

  /// Splits a ChordPro line into words. Each word keeps its chord changes as
  /// adjacent parts, so a chord inside a word does not break the word itself.
  List<_Word> _tokenize(String rawLine) {
    final words = <_Word>[];
    var parts = <_Part>[];
    final buffer = StringBuffer();
    String? pendingChord;

    void flushPart() {
      if (buffer.isNotEmpty || pendingChord != null) {
        parts.add(_Part(chord: pendingChord, text: buffer.toString()));
        buffer.clear();
        pendingChord = null;
      }
    }

    void flushWord() {
      if (parts.isNotEmpty) {
        words.add(_Word(parts));
        parts = <_Part>[];
      }
    }

    int index = 0;
    while (index < rawLine.length) {
      final char = rawLine[index];
      if (char == '{') {
        final end = rawLine.indexOf('}', index + 1);
        if (end != -1) {
          flushPart();
          pendingChord = rawLine.substring(index + 1, end);
          index = end + 1;
          continue;
        }
      }

      if (char == ' ') {
        flushPart();
        flushWord();
      } else {
        buffer.write(char);
      }
      index++;
    }

    flushPart();
    flushWord();
    return words;
  }
}

class _Part {
  const _Part({this.chord, required this.text});

  final String? chord;
  final String text;
}

class _Word {
  const _Word(this.parts);

  final List<_Part> parts;
}
