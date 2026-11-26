import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/game.dart';
import '../../core/providers.dart';

/// A question a grown-up answers easily but a 4 to 6 year old cannot read:
/// the numbers are written out in Chinese characters (as in the sibling apps).
class ParentGateChallenge {
  ParentGateChallenge(this.a, this.b);

  factory ParentGateChallenge.random([math.Random? random]) {
    final r = random ?? math.Random();
    return ParentGateChallenge(3 + r.nextInt(7), 3 + r.nextInt(7));
  }

  final int a;
  final int b;

  static const _digits = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];

  String get question => Strings.gateQuestion(_digits[a], _digits[b]);

  int get answer => a + b;

  bool check(String typed) => int.tryParse(typed.trim()) == answer;
}

/// Completes with true only for a right answer.
Future<bool> showParentGate(BuildContext context) async {
  final ok = await Navigator.of(context).push<bool>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ParentGatePage()),
  );
  if (ok ?? false) ParentPass.grant();
  return ok ?? false;
}

/// Parent mode opens only right after the gate was answered: the router
/// takes the pass, so nothing else (a link from another app) can open it.
abstract final class ParentPass {
  static var _open = false;

  static void grant() => _open = true;

  /// Whether parent mode may open now (once per right answer).
  static bool take() {
    final open = _open;
    _open = false;
    return open;
  }
}

/// Full screen, so a child cannot tap past it. Three wrong answers in a row
/// lock it for a minute, then five, then fifteen ([GateLock], kept in the
/// save file). It closes by itself when the app goes to the background or
/// after five minutes without a touch.
class ParentGatePage extends ConsumerStatefulWidget {
  const ParentGatePage({super.key, this.random});

  final math.Random? random;

  static const idle = Duration(minutes: 5);

  static var _showing = 0;

  /// Whether a gate is on screen (its time is a grown-up's, not play time).
  static bool get showing => _showing > 0;

  @override
  ConsumerState<ParentGatePage> createState() => _ParentGatePageState();
}

class _ParentGatePageState extends ConsumerState<ParentGatePage> {
  late var _challenge = ParentGateChallenge.random(widget.random);
  var _typed = '';
  var _wrong = false;
  var _closed = false;

  /// Whether the last build showed the lock (it is built again once more
  /// when the lock is over).
  var _shownLocked = false;
  Timer? _tick, _idle;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    ParentGatePage._showing++;
    _life = AppLifecycleListener(onHide: () => _close(false));
    _touched();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _settle();
      if (_locked || _shownLocked) setState(() {});
    });
  }

  @override
  void dispose() {
    ParentGatePage._showing--;
    _tick?.cancel();
    _idle?.cancel();
    _life.dispose();
    super.dispose();
  }

  DateTime get _now => ref.read(clockProvider)();

  GameNotifier get _game => ref.read(gameProvider.notifier);

  /// A clock moved back to before the lock began: the lock counts from now.
  void _settle() {
    final g = ref.read(gameProvider).gate, now = _now;
    final at = g.at(now);
    if (!identical(at, g)) _game.change((x) => x.copyWith(gate: at));
  }

  Duration get _left => ref.read(gameProvider).gate.left(_now);

  bool get _locked => _left > Duration.zero;

  void _touched() {
    _idle?.cancel();
    _idle = Timer(ParentGatePage.idle, () => _close(false));
  }

  void _close(bool ok) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(ok);
  }

  void _key(String k) {
    _settle();
    if (_locked) return;
    setState(() {
      _wrong = false;
      if (k == '⌫') {
        if (_typed.isNotEmpty) _typed = _typed.substring(0, _typed.length - 1);
        return;
      }
      if (_typed.length >= 2) return;
      _typed += k;
    });
    if (_typed.length < '${_challenge.answer}'.length) return;
    if (_challenge.check(_typed)) {
      _game.change((g) => g.copyWith(gate: const GateLock()));
      _close(true);
      return;
    }
    final now = _now;
    _game.change((g) => g.copyWith(gate: g.gate.wrong(now)));
    setState(() {
      _wrong = true;
      _typed = '';
      _challenge = ParentGateChallenge.random(widget.random);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gameProvider.select((g) => g.gate));
    final left = _left;
    final locked = _shownLocked = left > Duration.zero;
    final need = '${_challenge.answer}'.length;
    Widget box(int i) => Container(
          width: 60,
          height: 70,
          margin: const EdgeInsets.only(right: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: i < _typed.length ? Toy.green : const Color(0xFFE2DDEB), width: 2.5)),
          child: Text(i < _typed.length ? _typed[i] : '', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
        );
    Widget key(String k) => Semantics(
          key: ValueKey('gate-key-$k'),
          container: true,
          button: true,
          label: k == '⌫' ? Strings.backspace : k,
          excludeSemantics: true,
          child: Pressable(
            onTap: locked ? null : () => _key(k),
            child: Container(
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE2DDEB))),
              child: k == '⌫' ? const Icon(Icons.backspace_outlined, color: Toy.inkSoft) : Text(k, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            ),
          ),
        );
    return Listener(
      onPointerDown: (_) => _touched(),
      child: Scaffold(
        backgroundColor: Toy.parentBg,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ListView(padding: const EdgeInsets.all(20), children: [
                Row(children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      decoration: toyBox(Colors.white, radius: 22),
                      child: const Text(Strings.callParent, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  RoundButton(label: Strings.cancel, icon: Icons.close_rounded, onTap: () => _close(false)),
                ]),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Row(children: [
                      Icon(Icons.lock_outline_rounded, size: 18, color: Toy.inkSoft),
                      SizedBox(width: 8),
                      Text(Strings.parentGateTitle, style: TextStyle(fontSize: 15, color: Toy.inkSoft)),
                    ]),
                    const SizedBox(height: 10),
                    Text(locked ? Strings.gateWait(left) : _challenge.question, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 18),
                    if (!locked) Row(children: [for (var i = 0; i < need; i++) box(i)]),
                    const SizedBox(height: 14),
                    Text(_wrong ? Strings.wrongAnswer : Strings.gateRules, style: TextStyle(fontSize: 14, color: _wrong ? const Color(0xFFD9655A) : Toy.inkSoft)),
                  ]),
                ),
                const SizedBox(height: 22),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.7,
                  children: [
                    for (final k in ['1', '2', '3', '4', '5', '6', '7', '8', '9']) key(k),
                    const SizedBox.shrink(),
                    key('0'),
                    key('⌫'),
                  ],
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
