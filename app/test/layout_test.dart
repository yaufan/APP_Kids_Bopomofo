import 'package:bopomofo_train/core/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The station fits on small phones too (360×640, with the status bar and
/// a row of three buttons at the bottom): nothing is cut off, and
/// everything a child taps is on screen.
void main() {
  setUpAll(loadFonts);

  const phones = {
    '360×640 with three buttons': (Size(360, 640), EdgeInsets.only(top: 24, bottom: 48)),
    '360×640': (Size(360, 640), EdgeInsets.only(top: 24)),
    '360×780 with three buttons': (Size(360, 780), EdgeInsets.only(top: 28, bottom: 48)),
    '393×851': (Size(393, 851), EdgeInsets.only(top: 28, bottom: 16)),
    'tablet 800×1280': (Size(800, 1280), EdgeInsets.only(top: 24, bottom: 48)),
  };

  for (final MapEntry(key: name, value: (size, bars)) in phones.entries) {
    for (final level in Level.values) {
      testWidgets('the station fits: $name, ${level.zh}', (tester) async {
        final app = await TestApp.start(
          tester,
          game: Game(driver: Driver.bear, settings: Settings(level: level)),
          size: size * 3,
          ratio: 3,
          bars: bars,
        );
        await app.settle(3000);
        expect(tester.takeException(), isNull, reason: 'nothing overflows');
        final screen = Offset(0, bars.top) & Size(size.width, size.height - bars.top - bars.bottom);
        void onScreen(Finder f, String what) {
          expect(f, findsWidgets, reason: what);
          final r = tester.getRect(f.first);
          expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight - const Offset(.5, .5)), isTrue, reason: '$what $r is inside $screen');
        }

        for (final m in ['see', 'listen', 'write', 'rhyme', 'find']) {
          onScreen(find.byKey(ValueKey('module-$m')), m);
        }
        if (level == Level.big) onScreen(find.byKey(const ValueKey('module-spell')), 'spell');
        onScreen(find.bySemanticsLabel('司機'), 'the driver');
        onScreen(find.bySemanticsLabel('家長'), 'the parent button');
        onScreen(find.byKey(const ValueKey('station-0')), 'the first station');
        if (name == '360×640 with three buttons') await shoot(tester, 'small', 'station_360x640_${level.name}');
        await app.end();
      });
    }
  }
}
