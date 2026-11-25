import 'json.dart';

/// ISO 3166-1 alpha-2 (src/shared/member-profile.ts COUNTRY_CODES). Store
/// stable codes; render names in the UI locale.
const countryCodes = <String>[
  'AD',
  'AE',
  'AF',
  'AG',
  'AI',
  'AL',
  'AM',
  'AO',
  'AQ',
  'AR',
  'AS',
  'AT',
  'AU',
  'AW',
  'AX',
  'AZ',
  'BA',
  'BB',
  'BD',
  'BE',
  'BF',
  'BG',
  'BH',
  'BI',
  'BJ',
  'BL',
  'BM',
  'BN',
  'BO',
  'BQ',
  'BR',
  'BS',
  'BT',
  'BV',
  'BW',
  'BY',
  'BZ',
  'CA',
  'CC',
  'CD',
  'CF',
  'CG',
  'CH',
  'CI',
  'CK',
  'CL',
  'CM',
  'CN',
  'CO',
  'CR',
  'CU',
  'CV',
  'CW',
  'CX',
  'CY',
  'CZ',
  'DE',
  'DJ',
  'DK',
  'DM',
  'DO',
  'DZ',
  'EC',
  'EE',
  'EG',
  'EH',
  'ER',
  'ES',
  'ET',
  'FI',
  'FJ',
  'FK',
  'FM',
  'FO',
  'FR',
  'GA',
  'GB',
  'GD',
  'GE',
  'GF',
  'GG',
  'GH',
  'GI',
  'GL',
  'GM',
  'GN',
  'GP',
  'GQ',
  'GR',
  'GS',
  'GT',
  'GU',
  'GW',
  'GY',
  'HK',
  'HM',
  'HN',
  'HR',
  'HT',
  'HU',
  'ID',
  'IE',
  'IL',
  'IM',
  'IN',
  'IO',
  'IQ',
  'IR',
  'IS',
  'IT',
  'JE',
  'JM',
  'JO',
  'JP',
  'KE',
  'KG',
  'KH',
  'KI',
  'KM',
  'KN',
  'KP',
  'KR',
  'KW',
  'KY',
  'KZ',
  'LA',
  'LB',
  'LC',
  'LI',
  'LK',
  'LR',
  'LS',
  'LT',
  'LU',
  'LV',
  'LY',
  'MA',
  'MC',
  'MD',
  'ME',
  'MF',
  'MG',
  'MH',
  'MK',
  'ML',
  'MM',
  'MN',
  'MO',
  'MP',
  'MQ',
  'MR',
  'MS',
  'MT',
  'MU',
  'MV',
  'MW',
  'MX',
  'MY',
  'MZ',
  'NA',
  'NC',
  'NE',
  'NF',
  'NG',
  'NI',
  'NL',
  'NO',
  'NP',
  'NR',
  'NU',
  'NZ',
  'OM',
  'PA',
  'PE',
  'PF',
  'PG',
  'PH',
  'PK',
  'PL',
  'PM',
  'PN',
  'PR',
  'PS',
  'PT',
  'PW',
  'PY',
  'QA',
  'RE',
  'RO',
  'RS',
  'RU',
  'RW',
  'SA',
  'SB',
  'SC',
  'SD',
  'SE',
  'SG',
  'SH',
  'SI',
  'SJ',
  'SK',
  'SL',
  'SM',
  'SN',
  'SO',
  'SR',
  'SS',
  'ST',
  'SV',
  'SX',
  'SY',
  'SZ',
  'TC',
  'TD',
  'TF',
  'TG',
  'TH',
  'TJ',
  'TK',
  'TL',
  'TM',
  'TN',
  'TO',
  'TR',
  'TT',
  'TV',
  'TW',
  'TZ',
  'UA',
  'UG',
  'UM',
  'US',
  'UY',
  'UZ',
  'VA',
  'VC',
  'VE',
  'VG',
  'VI',
  'VN',
  'VU',
  'WF',
  'WS',
  'YE',
  'YT',
  'ZA',
  'ZM',
  'ZW',
];
final Set<String> _countries = countryCodes.toSet();

