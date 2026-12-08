import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/locations.dart';
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

void main() {
  test('web addresses map to router paths (App.tsx deepView)', () {
    String? map(String s) => webLocation(Uri.parse(s));
    expect(map('/'), '/home');
    expect(map('/?info=exchange'), '/home/info/exchange');
    expect(map('/?info=nope'), '/home');
    expect(map('/?account=1&code=abc'), '/account');
    expect(map('/?community'), '/community');
    expect(map('/?community=p-12'), '/community/p-12');
    expect(map('/?bike'), '/theme/bike?from=home');
    expect(map('/?theme'), '/theme');
    expect(map('/?theme&quiz=1'), '/theme?quiz=1');
    expect(map('/?rules=eco#eco-stamps'), '/rules?tab=eco#eco-stamps');
    expect(
      map('/?rules=report&scope=jeju&zone=e'),
      '/rules?tab=report&scope=jeju&zone=e',
    );
    expect(map('/?rules'), '/rules');
    // App paths pass through; unknown paths go home.
    expect(map('/theme/hike/cert'), isNull);
    expect(map('/course?tab=map&cat=sea&n=1'), isNull);
    expect(map('/somewhere'), '/home');
    expect(map('/home?info=duty'), '/home/info/duty');
  });

  test('deep starts skip the intro (web deepView)', () {
    bool deep(String s) => isDeepStart(Uri.parse(s));
    expect(deep('/'), isFalse);
    expect(deep('/home'), isFalse);
    expect(deep('/?info=weather'), isTrue);
    expect(deep('/?info=x'), isFalse);
    expect(deep('/?account=1'), isTrue);
    expect(deep('/?community'), isTrue);
    expect(deep('/?bike'), isTrue);
    expect(deep('/?theme'), isTrue);
    expect(deep('/?rules=eco'), isTrue);
    expect(deep('/theme/hike/plan'), isTrue);
    expect(deep('/course'), isTrue);
  });

  test('a query is read like Uri.queryParameters, but never throws', () {
    Map<String, String> q(String s) => queryOf(Uri.parse(s));
    for (final address in [
      '/',
      '/?',
      '/?theme',
      '/?theme&quiz=1',
      '/?community=p-12',
      '/?rules=report&scope=jeju&zone=e#eco-stamps',
      '/?a=1&a=2',
      '/?a=b=c&&=x&d=',
      '/?place=%ED%95%9C%EB%9D%BC%EC%82%B0+%EC%A0%95%EC%83%81',
      '/course?tab=map&cat=sea&n=1',
      'https://www.oreumit.com/app/?rules=cards&card=x',
    ]) {
      expect(q(address), Uri.parse(address).queryParameters, reason: address);
    }
    expect(q('/?place=%ED%95%9C%EB%9D%BC%EC%82%B0+%EC%A0%95%EC%83%81'), {
      'place': '한라산 정상',
    });
    // What cannot be decoded stays as written; the other pairs are read.
    expect(() => Uri.parse('/?%FF=1&theme').queryParameters, throwsA(anything));
    expect(q('/?%FF=1&theme'), {'%FF': '1', 'theme': ''});
    expect(q('/?x=%E0%A4&community=5'), {'x': '%E0%A4', 'community': '5'});
    expect(q('/?k%FF&rules=eco'), {'k%FF': '', 'rules': 'eco'});
  });

  test('a broken percent-escape in a web address hides only its own pair', () {
    String? map(String s) => webLocation(Uri.parse(s));
    bool deep(String s) => isDeepStart(Uri.parse(s));
    expect(map('/?%FF=1&community=5'), '/community/5');
    expect(deep('/?%FF=1&community=5'), isTrue);
    expect(map('/?theme&x=%E0%A4'), '/theme');
    expect(map('/?x=%E0%A4&info=duty'), '/home/info/duty');
    expect(map('/?%FF=1&rules=eco#eco-stamps'), '/rules?tab=eco#eco-stamps');
    expect(map('/?%FF=1'), '/home');
    expect(deep('/?%FF=1'), isFalse);
    expect(map('/home?%FF=1&info=duty'), '/home/info/duty');
    // A value that cannot be decoded is used as written.
    expect(map('/?community=%FF'), '/community/%25FF');
    // An app path comes back readable for the router's pages, the readable
    // pairs unchanged.
    final cleaned = map('/course?tab=map&x=%FF&cat=sea#top')!;
    expect(Uri.parse(cleaned).path, '/course');
    expect(Uri.parse(cleaned).fragment, 'top');
    expect(Uri.parse(cleaned).queryParameters, {
      'tab': 'map',
      'x': '%FF',
      'cat': 'sea',
    });
    expect(map(cleaned), isNull);
    expect(deep('/course?tab=map&x=%FF'), isTrue);
    expect(map('/somewhere?%FF=1'), '/home');
  });

  test('locations of views and menuOf highlighting', () {
    expect(locationOf(AppView.plan), '/theme/hike/plan');
    expect(
      locationOf(AppView.hike, hikeTab: HikeTab.weather),
      '/theme/hike/weather',
    );
    expect(
      locationOf(AppView.food, from: BackTarget.theme),
      '/theme/food?from=theme',
    );
    expect(viewOfLocation(Uri.parse('/theme/hike/cert')), AppView.cert);
    expect(viewOfLocation(Uri.parse('/theme/food?from=home')), AppView.food);
    expect(viewOfLocation(Uri.parse('/community/1')), AppView.community);
    for (final v in [AppView.hike, AppView.cert, AppView.food, AppView.bike]) {
      expect(menuOf(v), AppView.theme);
    }
    expect(menuOf(AppView.rules), AppView.rules);
  });

  test('course requests round-trip through the query', () {
    final r = CourseRequest(
      tab: CourseTab.map,
      cat: CourseCat.values.first,
      nonce: 7,
    );
    final loc = Uri.parse(AppPaths.courseFor(r));
    expect(loc.path, '/course');
    expect(CourseRequest.fromQuery(loc.queryParameters), r);
    final all = CourseRequest(tab: CourseTab.map, allCats: true, nonce: 1);
    expect(
      CourseRequest.fromQuery(
        Uri.parse(AppPaths.courseFor(all)).queryParameters,
      ),
      all,
    );
    // 인기 100곳 모두 보기 → ?badge=pop (HomePage.tsx onPlaces('all','pop')).
    final pop = CourseRequest(
      tab: CourseTab.map,
      allCats: true,
      listBadge: ListBadge.pop,
      nonce: 2,
    );
    final popQuery = Uri.parse(AppPaths.courseFor(pop)).queryParameters;
    expect(popQuery['badge'], 'pop');
    expect(CourseRequest.fromQuery(popQuery), pop);
  });

  test('web addresses for sharing', () {
    String web(String s) => webAddressOf(Uri.parse(s)).toString();
    expect(web('/home'), 'https://www.oreumit.com/');
    expect(web('/home/info/tour'), 'https://www.oreumit.com/?info=tour');
    expect(web('/community/9'), 'https://www.oreumit.com/?community=9');
    expect(
      web('/rules?tab=eco#eco-stamps'),
      'https://www.oreumit.com/?rules=eco#eco-stamps',
    );
  });
}
