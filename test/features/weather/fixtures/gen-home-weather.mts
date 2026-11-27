import * as H from './hwr.ts';
import * as L from './lw.ts';
import { JEJU_STATIONS } from './kma-stations.ts';
import { writeFileSync } from 'node:fs';
const st = (stn: number) => JEJU_STATIONS.find(s => s.stn === stn)!;
const sizes = [[300,560],[319,560],[320,560],[352,560],[399,560],[400,560],[480,560],[600,560],[700,660],[900,660],[1212,660]];
const layouts:any[] = [];
for (const [w,h] of sizes) {
  const map = {width:w,height:h};
  const regions = H.HOME_WEATHER_REGIONS.map(r => {
    const s = st(r.stn);
    const dot = H.weatherStationPoint(map, s);
    const box = H.weatherPinBox(map, r);
    const place = H.weatherLabelPlace(map, s, r);
    const typ = H.weatherPinTypical(map);
    const placeTyp = H.weatherLabelPlace(map, s, r, typ);
    const placeBig = H.weatherLabelPlace(map, s, r, [130, 120]);
    const rect = H.weatherPinRect(place, box);
    const rectTyp = H.weatherPinRect(placeTyp, typ);
    return { stn: r.stn, dot, box, place, typ, placeTyp, placeBig, rect, rectTyp,
      leader: H.weatherLeaderEnd(dot, rect), leaderTyp: H.weatherLeaderEnd(dot, rectTyp),
      transform: H.weatherPinTransform(place.anchor), path: H.weatherRegionPointPath(s, r) };
  });
  layouts.push({ w, h, layout: H.weatherLabelLayout(map), regions });
}
const project = JEJU_STATIONS.map(s => ({ stn: s.stn, xy: H.projectWeatherPoint(s.lon, s.lat) }));
const leaders = [
  [[10,10],[30,30,60,60]], [[45,45],[30,30,60,60]], [[0,0],[5,5,20,20]], [[100,50],[0,40,50,60]], [[50,100],[40,0,60,50]], [[0,0],[0,10,0,20]],
].map(([d,r]) => ({ dot: d, rect: r, end: H.weatherLeaderEnd(d as any, r as any) }));
const names = ['高山（コサン）','高山(Gosan)','서귀포','(x)','Gosan'].map(n => ({ n, parts: H.weatherNameParts(n) }));

