import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// The phone's Mandarin voice cannot read a symbol on its own (Android reads
/// 「ㄅ」 badly or not at all), so every symbol is read as the character a
/// teacher says it with (docs/design.md 「語音」): ㄅ is 播. The voice is
/// never sent a symbol: [speakable] swaps them all before anything is said.
/// ㄥ has no common character of its own; 鞥 is the first one to try on a
/// real phone (parent mode's 語音試聽 plays every one of these).
const homophones = {
  'ㄅ': '播', 'ㄆ': '坡', 'ㄇ': '摸', 'ㄈ': '佛', 'ㄉ': '得', 'ㄊ': '特', 'ㄋ': '訥', 'ㄌ': '勒', 'ㄍ': '哥', 'ㄎ': '科', 'ㄏ': '喝',
  'ㄐ': '基', 'ㄑ': '欺', 'ㄒ': '希', 'ㄓ': '知', 'ㄔ': '吃', 'ㄕ': '詩', 'ㄖ': '日', 'ㄗ': '資', 'ㄘ': '雌', 'ㄙ': '思',
  'ㄚ': '啊', 'ㄛ': '喔', 'ㄜ': '婀', 'ㄝ': '耶', 'ㄞ': '哀', 'ㄟ': '欸', 'ㄠ': '凹', 'ㄡ': '歐', 'ㄢ': '安', 'ㄣ': '恩', 'ㄤ': '骯',
  'ㄥ': '鞥', 'ㄦ': '兒', 'ㄧ': '衣', 'ㄨ': '烏', 'ㄩ': '迂',
};

/// [text] as the voice should get it: every symbol replaced by its
/// character, tone marks dropped.
String speakable(String text) {
  final out = StringBuffer();
  for (final c in text.split('')) {
    if ('ˊˇˋ˙'.contains(c)) continue;
    out.write(homophones[c] ?? c);
  }
  return out.toString();
}

/// Whether [text] still has a symbol in it (the voice must never get one).
bool hasZhuyin(String text) => text.split('').any((c) => homophones.containsKey(c) || 'ˊˇˋ˙'.contains(c));

/// Reads things out for children who cannot read yet, in Taiwanese Mandarin.
abstract interface class Voice {
  /// Says [zh] (already [speakable]); [slow] for a slower voice. Completes
  /// when it has been said, or was stopped. Only the newest line is said,
  /// never after [stop], and never while the app is in the background.
  Future<void> say(String zh, {bool slow = false});
  Future<void> stop();
}

class SystemVoice implements Voice {
  SystemVoice() {
    _life = AppLifecycleListener(onHide: _hide, onShow: _show);
  }

  late final AppLifecycleListener _life;
  FlutterTts? _tts;
  Future<FlutterTts>? _setUp;
  double? _rate;

  /// Counts the lines asked for (and the stops): only the newest is said.
  var _turn = 0;

  /// Not null while the app is in the background: lines wait for it, and a
  /// line cut off by the app going away is said again when it is back.
  Completer<void>? _back;

  /// The engine, set up once. Every line waits for the whole set-up, so a
  /// line asked for while the first one (the station's hello) is still
  /// setting up is not said in the wrong language and then cut off by the
  /// first one's late stop(): the newer line is the one that is said.
  Future<FlutterTts> _engine() => _setUp ??= () async {
        final tts = _tts = FlutterTts();
        await tts.awaitSpeakCompletion(true);
        await tts.setLanguage('zh-TW');
        await tts.setPitch(1.15);
        return tts;
      }();

  void _hide() {
    _back ??= Completer<void>();
    unawaited(_quiet());
  }

  /// Stops the engine's line (not the turns: the line is said again later).
  Future<void> _quiet() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  void _show() {
    final back = _back;
    _back = null;
    back?.complete();
  }

  /// A newer line (or a stop) while in the background: the lines waiting
  /// wake up and give way to it.
  void _wake() {
    final back = _back;
    if (back == null) return;
    _back = Completer<void>();
    back.complete();
  }

  @override
  Future<void> say(String zh, {bool slow = false}) async {
    final turn = ++_turn;
    _wake();
    try {
      final tts = await _engine();
      while (true) {
        if (turn != _turn || zh.isEmpty) return;
        // Nothing is said in the background: the newest line waits.
        final back = _back;
        if (back != null) {
          await back.future;
          continue;
        }
        await tts.stop();
        final rate = slow ? 0.32 : 0.45;
        if (rate != _rate) {
          _rate = rate;
          await tts.setSpeechRate(rate);
        }
        // A newer line, or a screen that was left, while this one waited.
        if (turn != _turn) return;
        if (_back != null) continue;
        await tts.speak(speakable(zh));
        // Cut off by the app going to the background: again when it is back.
        if (_back == null || turn != _turn) return;
      }
    } catch (_) {
      // No speech engine (tests, or a phone without one): the pictures and
      // the words on screen are enough.
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    _wake();
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  void dispose() => _life.dispose();
}

class SilentVoice implements Voice {
  const SilentVoice();

  @override
  Future<void> say(String zh, {bool slow = false}) async {}

  @override
  Future<void> stop() async {}
}

/// Remembers what was said, and how often it was stopped (tests).
class RecordingVoice implements Voice {
  final said = <String>[];
  var stops = 0;

  @override
  Future<void> say(String zh, {bool slow = false}) async => said.add(zh);

  @override
  Future<void> stop() async => stops++;
}
