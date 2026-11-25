import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_client.dart';
import '../models/json.dart';
import 'locales.dart';

/// Machine-translation engine state (client/i18n/engine.ts MtState).
enum MtState { idle, checking, ready, busy, off, error }

/// GET /api/translate/status (the fields the client uses).
class TranslateStatus {
  const TranslateStatus({
    required this.configured,
    this.engine,
    this.cacheTag,
    this.note = '',
    this.raw = const {},
  });
  factory TranslateStatus.fromJson(JsonMap m) => TranslateStatus(
    configured: m['configured'] == true,
    engine: asStringOrNull(m['engine']),
    cacheTag: asStringOrNull(m['cacheTag']),
    note: asString(m['note']),
    raw: m,
  );
  final bool configured;

  /// 'google' | 'gemini' | 'openai'.
  final String? engine;

  /// Server cache tag (engine + model). A change wipes the device caches.
  final String? cacheTag;
  final String note;
  final JsonMap raw;

  TranslateStatus copyWith({bool? configured}) => TranslateStatus(
    configured: configured ?? this.configured,
    engine: engine,
    cacheTag: cacheTag,
    note: note,
    raw: raw,
  );
}

/// Snapshot for the language menu (engine.ts MtInfo).
@immutable
class MtInfo {
  const MtInfo({
    required this.on,
    required this.state,
    required this.configured,
    required this.engine,
    required this.pending,
    required this.cached,
    required this.note,
  });
  final bool on;
  final MtState state;

  /// Null until the status is known.
  final bool? configured;
  final String? engine;

  /// Queued + in-flight texts.
  final int pending;

  /// Translations held in memory (all targets).
  final int cached;
  final String note;
}

/// Client side of the automatic translation engine (client/i18n/engine.ts).
///
/// Korean strings missing from the dictionaries are collected while the UI
/// draws ([lookup] only reads the cache and enqueues), sent 200 ms later to
/// POST /api/translate in batches of at most 200 texts, and the results are
/// kept in memory and in prefs `oreum-mt-<target>` ({v:1, items}, at most 3000
/// per target). The server cache tag lives in `oreum-mt-tag` (default
/// 'google'); when the status reports another tag every device cache is
/// dropped. `oreum-mt` = 'off' stops new requests (cached results still show).
/// The engines themselves (Google Cloud Translation / Gemini / OpenAI) are
/// paid and stay on the server.
class MtEngine extends ChangeNotifier {
  MtEngine(
    this._api, {
    SharedPreferences? prefs,
    this.debounce = const Duration(milliseconds: 200),
    this.saveDelay = const Duration(seconds: 1),
    this.retryAfter = const Duration(seconds: 30),
    DateTime Function()? clock,
  }) : _prefs = prefs,
       _now = clock ?? DateTime.now;

  static const prefKey = 'oreum-mt';
  static const tagKey = 'oreum-mt-tag';
  static String cacheKey(AppLocale l) => 'oreum-mt-${l.code}';

  /// Entries kept per target.
  static const maxCache = 3000;

  /// Same as the server's LIMITS.texts.
  static const batch = 200;
  static const maxLength = 500;

  final ApiClient _api;
  final SharedPreferences? _prefs;
  final DateTime Function() _now;
  final Duration debounce;
  final Duration saveDelay;
  final Duration retryAfter;

  final _memo = {for (final l in mtTargets) l: <String, String>{}};
  final _loaded = <AppLocale>{};
  final _pending = {for (final l in mtTargets) l: <String>{}};
  final _queue = {for (final l in mtTargets) l: <String>{}};
  final _failedAt = {for (final l in mtTargets) l: <String, DateTime>{}};

  MtState _state = MtState.idle;
  TranslateStatus? _server;
  String _lastNote = '';
  int _version = 0;
  Timer? _timer;
  Timer? _saveTimer;
  Future<bool>? _statusFuture;
  bool _disposed = false;

  /// Bumped on every state change / arrival — t() listeners redraw.
  int get version => _version;
  MtState get state => _state;
  TranslateStatus? get server => _server;

  void _emit() {
    _version++;
    if (!_disposed) notifyListeners();
  }

  // ── user switch ─────────────────────────────────────────────
  bool get pref {
    try {
      return _prefs?.getString(prefKey) != 'off';
    } catch (_) {
      return true;
    }
  }

  void setPref(bool on) {
    try {
      _prefs?.setString(prefKey, on ? 'on' : 'off');
    } catch (_) {}
    if (!on) {
      for (final l in mtTargets) {
        _queue[l]!.clear();
      }
    } else if (_state == MtState.off && _server?.configured != false) {
      _state = MtState.idle;
    }
    _emit();
  }

  // ── cache ───────────────────────────────────────────────────
  void _load(AppLocale l) {
    if (!_loaded.add(l)) return;
    try {
      final s = _prefs?.getString(cacheKey(l));
      if (s == null) return;
      final raw = jsonDecode(s);
      // Shape v1; which engine wrote it is tracked by the tag key.
      if (raw is Map && raw['v'] == 1 && raw['items'] is Map) {
        for (final e in (raw['items'] as Map).entries) {
          if (e.key is String && e.value is String) {
            _memo[l]![e.key as String] = e.value as String;
          }
        }
      }
    } catch (_) {
      // A broken cache is dropped.
    }
  }

  void _scheduleSave() {
    if (_saveTimer != null) return;
    _saveTimer = Timer(saveDelay, saveNow);
  }