// local-weather
const NOW = Date.parse('2026-11-24T22:15:00+09:00');
const obs = (tm: string|null, extra: any = {}) => ({ stn: 999, kind: 'AWS', name: 'x', lat: 33.4, lon: 126.5, elev: 10, obs: tm == null ? null : { tm, ta: 5, td: null, hm: null, ws10: null, wd10: null, wsGust: null, rn15: null, rn60: null, rn12h: null, rnDay: null, pa: null, ps: null, raining: null, ...extra } });
const fc = (base: string, hours: any[]) => ({ point: {nx:1,ny:1,lat:0,lon:0}, ncst: null, fcst: { base, hours }, derived: null, errors: [], fetchedAt: '' });
const hr = (time: string, sky: number|null, pty: number|null) => ({ time, t1h: 1, rn1: '', rn1Mm: 0, sky, pty, reh: null, wsd: null, vec: null, lgt: null });
const skyCases: any[] = [];
const add = (name: string, s: any, d: any, now = NOW) => skyCases.push({ name, station: s, data: d, now, sky: L.localSky(s, d, now), hour: L.localForecastHour(d, now)?.time ?? null, fresh: L.freshObs(s, now) });
const H22 = '202611242200', H23 = '202611242300';
add('fresh raining obs → rain', obs('202611242210', { raining: true }), fc('202611242130', [hr(H22, 1, 0)]));
add('stale raining obs → forecast', obs('202611242130', { raining: true }), fc('202611242130', [hr(H22, 1, 0)]));
add('pty 3 → snow', obs('202611242210'), fc('202611242130', [hr(H22, 4, 3)]));
add('pty 1 → rain', obs('202611242210'), fc('202611242130', [hr(H22, 4, 1)]));
add('pty 2,6,7 → snow', obs('202611242210'), fc('202611242130', [hr(H22, 4, 2)]));
add('pty 6', obs('202611242210'), fc('202611242130', [hr(H22, 4, 6)]));
add('pty 7', obs('202611242210'), fc('202611242130', [hr(H22, 4, 7)]));
add('pty 5', obs('202611242210'), fc('202611242130', [hr(H22, 4, 5)]));
add('sky 1 sun', obs('202611242210'), fc('202611242130', [hr(H22, 1, 0)]));
add('sky 3 cloudy', obs('202611242210'), fc('202611242130', [hr(H22, 3, 0)]));
add('sky 4 cloud', obs('202611242210'), fc('202611242130', [hr(H22, 4, 0)]));
add('stale base >3h → unknown', obs('202611242210'), fc('202611241900', [hr(H22, 1, 0)]));
add('base exactly 3h → unknown', obs('202611242210'), fc('202611241915', [hr(H22, 1, 0)]));
add('base 2h59 → ok', obs('202611242210'), fc('202611241916', [hr(H22, 1, 0)]));
add('future base > 5 min → unknown', obs('202611242210'), fc('202611242230', [hr(H22, 1, 0)]));
add('no data → unknown', obs('202611242210'), null);
add('no hour within 1h → unknown', obs('202611242210'), fc('202611242130', [hr('202611250100', 1, 0)]));
add('nearest of two hours', obs('202611242210'), fc('202611242130', [hr(H22, 1, 0), hr(H23, 4, 0)]));
add('tie prefers later', obs('202611242210'), fc('202611242130', [hr(H22, 1, 0), hr(H23, 4, 0)]), Date.parse('2026-11-24T22:30:00+09:00'));
add('dry fresh sensor does not decide', obs('202611242210', { raining: false }), fc('202611242130', [hr(H22, 3, 0)]));
add('obs future >5 min not fresh', obs('202611242225', { raining: true }), fc('202611242130', [hr(H22, 1, 0)]));
add('obs 20 min old fresh', obs('202611242155', { raining: true }), fc('202611242130', [hr(H22, 1, 0)]));
add('obs 21 min old stale', obs('202611242154', { raining: true }), fc('202611242130', [hr(H22, 1, 0)]));
add('no obs', obs(null), fc('202611242130', [hr(H22, null, null)]));
const daily = [null, undefined, NaN, 0, 1, 2, 3, 45, 48, 51, 61, 70, 71, 75, 77, 80, 85, 86, 95].map(c => ({ c: c === undefined ? 'undef' : (Number.isNaN(c as any) ? 'nan' : c), sky: L.dailySky(c as any) }));
const readings = [[null,1],[0,1],[-0.04,1],[-0.04,0],[-0.4,0],[-0.6,0],[2.45,1],[2.55,1],[1.25,1],[12.5,0],[13.5,0],[-12.5,0],[7,1],[0.05,1],[1.005,2]].map(([n,d]) => ({ n, d, r: L.reading(n as any, d as any) }));
const stamps = ['202611242211', null, '2026', 'abcdabcdabcd'].flatMap(s => ['', 'id', 'en'].map(l => ({ s, l, r: L.stampLabel(s, l) })));
const groups = JEJU_STATIONS.map(s => ({ stn: s.stn, g: L.stationGroup(s) }));
// extremes
const ex = [
  obs('202611242210', { ta: 3, rn60: 0, ws10: 2 }), obs('202611242210', { ta: 9, rn60: 1.5, ws10: 7 }), obs('202611242100', { ta: 99, rn60: 50, ws10: 40 }),
  obs('202611242205', { ta: -2, rn60: null, ws10: 7 }),
].map((s, i) => ({ ...s, stn: 100 + i }));
const e = L.extremes(ex as any, NOW);
const extremes = { count: e.count, warm: e.warm?.stn ?? null, cold: e.cold?.stn ?? null, rain: e.rain?.stn ?? null, wind: e.wind?.stn ?? null };
writeFileSync('gold-home-weather.json', JSON.stringify({ layouts, project, leaders, names, skyCases, daily, readings, stamps, groups, extremesIn: ex, extremes, kmaTime: [['202611242215', L.kmaTimeMs('202611242215')], ['x', null]] }, null, 0));
console.log('ok', layouts.length, skyCases.map(c => c.name + ':' + c.sky).join(' | '));