/// Editable profile fields (ProfileFields).
class ProfileFields {
  const ProfileFields({
    this.nickname = '',
    this.fullName = '',
    this.nationality = '',
    this.phone = '',
  });
  final String nickname;
  final String fullName;
  final String nationality;
  final String phone;
  static const empty = ProfileFields();
  JsonMap toJson() => {
    'nickname': nickname,
    'fullName': fullName,
    'nationality': nationality,
    'phone': phone,
  };
  @override
  bool operator ==(Object other) =>
      other is ProfileFields &&
      other.nickname == nickname &&
      other.fullName == fullName &&
      other.nationality == nationality &&
      other.phone == phone;
  @override
  int get hashCode => Object.hash(nickname, fullName, nationality, phone);
}

/// GET /api/member/profile (MemberProfile).
class MemberProfile extends ProfileFields {
  const MemberProfile({
    super.nickname,
    super.fullName,
    super.nationality,
    super.phone,
    this.revision = 0,
    this.createdAt = '',
    this.updatedAt = '',
    this.completedAt,
  });
  final int revision;
  final String createdAt;
  final String updatedAt;
  final String? completedAt;

  factory MemberProfile.fromJson(Object? json) {
    final m = asMap(json);
    return MemberProfile(
      nickname: asString(m['nickname']),
      fullName: asString(m['fullName']),
      nationality: asString(m['nationality']),
      phone: asString(m['phone']),
      revision: asInt(m['revision']),
      createdAt: asString(m['createdAt']),
      updatedAt: asString(m['updatedAt']),
      completedAt: asStringOrNull(m['completedAt']),
    );
  }

  @override
  JsonMap toJson() => {
    ...super.toJson(),
    'revision': revision,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'completedAt': completedAt,
  };
}

/// normalizePhone — strips spaces/().- and turns a leading 00 into +.
String normalizePhone(String value) => value
    .trim()
    .replaceAll(RegExp(r'[\s().-]'), '')
    .replaceFirst(RegExp(r'^00'), '+');

/// 'nickname' | 'name' | 'nationality' | 'phone' | 'format'.
enum ProfileError { nickname, name, nationality, phone, format }

final _control = RegExp(r'[\x00-\x1f\x7f]');

/// validateProfile — returns the normalised fields or the first error.
({ProfileFields? data, ProfileError? error}) validateProfile(Object? value) {
  if (value is! Map) return (data: null, error: ProfileError.format);
  final v = asMap(value);
  if ([
    'nickname',
    'fullName',
    'nationality',
    'phone',
  ].any((k) => v[k] is! String)) {
    return (data: null, error: ProfileError.format);
  }
  final data = ProfileFields(
    nickname: (v['nickname'] as String).trim(),
    fullName: (v['fullName'] as String).trim(),
    nationality: (v['nationality'] as String).trim().toUpperCase(),
    phone: normalizePhone(v['phone'] as String),
  );
  if (data.nickname.isEmpty ||
      data.nickname.runes.length > 40 ||
      _control.hasMatch(data.nickname)) {
    return (data: null, error: ProfileError.nickname);
  }
  if (data.fullName.runes.length > 100 || _control.hasMatch(data.fullName)) {
    return (data: null, error: ProfileError.name);
  }
  if (data.nationality.isNotEmpty && !_countries.contains(data.nationality)) {
    return (data: null, error: ProfileError.nationality);
  }
  if (data.phone.isNotEmpty &&
      !RegExp(r'^\+[1-9][0-9]{6,14}$').hasMatch(data.phone)) {
    return (data: null, error: ProfileError.phone);
  }
  return (data: data, error: null);
}

/// signupProfileMetadata — seeds the profile at sign-up (throws on invalid).
JsonMap signupProfileMetadata(ProfileFields fields) {
  final r = validateProfile(fields.toJson());
  if (r.error != null) throw ArgumentError(r.error!.name);
  final d = r.data!;
  return {
    'oreum_profile': {
      'nickname': d.nickname,
      'full_name': d.fullName,
      'nationality': d.nationality,
      'phone': d.phone,
    },
  };
}