  /// Writes every non-empty target cache (oldest entries dropped past 3000).
  @visibleForTesting
  void saveNow() {
    _saveTimer?.cancel();
    _saveTimer = null;
    for (final l in mtTargets) {
      final m = _memo[l]!;
      if (m.isEmpty) continue;
      while (m.length > maxCache) {
        m.remove(m.keys.first);
      }
      try {
        _prefs?.setString(cacheKey(l), jsonEncode({'v': 1, 'items': m}));
      } catch (_) {}
    }
  }

  static final _placeholder = RegExp(r'\{[A-Za-z0-9_]+\}');
  static final _letter = RegExp(r'\p{L}', unicode: true);

  /// Worth translating: has a letter once `{vars}` are removed, ≤500 chars.
  static bool translatable(String s) =>
      s.isNotEmpty &&
      s.length <= maxLength &&
      _letter.hasMatch(s.replaceAll(_placeholder, ''));

  // ── lookup (called by t() on every draw) ────────────────────
  /// The cached translation, or null after enqueueing [key].
  String? lookup(AppLocale l, String key) {
    if (!l.hasDictionary) return null;
    _load(l);
    final hit = _memo[l]![key];
    if (hit != null) return hit;
    if (_state == MtState.off || !pref || !translatable(key)) return null;
    if (_pending[l]!.contains(key) || _queue[l]!.contains(key)) return null;
    final f = _failedAt[l]![key];
    if (f != null && _now().difference(f) < retryAfter) return null;
    _queue[l]!.add(key);
    _timer ??= Timer(debounce, () => unawaited(_flush()));
    return null;
  }

  /// Cached translation without enqueueing anything.
  String? cached(AppLocale l, String key) {
    if (!l.hasDictionary) return null;
    _load(l);
    return _memo[l]![key];
  }

  void _syncTag(String tag) {
    var prev = 'google';
    try {
      prev = _prefs?.getString(tagKey) ?? 'google';
      if (prev.isEmpty) prev = 'google';
    } catch (_) {}
    if (prev == tag) return;
    for (final l in mtTargets) {
      _memo[l]!.clear();
      _failedAt[l]!.clear();
      try {
        _prefs?.remove(cacheKey(l));
      } catch (_) {}
    }
    try {
      _prefs?.setString(tagKey, tag);
    } catch (_) {}
  }

  // ── server status (once) ────────────────────────────────────
  Future<bool> ensureServer() {
    final s = _server;
    if (s != null) return Future.value(s.configured);
    return _statusFuture ??= () async {
      _state = MtState.checking;
      _emit();
      try {
        final data = await _api.get('/translate/status', auth: ApiAuth.none);
        if (data is! Map) throw ApiException('status 실패');
        final status = TranslateStatus.fromJson(asMap(data));
        _server = status;
        final tag = status.cacheTag;
        if (tag != null && tag.isNotEmpty) _syncTag(tag);
        _state = status.configured ? MtState.ready : MtState.off;
        _lastNote = status.note;
        return status.configured;
      } catch (e) {
        _state = MtState.error;
        _lastNote = '$e';
        _statusFuture = null;
        return false;
      } finally {
        _emit();
      }
    }();
  }

  /// Check the server early (the language menu opening).
  void probe() => unawaited(ensureServer());

  // ── sending ─────────────────────────────────────────────────
  Future<void> _flush() async {
    _timer = null;
    if (!await ensureServer()) {
      for (final l in mtTargets) {
        _queue[l]!.clear();
      }
      return;
    }
    final jobs = <Future<void>>[];
    for (final l in mtTargets) {
      final q = _queue[l]!;
      while (q.isNotEmpty) {
        final texts = q.take(batch).toList();
        for (final k in texts) {
          q.remove(k);
          _pending[l]!.add(k);
        }
        jobs.add(_send(l, texts));
      }
    }
    if (jobs.isEmpty) return;
    _state = MtState.busy;
    _emit();
    await Future.wait(jobs);
    _state = (_server?.configured ?? false) ? MtState.ready : MtState.off;
    _emit();
  }

  Future<void> _send(AppLocale l, List<String> texts) async {
    try {
      final data = await _api.post('/translate', {
        'texts': texts,
        'target': l.code,
        'source': 'ko',
      }, auth: ApiAuth.none);
      if (data is! Map) throw ApiException(ApiClient.fallbackMessage);
      final items = asMap(data['items']);
      for (final e in items.entries) {
        final v = e.value;
        if (v is String && v.isNotEmpty) _memo[l]![e.key] = v;
      }
      final now = _now();
      for (final k in asList(data['missing'])) {
        if (k is String) _failedAt[l]![k] = now;
      }
      final note = asString(data['note']);
      if (note.isNotEmpty) _lastNote = note;
      if (data['disabled'] == true) {
        _state = MtState.off;
        _server = _server?.copyWith(configured: false);
      }
      _scheduleSave();
    } catch (e) {
      final now = _now();
      for (final k in texts) {
        _failedAt[l]![k] = now;
      }
      _lastNote = '$e';
      _state = MtState.error;
    } finally {
      _pending[l]!.removeAll(texts);
    }
  }

  MtInfo get info => MtInfo(
    on: pref,
    state: _state,
    configured: _server?.configured,
    engine: _server?.engine,
    pending:
        _pending.values.fold(0, (n, s) => n + s.length) +
        _queue.values.fold(0, (n, s) => n + s.length),
    cached: _memo.values.fold(0, (n, m) => n + m.length),
    note: _lastNote,
  );

  @override
  void dispose() {
    _timer?.cancel();
    if (_saveTimer != null) saveNow();
    _disposed = true;
    super.dispose();
  }
}
