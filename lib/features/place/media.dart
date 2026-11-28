/// One playing source per place sheet (PlaceTourSection.tsx pauseAudios /
/// stopSpeech): starting an Odii MP3 stops device speech and other MP3s,
/// starting 읽어 주기 pauses the players, and closing the sheet (or changing
/// the place) stops audio, speech and video.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';

/// 긴 글은 문장 단위로 나눠 읽는다 — /[^.!?。！？\n]+[.!?。！？]?/g, trimmed,
/// empty parts dropped (the whole text when nothing matches).
List<String> splitSentences(String text) {
  final parts = RegExp(r'[^.!?。！？\n]+[.!?。！？]?')
      .allMatches(text)
      .map((m) => m.group(0)!.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (parts.isNotEmpty) return parts;
  final whole = text.trim();
  return whole.isEmpty ? const [] : [whole];
}

/// Device speech (flutter_tts), swappable in tests.
abstract class SpeechEngine {
  /// Whether the device can speak [lang] (BCP-47, 'ko-KR') — the web's
  /// canSpeak, per language.
  Future<bool> available(String lang);

  /// Speaks [parts] one utterance per sentence; completes when done or
  /// stopped.
  Future<void> speak(List<String> parts, String lang);
  Future<void> stop();
}

class FlutterSpeechEngine implements SpeechEngine {
  FlutterTts? _tts;
  int _run = 0;
  final _available = <String, Future<bool>>{};

  FlutterTts get _engine => _tts ??= FlutterTts();

  @override
  Future<bool> available(String lang) => _available[lang] ??= () async {
    try {
      final r = await _engine.isLanguageAvailable(lang);
      return r == true || r == 1;
    } catch (_) {
      return false;
    }
  }();

  @override
  Future<void> speak(List<String> parts, String lang) async {
    final run = ++_run;
    try {
      await _engine.stop();
      await _engine.setLanguage(lang);
      await _engine.awaitSpeakCompletion(true);
      for (final p in parts) {
        if (run != _run) return;
        await _engine.speak(p);
      }
    } catch (_) {
      // onerror → onEnd, like the web.
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    try {
      await _tts?.stop();
    } catch (_) {}
  }
}

/// One MP3 player (just_audio), swappable in tests.
abstract class AudioEngine {
  Stream<bool> get playingStream;
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;
  Future<void> play(String url);
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> dispose();
}

class JustAudioEngine implements AudioEngine {
  final AudioPlayer _p = AudioPlayer();
  String? _url;

  @override
  Stream<bool> get playingStream => _p.playingStream;
  @override
  Stream<Duration> get positionStream => _p.positionStream;
  @override
  Stream<Duration?> get durationStream => _p.durationStream;

  @override
  Future<void> play(String url) async {
    if (_url != url) {
      _url = url;
      await _p.setUrl(url);
    }
    unawaited(_p.play());
  }

  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration to) => _p.seek(to);
  @override
  Future<void> dispose() => _p.dispose();
}

/// What is playing in one sheet.
class PlaceMedia extends ChangeNotifier {
  PlaceMedia({SpeechEngine? speech, AudioEngine Function()? audio})
    : _speech = speech ?? speechFactory(),
      _audioFactory = audio ?? audioFactory;

  /// Test seams.
  static SpeechEngine Function() speechFactory = FlutterSpeechEngine.new;
  static AudioEngine Function() audioFactory = JustAudioEngine.new;

  final SpeechEngine _speech;
  final AudioEngine Function() _audioFactory;
  final _players = <int, AudioEngine>{};
  final _videos = <Object, VoidCallback>{};
  bool _disposed = false;

  SpeechEngine get speech => _speech;

  /// Index of the audio item being read aloud (TourMore reading).
  int? reading;

  /// The MP3 player of item [i] (created on first use).
  AudioEngine player(int i) => _players[i] ??= _audioFactory();
  bool hasPlayer(int i) => _players.containsKey(i);

  /// Starts item [i]'s MP3: speech stops, other MP3s pause.
  Future<void> playAudio(int i, String url) async {
    await stopSpeech();
    await _pausePlayers(except: i);
    _pauseVideos();
    await player(i).play(url);
  }

  Future<void> pauseAudio(int i) async => _players[i]?.pause();

  /// 읽어 주기 [i]: a second tap stops; players pause first.
  Future<void> toggleRead(int i, String text, String lang) async {
    if (reading == i) {
      await stopSpeech();
      return;
    }
    await _pausePlayers();
    _pauseVideos();
    reading = i;
    _notify();
    await _speech.speak(splitSentences(text), lang);
    if (reading == i) {
      reading = null;
      _notify();
    }
  }

  Future<void> stopSpeech() async {
    final was = reading != null;
    reading = null;
    await _speech.stop();
    if (was) _notify();
  }

  Future<void> _pausePlayers({int? except}) async {
    for (final e in _players.entries) {
      if (e.key != except) await e.value.pause();
    }
  }

  /// A video registers how to stop itself.
  void registerVideo(Object owner, VoidCallback stop) => _videos[owner] = stop;
  void unregisterVideo(Object owner) => _videos.remove(owner);

  /// Starting a video stops the speech and MP3s.
  Future<void> videoStarted(Object owner) async {
    await stopSpeech();
    await _pausePlayers();
    for (final e in _videos.entries) {
      if (e.key != owner) e.value();
    }
  }

  void _pauseVideos() {
    for (final stop in [..._videos.values]) {
      stop();
    }
  }

  /// Sheet closed / place changed — everything stops.
  Future<void> stopAll() async {
    reading = null;
    await _speech.stop();
    for (final p in _players.values) {
      await p.pause();
    }
    _pauseVideos();
  }

  /// Pause (started synchronously by the caller), then release.
  static Future<void> _release(AudioEngine p) async {
    try {
      await p.pause();
    } finally {
      await p.dispose();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    reading = null;
    // Synchronously, before anything is cleared (stopAll would resume after
    // its first await over already-emptied maps).
    _pauseVideos();
    unawaited(_speech.stop());
    final players = [..._players.values];
    _players.clear();
    _videos.clear();
    for (final p in players) {
      unawaited(_release(p));
    }
    super.dispose();
  }
}
