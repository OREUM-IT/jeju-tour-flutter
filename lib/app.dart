import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/api.dart';
import 'core/models.dart';
import 'core/store.dart';
import 'features/planner.dart';
import 'features/builder.dart';
import 'features/saved.dart';
import 'features/challenge.dart';
import 'features/routes.dart';
import 'features/weather.dart';
import 'i18n/i18n.dart';
import 'ui/common.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'theme/tokens.dart';

/// Pre-port app shell. F7 replaces it with the go_router shell
/// (lib/app/app.dart); until then it hosts the existing screens with the new
/// OREUM theme (화이트 · 블랙 · 한라봉, stored in 'oreum-theme').
class OreumApp extends ConsumerWidget {
  const OreumApp({super.key, required this.api, required this.store});
  final OreumApi api;
  final TripStore store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(themeControllerProvider);
    final i18n = ref.watch(i18nProvider);
    final locale = ref.watch(localeProvider);
    final theme = buildOreumTheme(choice, languageCode: locale.code);
    return MaterialApp(
      title: '오름잇 · OREUM IT',
      debugShowCheckedModeBanner: false,
      locale: locale.flutterLocale,
      supportedLocales: AppLocale.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) =>
          I18nScope(i18n: i18n, child: child ?? const SizedBox.shrink()),
      theme: theme,
      darkTheme: theme,
      themeMode: choice.isDark ? ThemeMode.dark : ThemeMode.light,
      home: _Home(
        api: api,
        store: store,
        themeChoice: choice,
        onTheme: ref.read(themeControllerProvider.notifier).set,
      ),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home({
    required this.api,
    required this.store,
    required this.themeChoice,
    required this.onTheme,
  });
  final OreumApi api;
  final TripStore store;
  final ThemeChoice themeChoice;
  final ValueChanged<ThemeChoice> onTheme;
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  int index = 0;
  final visited = <int>{0};
  static const labels = [
    '등반 플래너',
    '코스 빌더',
    '내 일정',
    '0 to 1947 챌린지',
    '코스 그리기',
    '실시간 기상',
  ];
  static const icons = [
    Icons.landscape_outlined,
    Icons.map_outlined,
    Icons.bookmark_outline,
    Icons.emoji_events_outlined,
    Icons.route_outlined,
    Icons.cloud_outlined,
  ];
  void select(int value) => setState(() {
    index = value;
    visited.add(value);
  });
  Widget page(int i) => switch (i) {
    0 => PlannerPage(api: widget.api, store: widget.store),
    1 => BuilderPage(api: widget.api, store: widget.store),
    2 => SavedPage(store: widget.store),
    3 => ChallengePage(api: widget.api, store: widget.store),
    4 => RoutesPage(api: widget.api, store: widget.store),
    _ => WeatherPage(api: widget.api),
  };
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1050;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 78,
        titleSpacing: 12,
        title: InkWell(
          onTap: () => select(0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/logo.png',
                width: 40,
                height: 40,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.landscape, color: moss, size: 32),
              ),
              const SizedBox(width: 10),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '오름잇',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'OREUM IT',
                    style: TextStyle(fontSize: 9, letterSpacing: 2.4),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          if (wide)
            ...List.generate(
              6,
              (i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: TextButton.icon(
                  onPressed: () => select(i),
                  style: TextButton.styleFrom(
                    backgroundColor: index == i
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Colors.transparent,
                  ),
                  icon: Icon(icons[i], size: 17),
                  label: Text(labels[i]),
                ),
              ),
            ),
          PopupMenuButton<ThemeChoice>(
            tooltip: '화면 모드',
            icon: const Icon(Icons.brightness_6_outlined, size: 21),
            initialValue: widget.themeChoice,
            onSelected: widget.onTheme,
            itemBuilder: (_) => [
              for (final c in ThemeChoice.values)
                PopupMenuItem(value: c, child: Text(c.label)),
            ],
          ),
          IconButton(
            tooltip: '이용안내',
            onPressed: _help,
            icon: const Icon(Icons.help_outline, size: 21),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: wide
          ? null
          : Drawer(
              child: SafeArea(
                child: Column(
                  children: [
                    const ListTile(title: Text('오름잇 · OREUM IT')),
                    const Divider(),
                    ...List.generate(
                      6,
                      (i) => ListTile(
                        selected: index == i,
                        leading: Icon(icons[i]),
                        title: Text(labels[i]),
                        onTap: () {
                          Navigator.pop(context);
                          select(i);
                        },
                      ),
                    ),
                    const Spacer(),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('데이터 출처'),
                      onTap: () {
                        Navigator.pop(context);
                        _sources();
                      },
                    ),
                  ],
                ),
              ),
            ),
      body: Column(
        children: [
          if (!wide)
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemCount: labels.length,
                itemBuilder: (context, i) => ChoiceChip(
                  label: Text(labels[i]),
                  selected: index == i,
                  onSelected: (_) => select(i),
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: index,
              children: List.generate(
                6,
                (i) => visited.contains(i) ? page(i) : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '오름잇 · 바다에서 정상까지, 나만의 제주',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(onPressed: _sources, child: const Text('데이터 출처')),
                ],
              ),
            )
          : null,
    );
  }

  void _help() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('오름잇 이용 안내'),
      content: const SingleChildScrollView(
        child: Text(
          '1. 참여 방식·기간·출발일을 고르고 일정을 조회하세요.\n\n2. 일차별 시간표와 지도를 확인하고 내 일정에 저장하세요.\n\n3. 코스 빌더에서 장소를 직접 담거나 지도에 경로를 그릴 수 있어요.\n\n4. 챌린지는 출발점과 도착점에서 실제 위치·사진으로 인증합니다.\n\n5. 출발 전 실시간 기상과 탐방 통제를 확인하세요.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            _sources();
          },
          child: const Text('데이터 출처'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기'),
        ),
      ],
    ),
  );
  void _sources() {
    final sources = widget.api.get('/meta');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .75,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ApiView(
              future: sources,
              builder: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '데이터 출처',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '지도: © OpenStreetMap contributors (ODbL)\n관측: 기상청 · 예보: Open-Meteo (CC BY 4.0)',
                  ),
                  ...objects(object(data)['sources']).map(
                    (s) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(string(s['name'])),
                      subtitle: Text(
                        '${s['use'] ?? ''}${s['license'] == null ? '' : '\n${s['license']}'}',
                      ),
                    ),
                  ),
                  if (object(object(data)['storage'])['mode'] == 'memory')
                    const Notice(
                      '현재 인증 서버의 기록은 임시 저장 방식입니다. 서버 재시작 시 사라질 수 있습니다. 내 일정은 이 기기에 별도로 저장됩니다.',
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
