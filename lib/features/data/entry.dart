/// ENTRY SLOT — WP9 (데이터 출처). Owned by WP9: replace this file only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const DataEntry({Key? key});
///     // '/data' (footer 데이터 출처). GET /meta via metaRepositoryProvider
///     // (the shell enables it on entry). ‹ = AppIntents.goHome().
/// ```
///
/// STUB: lists /meta sources like the pre-port app's 데이터 출처 sheet.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../core/api/api_exception.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/json.dart';
import '../../models/meta.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/page_scroll.dart';

class DataEntry extends ConsumerStatefulWidget {
  const DataEntry({super.key});

  @override
  ConsumerState<DataEntry> createState() => _DataEntryState();
}

class _DataEntryState extends ConsumerState<DataEntry> {
  late final Future<Meta> _meta = ref.read(metaRepositoryProvider).get();

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final intents = ref.read(appIntentsProvider);
    return PageScroll(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OreumTextButton(
            onPressed: intents.goHome,
            label: context.t('홈으로'),
            icon: null,
          ),
        ),
        PageHeader(title: context.t('데이터 출처')),
        const SizedBox(height: 16),
        Text(
          '지도: © OpenStreetMap contributors (ODbL)\n'
          '${context.t('관측')}: ${context.t('기상청')} · '
          '${context.t('예보')}: Open-Meteo (CC BY 4.0)',
          style: OreumType.caption.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 16),
        FutureBuilder<Meta>(
          future: _meta,
          builder: (context, snap) {
            if (snap.hasError) {
              final e = snap.error;
              return InlineNotice(
                '${context.t('서버 메타데이터를 불러오지 못했습니다')}: '
                '${context.t(e is ApiException ? e.message : '요청 실패')}',
              );
            }
            final meta = snap.data;
            if (meta == null) return const PageLoading();
            return ListCard(
              children: [
                for (final s in meta.sources)
                  ListRow(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              asString(s['name']),
                              style: OreumType.label
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                            if (asString(s['use']).isNotEmpty)
                              Text(
                                asString(s['use']),
                                style: OreumType.caption.copyWith(
                                  color: k.fgMuted,
                                ),
                              ),
                            if (asString(s['license']).isNotEmpty)
                              Text(
                                asString(s['license']),
                                style: OreumType.micro.copyWith(
                                  color: k.fgSubtle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
