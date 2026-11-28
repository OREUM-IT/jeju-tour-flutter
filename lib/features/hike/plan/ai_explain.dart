/// 일정 설계 설명 (client/features/plan/AiExplain.tsx) — generated only on
/// 「보기」, in the screen language; after a language switch an opened
/// explanation is fetched again in the new language. A late answer for an
/// older request (other language / other plan) never replaces a newer one.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../data/providers.dart';
import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../models/plan.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/containers.dart';
import '../../../ui/feedback.dart';
import '../../../ui/wx_credit_widget.dart';

/// The server's answer when the plan is gone from its memory (serverless
/// instances forget plans) — the member has to generate it again.
const planGoneMessage = '일정을 찾을 수 없습니다. 일정을 다시 생성해 주세요';

class AiExplain extends ConsumerStatefulWidget {
  const AiExplain({super.key, required this.plan});
  final Plan plan;

  @override
  ConsumerState<AiExplain> createState() => _AiExplainState();
}

class _AiExplainState extends ConsumerState<AiExplain> {
  bool _loading = false;
  JsonMap? _data;
  String? _error;

  /// Explanation opened for this plan · last request number.
  bool _asked = false;
  int _seq = 0;
  AppLocale? _locale;

  @override
  void didUpdateWidget(AiExplain old) {
    super.didUpdateWidget(old);
    if (old.plan.planId != widget.plan.planId) {
      _seq++;
      _asked = false;
      _loading = false;
      _data = null;
      _error = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l = context.appLocale;
    final changed = _locale != null && _locale != l;
    _locale = l;
    if (changed && _asked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _run();
      });
    }
  }

  Future<void> _run() async {
    _asked = true;
    final n = ++_seq;
    setState(() {
      _loading = true;
      _data = null;
      _error = null;
    });
    try {
      final d = await ref.read(apiClientProvider).post('/plan/explain', {
        'planId': widget.plan.planId,
        'locale': (_locale ?? context.appLocale).code,
      });
      if (!mounted || n != _seq) return;
      setState(() {
        _loading = false;
        _data = asMap(d);
      });
    } catch (e) {
      if (!mounted || n != _seq) return;
      setState(() {
        _loading = false;
        _error = e is ApiException
            ? (e.isNotFound && e.message.startsWith('HTTP')
                  ? planGoneMessage
                  : e.message)
            : '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final d = _data;
    final sub = OreumType.caption.weight(FontWeight.w700).copyWith(color: k.fg);
    final body = UiText.body(k);
    Widget card(List<Widget> rows) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: k.line),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: rows[i],
            ),
          ],
        ],
      ),
    );
    final prefs = asMaps(d?['preferences']);
    final days = asMaps(d?['days']);
    final tips = asStrings(d?['tips']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text(
              t('일정 설명'),
              style: OreumType.body
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            if (d == null)
              OreumButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.secondary,
                onPressed: _loading ? null : _run,
                child: _loading
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Spinner(),
                          const SizedBox(width: 6),
                          Text(t('작성 중…')),
                        ],
                      )
                    : Text(t('보기')),
              ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InlineNotice(t(_error!)),
          ),
        if (d != null) ...[
          const SizedBox(height: 12),
          Text(
            asString(d['overview']),
            style: OreumType.label.copyWith(color: k.fgMuted, height: 1.625),
          ),
          if (prefs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(t('취향 반영'), style: sub),
            ),
            card([
              for (final p in prefs)
                Text.rich(
                  TextSpan(
                    style: body,
                    children: [
                      TextSpan(
                        text: asString(p['wish']),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: k.fg,
                        ),
                      ),
                      TextSpan(text: ' — ${asString(p['explanation'])}'),
                    ],
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(t('일자별 설계 이유'), style: sub),
          ),
          card([
            for (final x in days)
              Text.rich(
                TextSpan(
                  style: body,
                  children: [
                    TextSpan(
                      text: 'Day ${jsString(x['day'])}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: k.fg,
                      ),
                    ),
                    TextSpan(text: ' · ${asString(x['why'])}'),
                  ],
                ),
              ),
          ]),
          if (tips.isNotEmpty) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(t('참고'), style: sub),
            ),
            for (final tip in tips)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $tip',
                  style: OreumType.label.copyWith(color: k.fgMuted),
                ),
              ),
          ],
          WxCredit(
            spec: mergeSpecs([
              specFromPlan(widget.plan.days),
              wxSpec([], [], [WxHow.ai]),
            ]),
            margin: const EdgeInsets.only(top: 16),
          ),
          const SizedBox(height: 8),
          Text(
            '${asString(d['model'])} · ${asString(d['generatedAt'])}',
            style: OreumType.micro.copyWith(color: k.fgSubtle),
          ),
        ],
      ],
    );
  }
}
