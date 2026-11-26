import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/game.dart';
import '../core/providers.dart';
import '../features/driver/driver_screen.dart';
import '../features/find/find_screen.dart';
import '../features/home/home_screen.dart';
import '../features/listen/listen_screen.dart';
import '../features/parent/parent_gate.dart';
import '../features/parent/parent_screen.dart';
import '../features/rest/rest_screen.dart';
import '../features/rhyme/rhyme_screen.dart';
import '../features/see/see_screen.dart';
import '../features/write/write_screen.dart';
import 'strings.dart';
import 'theme.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final resting = ref.read(gameProvider).resting(ref.read(clockProvider)());
  final router = GoRouter(
    initialLocation: resting ? '/rest' : '/',
    // Always start here, whatever page another app asks the phone to open.
    overridePlatformDefaultLocation: true,
    redirect: (_, state) {
      final at = state.matchedLocation;
      if (at == '/parent') return ParentPass.take() ? null : '/';
      if (at == '/rest') return null;
      final g = ref.read(gameProvider);
      if (g.driver == null && at != '/driver') return '/driver';
      final module = {'/see': Module.see, '/listen': Module.listen, '/write': Module.write, '/rhyme': Module.rhyme, '/find': Module.find}[at];
      if (module != null && !g.settings.open(module)) return '/';
      // Resting: only the rest, and 家裡找找 (the rest sends the child off
      // to look for things at home, and 找到了 still gives the sticker).
      if (!awayPath(at) && g.resting(ref.read(clockProvider)())) return '/rest';
      if (at == '/write') {
        final sym = state.uri.queryParameters['sym'];
        if (sym != null && !ref.read(bookProvider).symbols.containsKey(sym)) return '/write';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/driver', builder: (_, _) => const DriverScreen()),
      GoRoute(path: '/see', builder: (_, _) => const SeeScreen()),
      GoRoute(path: '/listen', builder: (_, _) => const ListenScreen()),
      GoRoute(path: '/write', builder: (_, s) => WriteScreen(key: ValueKey(s.uri.toString()), sym: s.uri.queryParameters['sym'])),
      GoRoute(path: '/rhyme', builder: (_, _) => const RhymeScreen()),
      GoRoute(path: '/find', builder: (_, s) => FindScreen(found: s.uri.queryParameters['found'] == '1')),
      GoRoute(path: '/rest', builder: (_, _) => const RestScreen()),
      GoRoute(path: '/parent', builder: (_, _) => const ParentScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class TrainApp extends ConsumerWidget {
  const TrainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(gameProvider.select((g) => g.settings));
    ref.read(soundsProvider)
      ..music = settings.music
      ..effects = settings.sounds;
    return MaterialApp.router(
      title: Strings.appName,
      debugShowCheckedModeBanner: false,
      theme: ToyTheme.light(),
      locale: const Locale('zh', 'TW'),
      supportedLocales: const [Locale('zh', 'TW')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
      builder: (_, child) => RestGuard(child: child ?? const SizedBox()),
    );
  }
}

/// Pages that are a grown-up's, not the child's: parent mode. Their time is
/// not play time; they close when the app goes to the background.
bool grownUpPath(String path) => path.startsWith('/parent');

/// 家裡找找 sends the child away from the screen to look for things at
/// home: its time is not play time either (and it stays open in the rest).
bool awayPath(String path) => path == '/find';

/// Keeps the parent's play time (docs/design.md 「每次玩多久」): when the
/// sitting has gone on for the minutes they set, the train pulls into the
/// station and the child is sent to find things at home; an hour later (or
/// when a parent says so) play can go on. It also counts today's minutes
/// for parent mode.
/// - The parent gate and parent mode are never stopped, and their time is
///   not play time; nor is 家裡找找's (the child is away looking).
/// - The app in the background is not play time either, and nothing is
///   checked then (a rest never starts out of sight). Away for ten minutes
///   or more counts as a rest: a new sitting.
/// - The sitting is saved ([Sitting]): closed and opened again within ten
///   minutes, it goes on where it was.
/// - A phone clock moved back gives no extra time and does not end a rest.
/// - Going to the background in parent mode goes back to the station, so a
///   child opening the app again meets the parent gate.
class RestGuard extends ConsumerStatefulWidget {
  const RestGuard({super.key, required this.child});

  final Widget child;

  static const check = Duration(seconds: 2);
  static const awayIsRest = Sitting.awayIsRest;

  /// The sitting and today's minutes are saved this often while playing
  /// (and when the app goes to the background).
  static const saveEvery = Duration(seconds: 30);

  @override
  ConsumerState<RestGuard> createState() => _RestGuardState();
}

class _RestGuardState extends ConsumerState<RestGuard> {
  Timer? _timer;
  AppLifecycleListener? _life;

  /// When the app went out of sight (null: in sight).
  DateTime? _away;

  /// When time that is not play began (the gate, parent mode, 家裡找找):
  /// given back to the sitting when it ends.
  DateTime? _parentSince;

  /// Seconds played today, not saved yet.
  var _unsaved = 0;

  /// The phone's clock when last looked at (to see it moved back), and when
  /// the sitting was last saved.
  DateTime? _lastNow, _savedAt;

  SessionStart get _session => ref.read(sessionStartProvider.notifier);

  GoRouter get _router => ref.read(routerProvider);

  String get _path => _router.state.matchedLocation;

  /// A grown-up is on: the gate, parent mode.
  bool get _grownUp => ParentGatePage.showing || grownUpPath(_path);

  @override
  void initState() {
    super.initState();
    ref.read(sessionStartProvider);
    _lastNow = ref.read(clockProvider)();
    _timer = Timer.periodic(RestGuard.check, (_) => _check());
    _life = AppLifecycleListener(onHide: _hide, onShow: _show);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _life?.dispose();
    super.dispose();
  }

  /// Now. If the phone's clock was moved back since the last look (by hand,
  /// or set by the network), every time kept here moves back with it: the
  /// child's minutes stay as they were and a rest still lasts its hour.
  DateTime _now() {
    final now = ref.read(clockProvider)();
    final last = _lastNow;
    _lastNow = now;
    if (last != null && now.isBefore(last)) {
      final back = now.difference(last);
      _session.shift(back);
      _away = _away?.add(back);
      _parentSince = _parentSince?.add(back);
      _savedAt = _savedAt?.add(back);
      final rest = ref.read(gameProvider).restSince;
      if (rest != null) ref.read(gameProvider.notifier).change((g) => g.copyWith(restSince: rest.add(back)));
    }
    return now;
  }

  void _hide() {
    if (!mounted) return;
    final now = _now();
    _giveBack(now);
    _away = now;
    // A grown-up's page closes (the gate closes itself): a child opening the
    // app again meets the gate.
    ParentPass.take();
    if (grownUpPath(_path)) _router.go('/');
    _saveToday();
    if (ref.read(gameProvider).restSince == null) _saveSitting(now);
  }

  void _show() {
    if (!mounted) return;
    final now = _now();
    final away = _away;
    _away = null;
    if (away != null) {
      final d = now.difference(away);
      if (d >= RestGuard.awayIsRest) {
        _session.restart();
      } else {
        // A few minutes in the background are not play time.
        _session.pause(d);
      }
    }
    _check();
  }

  /// A grown-up's time is over: the sitting starts that much later.
  void _giveBack(DateTime now) {
    final since = _parentSince;
    if (since == null) return;
    _parentSince = null;
    _session.pause(now.difference(since));
  }

  void _saveToday() {
    if (_unsaved <= 0) return;
    final s = _unsaved;
    _unsaved = 0;
    ref.read(gameProvider.notifier).change((g) => g.played(ref.read(clockProvider)(), s));
  }

  void _saveSitting(DateTime now) {
    _savedAt = now;
    final used = now.difference(ref.read(sessionStartProvider));
    ref.read(gameProvider.notifier).change((g) => g.copyWith(sitting: Sitting(used.isNegative ? Duration.zero : used, now)));
  }

  void _check() {
    if (!mounted) return;
    final now = _now();
    // Nothing while the app is out of sight (its timer can go on in the
    // background): that time is given back when it comes back.
    if (_away != null) return;
    final path = _path;
    if (!_grownUp && path != '/rest' && path != '/driver' && !awayPath(path)) {
      _unsaved += RestGuard.check.inSeconds;
      if (_unsaved >= RestGuard.saveEvery.inSeconds) _saveToday();
    }
    if (_grownUp || awayPath(path)) {
      _parentSince ??= now;
      return;
    }
    _giveBack(now);
    final g = ref.read(gameProvider);
    final rest = g.restSince;
    if (rest != null) {
      // Saved before a clock was moved back (the app closed meanwhile): the
      // hour starts again from now.
      if (now.isBefore(rest)) ref.read(gameProvider.notifier).change((g) => g.copyWith(restSince: now));
      if (ref.read(gameProvider).resting(now)) {
        if (path != '/rest') _router.go('/rest');
        return;
      }
      ref.read(gameProvider.notifier).change((g) => g.playOn());
      _session.restart();
      if (path == '/rest') _router.go('/');
      return;
    }
    if (path == '/rest') return;
    if (now.difference(ref.read(sessionStartProvider)) >= Duration(minutes: g.settings.minutes)) {
      _saveToday();
      ref.read(gameProvider.notifier).change((g) => g.rest(now));
      _router.go('/rest');
      return;
    }
    final saved = _savedAt;
    if (saved == null || now.difference(saved) >= RestGuard.saveEvery) _saveSitting(now);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
