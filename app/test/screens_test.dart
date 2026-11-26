import 'dart:async';

import 'package:bopomofo_train/app/strings.dart';
import 'package:bopomofo_train/app/widgets.dart';
import 'package:bopomofo_train/core/game.dart';
import 'package:bopomofo_train/core/providers.dart';
import 'package:bopomofo_train/core/voice.dart';
import 'package:bopomofo_train/features/parent/parent_gate.dart';
import 'package:bopomofo_train/features/write/write_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Things found in the review of 0.1.0: the play time, the voice between
/// screens, and quick taps in 寫寫看.
void main() {
  testWidgets('time in parent mode is not the child\'s play time', (tester) async {
    final app = await TestApp.start(tester);
    app.now = app.now.add(const Duration(minutes: 10));
    await app.settle(2600);
    ParentPass.grant();
    app.go('/parent');
    await app.settle(2600);
    app.now = app.now.add(const Duration(minutes: 20));
    await app.settle(2600);
    expect(app.location, '/parent');
    app.go('/');
    await app.settle(2600);
    expect(app.location, '/', reason: 'the child has played 10 of the 15 minutes');
    app.now = app.now.add(const Duration(minutes: 6));
    await app.settle(2600);
    expect(app.location, '/rest');
    await app.end();
  });

  testWidgets('today\'s minutes do not count while the app is in the background', (tester) async {
    final app = await TestApp.start(tester);
    await app.settle(2600);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    for (var i = 0; i < 4; i++) {
      await app.settle(30000);
    }
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await app.settle(400);
    expect(app.game.log(app.now).seconds, lessThan(10), reason: 'two minutes away are not two minutes played');
    await app.end();
  });

  testWidgets('leaving a screen stops its voice, but never the next screen\'s first line', (tester) async {
    final app = await TestApp.start(tester);
    app.go('/listen');
    await app.settle(1200);
    final stops = app.voice.stops;
    expect(stops, 0, reason: 'the listen screen spoke before the station went away');
    await app.tapLabel(Strings.home, ms: 1200);
    expect(app.location, '/');
    expect(app.voice.stops, 1, reason: 'the question does not go on over the station');
    app.go('/see');
    await app.settle(1200);
    expect(app.voice.stops, 1);
    await app.end();
  });

  testWidgets('寫寫看: a quick extra tap after the last star is fine', (tester) async {
    final app = await TestApp.start(tester);
    app.go('/write');
    await app.settle(800);
    await app.tapLabel(Strings.stepTap, ms: 300);
    final sym = app.game.row(book, 0).first;
    final strokes = book.symbols[sym]!.strokes;
    Offset at(Offset p) {
      final page = tester.getRect(find.byKey(const ValueKey('page')));
      return page.topLeft + BoxFit100(page.size).toScreen(p);
    }

    for (final s in strokes) {
      await tester.tapAt(at(s.first));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tapAt(at(strokes.last.first));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    await app.settle(1200);
    expect(app.voice.said.last, Strings.traceRoad);
    await app.end();
  });

  testWidgets('家裡找找: found after midnight marks the card on screen; the new day gets its own', (tester) async {
    final app = await TestApp.start(tester);
    app.now = DateTime(2026, 11, 15, 23, 58);
    app.container.read(sessionStartProvider.notifier).restart();
    app.change((g) => g.saw('ㄚ').saw('ㄧ').saw('ㄨ').saw('ㄛ').saw('ㄜ'));
    app.go('/find');
    await app.settle(800);
    final shown = app.game.task!;
    app.now = DateTime(2026, 11, 16, 0, 2);
    await app.settle(2600);
    await app.tapLabel(Strings.found, ms: 600);
    final hint = book.words[book.symbols[shown.sym]!.hints.first]!;
    await app.tapLabel(hint.zh, ms: 600);
    expect(app.game.task!.day, shown.day);
    expect(app.game.task!.sym, shown.sym);
    expect(app.game.task!.found, hint.id);
    expect(app.game.taskGiven(app.now), isFalse, reason: 'today\'s card is still to come');
    await app.settle(3000);
    await app.end();
  });

  testWidgets('the next step waits until a slow line has been said, but not for ever', (tester) async {
    final line = Completer<void>();
    var ran = 0;
    Later(const Duration(milliseconds: 500), () => ran++, after: line.future);
    await tester.pump(const Duration(seconds: 2));
    expect(ran, 0, reason: 'still speaking');
    line.complete();
    await tester.pump();
    expect(ran, 1);

    Later(const Duration(milliseconds: 500), () => ran++, after: Completer<void>().future, atMost: const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 2));
    expect(ran, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(ran, 2, reason: 'a voice that never says it is done does not hold the game up');

    Later(const Duration(milliseconds: 500), () => ran++).cancel();
    await tester.pump(const Duration(seconds: 1));
    expect(ran, 2);
  });

  group('play time (0.1.2)', () {
    testWidgets('time in the background is not play time', (tester) async {
      final app = await TestApp.start(tester);
      app.now = app.now.add(const Duration(minutes: 10));
      await app.settle(2600);
      await app.background(const Duration(minutes: 6));
      expect(app.location, '/', reason: 'six minutes away are not play: 10 of 15 minutes played');
      app.now = app.now.add(const Duration(minutes: 4));
      await app.settle(2600);
      expect(app.location, '/');
      app.now = app.now.add(const Duration(minutes: 2));
      await app.settle(2600);
      expect(app.location, '/rest');
      await app.end();
    });

    testWidgets('the rest never starts while the app is in the background', (tester) async {
      final app = await TestApp.start(tester);
      app.now = app.now.add(const Duration(minutes: 14));
      await app.settle(2600);
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      for (var i = 0; i < 6; i++) {
        app.now = app.now.add(const Duration(minutes: 1));
        await app.settle(2600);
      }
      expect(app.game.restSince, isNull, reason: 'nothing is checked out of sight');
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await app.settle(2600);
      expect(app.location, '/', reason: 'still one minute to play');
      await app.background(const Duration(minutes: 10));
      app.now = app.now.add(const Duration(minutes: 14));
      await app.settle(2600);
      expect(app.location, '/', reason: 'ten minutes away was a rest: a new sitting');
      await app.end();
    });

    testWidgets('closed and opened again within ten minutes, the sitting goes on', (tester) async {
      var app = await TestApp.start(tester);
      app.now = app.now.add(const Duration(minutes: 9));
      await app.settle(2600);
      await app.background(Duration.zero);
      final saved = Game.fromJson(app.store.saved, book);
      final closed = app.now;
      await app.end();
      expect(saved.sitting, isNotNull);

      app = await TestApp.start(tester, game: saved, now: closed.add(const Duration(minutes: 5)));
      app.now = app.now.add(const Duration(minutes: 5));
      await app.settle(2600);
      expect(app.location, '/');
      app.now = app.now.add(const Duration(minutes: 1, seconds: 10));
      await app.settle(2600);
      expect(app.location, '/rest');
      await app.end();

      app = await TestApp.start(tester, game: saved, now: closed.add(const Duration(minutes: 10)));
      app.now = app.now.add(const Duration(minutes: 14));
      await app.settle(2600);
      expect(app.location, '/', reason: 'ten minutes closed: a new sitting');
      await app.end();

      app = await TestApp.start(tester, game: saved, now: closed.subtract(const Duration(hours: 2)));
      app.now = app.now.add(const Duration(minutes: 6, seconds: 10));
      await app.settle(2600);
      expect(app.location, '/rest', reason: 'a clock moved back while closed gives no extra time');
      await app.end();
    });

    testWidgets('the time on the parent gate is not play time', (tester) async {
      final app = await TestApp.start(tester);
      app.now = app.now.add(const Duration(minutes: 10));
      await app.settle(2600);
      await app.tapLabel('家長', ms: 2600);
      expect(find.byType(ParentGatePage), findsOneWidget);
      app.now = app.now.add(const Duration(minutes: 4));
      await app.settle(2600);
      await app.tapLabel(Strings.cancel, ms: 2600);
      app.now = app.now.add(const Duration(minutes: 4));
      await app.settle(2600);
      expect(app.location, '/', reason: '4 minutes at the gate were a grown-up\'s');
      app.now = app.now.add(const Duration(minutes: 2));
      await app.settle(2600);
      expect(app.location, '/rest');
      await app.end();
    });

    testWidgets('家裡找找 is not play time: the child is away looking', (tester) async {
      final app = await TestApp.start(tester);
      app.now = app.now.add(const Duration(minutes: 10));
      await app.settle(2600);
      app.go('/find');
      await app.settle(2600);
      app.now = app.now.add(const Duration(minutes: 8));
      await app.settle(2600);
      expect(app.location, '/find', reason: 'no rest while looking');
      await app.tapLabel(Strings.home, ms: 2600);
      expect(app.location, '/', reason: '10 of 15 minutes played');
      app.now = app.now.add(const Duration(minutes: 4));
      await app.settle(2600);
      expect(app.location, '/');
      app.now = app.now.add(const Duration(minutes: 2));
      await app.settle(2600);
      expect(app.location, '/rest');
      expect(app.game.log(app.now).seconds, lessThan(17 * 60), reason: 'today\'s minutes leave the looking out too');
      await app.end();
    });

    testWidgets('the rest survives closing the app, and a clock moved back does not end it', (tester) async {
      var app = await TestApp.start(tester);
      app.now = app.now.add(const Duration(minutes: 16));
      await app.settle(2600);
      expect(app.location, '/rest');
      final saved = Game.fromJson(app.store.saved, book);
      final rested = app.now;
      await app.end();
      app = await TestApp.start(tester, game: saved, now: rested.add(const Duration(minutes: 30)));
      expect(app.location, '/rest', reason: 'still resting after a restart');
      await app.end();
      app = await TestApp.start(tester, game: saved, now: rested.subtract(const Duration(days: 1)));
      await app.settle(2600);
      expect(app.location, '/rest', reason: 'a clock moved back does not end the rest');
      app.now = app.now.add(const Duration(minutes: 59));
      await app.settle(2600);
      expect(app.location, '/rest');
      app.now = app.now.add(const Duration(minutes: 2));
      await app.settle(2600);
      expect(app.location, '/', reason: 'but it never lasts much more than its hour');
      await app.end();
    });
  });

  group('找到了 in the rest (0.1.2)', () {
    testWidgets('a child back from looking puts the sticker on, and the rest goes on', (tester) async {
      final app = await TestApp.start(tester);
      app.change((g) => g.saw('ㄚ').rest(app.now));
      await app.settle(2600);
      expect(app.location, '/rest');
      final task = app.game.taskFor(book, app.now);
      await app.tapLabel(Strings.found, ms: 1200);
      expect(app.location, '/find');
      expect(app.voice.said.last, Strings.pickSticker, reason: 'straight to the stickers');
      final hint = book.words[book.symbols[task.sym]!.hints.first]!;
      await app.tapLabel(hint.zh, ms: 600);
      expect(app.game.stickers, [hint.id]);
      expect(app.game.task!.found, hint.id);
      await app.settle(3000);
      await app.settle(1200);
      expect(app.location, '/rest', reason: 'back to the rest, not to play');
      expect(find.byKey(const ValueKey('rest-found')), findsNothing, reason: 'found already today');
      app.go('/see');
      await app.settle();
      expect(app.location, '/rest', reason: 'only 家裡找找 is open in the rest');
      await app.end();
    });

    testWidgets('the free version (no 家裡找找) shows no 找到了 in the rest', (tester) async {
      final app = await TestApp.start(tester, game: const Game(driver: Driver.bear, settings: Settings(full: false)));
      app.change((g) => g.rest(app.now));
      await app.settle(2600);
      expect(app.location, '/rest');
      expect(find.byKey(const ValueKey('rest-found')), findsNothing);
      app.go('/find');
      await app.settle();
      expect(app.location, '/rest');
      await app.end();
    });
  });

  group('the back key (0.1.2)', () {
    testWidgets('goes where the screen\'s own back button goes, and never closes the app', (tester) async {
      final app = await TestApp.start(tester);
      Future<void> back(String from, String to) async {
        app.go(from);
        await app.settle(900);
        expect(await tester.binding.handlePopRoute(), isTrue, reason: 'the app stays open on $from');
        await app.settle(900);
        expect(app.location, to, reason: from);
      }

      await back('/', '/');
      for (final m in ['/see', '/listen', '/write', '/rhyme', '/find']) {
        await back(m, '/');
      }
      await back('/driver', '/driver');
      ParentPass.grant();
      await back('/parent', '/');
      app.change((g) => g.rest(app.now));
      await app.settle(2600);
      expect(app.location, '/rest');
      expect(await tester.binding.handlePopRoute(), isTrue);
      await app.settle(900);
      expect(app.location, '/rest');
      await app.end();
    });

    testWidgets('on the parent gate it only closes the gate', (tester) async {
      final app = await TestApp.start(tester);
      await app.tapLabel('家長', ms: 600);
      expect(find.byType(ParentGatePage), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await app.settle(1200);
      expect(find.byType(ParentGatePage), findsNothing);
      expect(app.location, '/');
      await app.end();
    });
  });

  group('parent mode closes by itself (0.1.2)', () {
    testWidgets('going to the background closes parent mode and uses up the pass', (tester) async {
      final app = await TestApp.start(tester);
      ParentPass.grant();
      app.go('/parent');
      await app.settle(700);
      expect(app.location, '/parent');
      await app.background(const Duration(minutes: 1));
      expect(app.location, '/', reason: 'a child opening the app again meets the gate');
      app.go('/parent');
      await app.settle();
      expect(app.location, '/', reason: 'the pass is used up');
      await app.end();
    });

    testWidgets('going to the background closes the gate', (tester) async {
      final app = await TestApp.start(tester);
      await app.tapLabel('家長', ms: 600);
      expect(find.byType(ParentGatePage), findsOneWidget);
      await app.background(const Duration(seconds: 30));
      expect(find.byType(ParentGatePage), findsNothing);
      expect(app.location, '/');
      await app.end();
    });

    testWidgets('five minutes without a touch close the gate and parent mode', (tester) async {
      final app = await TestApp.start(tester);
      await app.tapLabel('家長', ms: 600);
      await tester.pump(const Duration(minutes: 4));
      await tester.tap(find.byKey(const ValueKey('gate-key-1')));
      await tester.pump(const Duration(minutes: 4));
      expect(find.byType(ParentGatePage), findsOneWidget, reason: 'a touch starts the five minutes again');
      await tester.pump(const Duration(minutes: 1, seconds: 5));
      await app.settle(1200);
      expect(find.byType(ParentGatePage), findsNothing);

      ParentPass.grant();
      app.go('/parent');
      await app.settle(700);
      await tester.pump(const Duration(minutes: 4));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await tester.pump(const Duration(minutes: 4));
      expect(app.location, '/parent');
      await tester.pump(const Duration(minutes: 1, seconds: 5));
      await app.settle();
      expect(app.location, '/');
      await app.end();
    });
  });

  group('the parent gate\'s lock (0.1.2)', () {
    testWidgets('grows from one minute to five, and is still there after the app is closed', (tester) async {
      var app = await TestApp.start(tester);
      await app.tapLabel('家長', ms: 600);
      for (var i = 0; i < 3; i++) {
        await app.answerGate(right: false);
      }
      expect(find.text('請等 60 秒再試'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('gate-key-5')));
      await app.settle();
      expect(find.text('請等 60 秒再試'), findsOneWidget, reason: 'the keys do nothing while it is locked');
      app.now = app.now.add(const Duration(minutes: 1));
      await app.settle(1200);
      expect(find.textContaining('加'), findsOneWidget, reason: 'open again after a minute');
      for (var i = 0; i < 3; i++) {
        await app.answerGate(right: false);
      }
      expect(find.text('請等 5 分鐘再試'), findsOneWidget);
      final saved = Game.fromJson(app.store.saved, book);
      final at = app.now;
      await app.end();

      app = await TestApp.start(tester, game: saved, now: at.add(const Duration(minutes: 2)));
      await app.tapLabel('家長', ms: 600);
      expect(find.text('請等 3 分鐘再試'), findsOneWidget, reason: 'closing the app does not open the lock');
      app.now = app.now.add(const Duration(minutes: 3));
      await app.settle(1200);
      await app.answerGate();
      expect(app.location, '/parent');
      expect(app.game.gate.locks, 0, reason: 'a right answer starts over');
      await app.end();
    });

    testWidgets('a clock moved back does not make the lock last for ever', (tester) async {
      final app = await TestApp.start(tester);
      await app.tapLabel('家長', ms: 600);
      for (var i = 0; i < 3; i++) {
        await app.answerGate(right: false);
      }
      app.now = app.now.subtract(const Duration(days: 3));
      await app.settle(1200);
      expect(find.textContaining('請等'), findsOneWidget);
      app.now = app.now.add(const Duration(minutes: 1, seconds: 1));
      await app.settle(1200);
      expect(find.textContaining('請等'), findsNothing);
      await app.end();
    });
  });

  group('the voice (0.1.2)', () {
    late List<String> calls;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (call) async {
        if (call.method == 'awaitSpeakCompletion') await Future<void>.delayed(const Duration(milliseconds: 30));
        final arg = call.arguments;
        calls.add(call.method == 'speak' ? 'speak ${arg is Map ? arg['text'] : arg}' : call.method);
        return 1;
      });
    });

    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('flutter_tts'), null));

    void life(List<AppLifecycleState> states) {
      for (final s in states) {
        TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(s);
      }
    }

    test('the engine is set up once, and the newest of two first lines is said (and nothing stops it)', () async {
      final voice = SystemVoice();
      addTearDown(voice.dispose);
      await Future.wait([voice.say('嘟嘟！我們在台北站'), voice.say('播，爸爸')]);
      expect(calls.where((c) => c == 'awaitSpeakCompletion'), hasLength(1), reason: 'set up once');
      expect(calls.where((c) => c.startsWith('speak')), ['speak 播，爸爸'], reason: '$calls');
      expect(calls.last, 'speak 播，爸爸', reason: 'no late stop() cuts it off');
    });

    test('nothing is said after stop(), even a line asked for during the set-up', () async {
      final voice = SystemVoice();
      addTearDown(voice.dispose);
      final said = voice.say('嘟嘟');
      await voice.stop();
      await said;
      expect(calls.where((c) => c.startsWith('speak')), isEmpty, reason: '$calls');
    });

    test('nothing is said in the background; the newest line waits and is said when the app is back', () async {
      final voice = SystemVoice();
      addTearDown(voice.dispose);
      await voice.say('你好');
      life([AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
      var done = false;
      unawaited(voice.say('舊的').then((_) => done = true));
      final newest = voice.say('新的');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(calls.where((c) => c.startsWith('speak')), ['speak 你好'], reason: 'nothing out of sight');
      expect(done, isTrue, reason: 'the older line gives way to the newer one');
      life([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
      await newest;
      expect(calls.where((c) => c.startsWith('speak')), ['speak 你好', 'speak 新的']);
    });
  });
}
