// GENERATED — copy of assets/rules/regulation-data.json (web client/features/rules/regulation-data.json,
// OREUM-IT/jeju-overtoutism 736e8a5, committed 2026-11-23). Do not edit by hand: copy the asset again and
// regenerate (test/features/rules/data_test.dart checks the two are identical).
// ignore_for_file: lines_longer_than_80_chars

const String regulationDataJson = r'''{
 "source": {
  "repo": "OREUM-IT/jeju-overtoutism",
  "commit": "736e8a5db1756aaccb0b09b9c64f5bcfab0107dd",
  "committed": "2026-11-23",
  "files": [
   "data/cards/*.json",
   "data/udo-regulation-sources.csv",
   "data/eco/theme.json",
   "data/eco/badges.json",
   "data/jeju-regulation-sources.csv",
   "data/place-types.json",
   "data/coverage.json"
  ]
 },
 "cards": [
  {
   "schema_version": "0.1-draft",
   "card_id": "hallasan-trail-reservation",
   "place_types": [
    "hallasan"
   ],
   "title": "한라산국립공원 탐방예약제",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "JN-2020-2850",
    "document": "제주특별자치도 공고 제2020-2850호(시행 공고)",
    "published": "2020-11-10",
    "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
    "retrieved_at": "2026-11-23",
    "local_text": ".local/notices/A_41448.txt",
    "text_sha256": "6b323ee16955721dfd37fb1d916fda5b1e84e7db545da4be42973dfaa0264eb5"
   },
   "additional_sources": [
    {
     "source_id": "JN-2022-258",
     "document": "제주특별자치도 공고 제2022-258호(예약부도자 등 탐방제한)",
     "published": "2022-01-21",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-23",
     "local_text": ".local/notices/A_46529.txt",
     "text_sha256": "cebc006c758a5f26ee04f10d542b6870a8a8d83c2dc05dfe91fcb2a9ab5dab28"
    },
    {
     "source_id": "JN-2020-458",
     "document": "제주특별자치도 공고 제2020-458호(시범운영 일시 유보)",
     "published": "2020-02-12",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-23",
     "local_text": ".local/notices/A_38237.txt",
     "text_sha256": "d345c93781f96db8822f4cc6cd71ab47545d4aea7c300eaa70227d1603ce6e5e"
    },
    {
     "source_id": "L06",
     "document": "자연공원법",
     "provisions": [
      "제28조"
     ],
     "version": "조문 시행일 2026-07-07(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/hallasan-trail-reservation/L06.txt",
     "text_sha256": "7efba05619c5cd2960249caf7044d552191373c207f8fb14cb3432f44d0f1127"
    }
   ],
   "legal_basis": {
    "locator": "시행 공고 5.",
    "quote": "5. 근 거 : 「자연공원법」제28조(출입금지 등)",
    "provisions": [
     {
      "src": "L06",
      "provision": "「자연공원법」 제28조제1항",
      "summary": "공원관리청은 일정한 지역을 탐방예약구간으로 지정해 탐방객 수를 제한할 수 있다",
      "quote": "일정한 지역을 탐방예약구간으로 지정하여 탐방객 수를 제한할 수 있다"
     }
    ]
   },
   "obligation_type": "예약·인원제한",
   "target_activity": "한라산국립공원 정상 탐방로 탐방",
   "target_area": {
    "type": "named_places",
    "value": "성판악 탐방로와 관음사 탐방로의 정상 구간",
    "resolvable_from_text": true,
    "locator": "시행 공고 3.",
    "quote": "3. 시행(대상)지역"
   },
   "validity": {
    "valid_from": "2021-01-01",
    "valid_until": null,
    "until": "별도 공고 시까지",
    "locator": "시행 공고 2.",
    "quote": "2. 시행기간: 2021. 01. 01. ~ 별도 공고시까지"
   },
   "enforcement_status": "unconfirmed",
   "status_note": "시행 공고는 2020-11-10의 것이고 '별도 공고 시까지'다. 그 뒤 운영을 바꾼 공고는 게시판 제목 검색('탐방예약')으로 찾지 못했다. 아래 인원과 구간이 지금도 같은지는 이 카드로 답하지 않는다.",
   "figures": [
    {
     "name": "성판악~정상 구간 하루 수용인원",
     "value": 1000,
     "unit": "명/일",
     "quote": "성판악~정상~성판악(관음사) / 편도 / 9.6km / 1,000명"
    },
    {
     "name": "관음사~정상 구간 하루 수용인원",
     "value": 500,
     "unit": "명/일",
     "quote": "관음사~정상~관음사(성판악) / 편도 / 8.7km / 500명"
    }
   ],
   "restricted": [
    {
     "id": "R1",
     "scope": "탐방예약구간",
     "locator": "시행 공고",
     "quote": "다음과 같이 탐방예약제 시행을 공고합니다",
     "acts": [
      "예약 없는 탐방",
      "수용인원을 넘는 탐방"
     ],
     "conditions": []
    }
   ],
   "no_show_rules": {
    "src": "JN-2022-258",
    "locator": "예약부도자 등 탐방제한 공고 3.",
    "period": {
     "quote": "2. 제한기간 : 공고일로부터 ~ 별도 공고시까지"
    },
    "items": [
     {
      "summary": "예약부도 1회: 부도일부터 3개월간 탐방제한",
      "quote": "1회 예약부도 : 부도일로부터 3개월간 탐방제한"
     },
     {
      "summary": "예약부도 2회: 부도일부터 1년간 탐방제한",
      "quote": "2회 예약부도 : 부도일로부터 1년간 탐방제한"
     },
     {
      "summary": "탐방예약 QR코드 불법거래: 적발일부터 1년간 탐방제한",
      "quote": "적발일로부터 1년간 탐방제한"
     }
    ]
   },
   "history": [
    {
     "src": "JN-2020-458",
     "date": "2020-02-13",
     "summary": "시범운영(2020-02-01~12-31)을 일시 유보하고 예약 없이 등반할 수 있게 함",
     "quote": "한라산 탐방예약제 시범운영을 일시 유보합니다"
    }
   ],
   "penalties": [],
   "open_questions": [
    "2022년 이후의 운영 변경. 한라산국립공원관리소의 공지를 확인해야 한다.",
    "예약 없이 탐방한 경우의 처분. 공고문에는 없고 「자연공원법」의 과태료 조문은 옮기지 않았다.",
    "어리목, 영실 등 다른 탐방로는 시행 공고의 대상에 없다. 다른 제한이 있는지는 확인하지 않았다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-absolute-conservation-area",
   "place_types": [
    "conservation-area"
   ],
   "title": "절대보전지역에서의 행위제한",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "L01",
    "document": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법",
    "version": "시행 2026-11-13, 법률 제21640호(2026-05-12 타법개정)",
    "provisions": [
     "제355조",
     "제358조의2",
     "제473조제2항제1호"
    ],
    "url": "https://www.law.go.kr/법령/제주특별자치도설치및국제자유도시조성을위한특별법",
    "retrieved_at": "2026-11-22",
    "local_text": ".local/laws/jeju-special-act-absolute-conservation.txt",
    "text_sha256": "851acfd747e743223727d4c3a6d967ed8b759749d7bc5c4d6fad813842f488c5"
   },
   "obligation_type": "금지(허가 시 예외)",
   "target_activity": "절대보전지역 안에서의 건축, 시설 설치, 형질변경 등",
   "target_area": {
    "type": "designated_zone",
    "value": "도지사가 지정·고시한 절대보전지역",
    "resolvable_from_text": false,
    "note": "어느 땅이 절대보전지역인지는 조문이 아니라 지정 고시와 구역도로 정해진다. 구역 데이터를 연결하기 전에는 특정 위치에 대해 통과·저촉을 판정하지 않는다.",
    "locator": "제355조제2항",
    "quote": "절대보전지역을 지정하거나 변경한 경우에는 도조례로 정하는 바에 따라 지체 없이 고시하여야 한다",
    "notice_requirements": {
     "src": "O01",
     "locator": "조례 제4조",
     "summary": "지정·변경 시 지정 또는 변경내역, 지형도면 등, 사유를 고시한다. 지형도면 고시는 「토지이용규제 기본법」 제8조에 따른다",
     "quote": "다음 각 호의 사항을 고시하여야 한다",
     "map": {
      "quote": "지형도면등 고시 등에 관한 사항은 「토지이용규제 기본법」 제8조에 따른다"
     }
    },
    "designated_areas": {
     "src": "N04",
     "locator": "고시 제2025-180호 4. 나. 절대‧상대보전지역 지정 표",
     "note": "면적은 고시문의 표에서 읽은 것이다(변경 후 값). 어느 필지가 해당하는지는 지형도면이 있어야 안다.",
     "jeju_total": {
      "summary": "제주 전체: 절대보전지역 202,195,020㎡, 상대보전지역 14,540,120㎡",
      "absolute_m2": 202195020,
      "relative_m2": 14540120,
      "quote": "| 전체 | 합 계 | 214,489,437 | 216,735,140 | 증)2,245,703 || 절대보전지역 | 201,974,033 | 202,195,020 | 증)220,987 || 상대보전지역 | 12,515,404 | 14,540,120 | 증)2,024,716 |"
     },
     "udo": {
      "summary": "우도면: 절대보전지역 1,069,157㎡, 상대보전지역 15,870㎡. 이 고시에서 변동 없음",
      "absolute_m2": 1069157,
      "relative_m2": 15870,
      "quote": "| 우도면 | 소계 | 1,085,027 | 1,085,027 | - || 절대보전지역 | 1,069,157 | 1,069,157 | - || 상대보전지역 | 15,870 | 15,870 | - |"
     },
     "udo_first_designation": {
      "src": "N04a",
      "locator": "고시 제2019-116호의 절대‧상대보전지역 표",
      "summary": "우도면에 처음 지정된 고시. 기정 값이 없고 절대보전지역 1,069,452㎡, 상대보전지역 15,575㎡가 새로 생겼다. 합계는 지금과 같고 둘 사이의 배분만 295㎡ 다르다",
      "published": "2019-07-15",
      "quote": "| 우도면 | 소계 | - | 1,085,027 | 1,085,027 || 절대보전지역 | - | 1,069,452 | 1,069,452 || 상대보전지역 | - | 15,575 | 15,575 |"
     }
    }
   },
   "designation": {
    "authority": "도지사",
    "procedure": {
     "summary": "지정과 변경 모두 도의회의 동의가 필요하다",
     "locator": "제355조제1항",
     "quote": "이를 변경할 때에도 도의회의 동의를 받아야 한다"
    },
    "criteria": [
     {
      "id": "D1",
      "summary": "한라산국립공원, 오름, 계곡, 하천, 호소, 폭포, 도서, 해안, 연안, 용암동굴 등 자연경관이 뛰어난 지역",
      "locator": "제355조제1항제1호",
      "quote": "폭포ㆍ도서ㆍ해안ㆍ연안ㆍ용암동굴 등으로서 자연경관이 뛰어난 지역"
     },
     {
      "id": "D2",
      "summary": "수자원과 국가유산의 보존에 필요한 지역",
      "locator": "제355조제1항제2호",
      "quote": "수자원과 「국가유산기본법」 제3조에 따른 국가유산의 보존을 위하여 필요한 지역"
     },
     {
      "id": "D3",
      "summary": "야생동물의 서식지 또는 도래지",
      "locator": "제355조제1항제3호",
      "quote": "야생동물의 서식지 또는 도래지"
     },
     {
      "id": "D4",
      "summary": "생태학적으로 중요한 자연림지역",
      "locator": "제355조제1항제4호",
      "quote": "자연림지역으로서 생태학적으로 중요한 지역"
     },
     {
      "id": "D5",
      "summary": "그 밖에 도조례로 정하는 지역",
      "locator": "제355조제1항제5호",
      "quote": "그 밖에 자연환경의 보전을 위하여 도조례로 정하는 지역",
      "delegated_to": "O01",
      "detail": {
       "src": "O01",
       "locator": "조례 제2조제1항",
       "quote": "제355조제1항제5호에 따라 그 밖에 자연환경의 보전을 위하여 절대보전지역으로 지정할 수 있는 지역은 다음 각 호와 같다",
       "items": [
        {
         "summary": "멸종위기 야생식물의 군락지",
         "quote": "멸종위기 야생식물의 군락지"
        },
        {
         "summary": "지하수오염 취약성이 매우 높은 지역",
         "quote": "지하수오염 취약성이 매우 높은 지역"
        }
       ]
      }
     }
    ]
   },
   "validity": {
    "valid_from": null,
    "valid_until": null,
    "note": "기간이 정해진 규제가 아니다. 읽은 판본의 시행일은 2026-11-13이다. 제355조제1항에는 2023-05-16, 2023-07-11 개정 표시가 있다."
   },
   "enforcement_status": "in_force",
   "status_note": "법령정보센터에서 2026-11-22에 연 판본의 표기에 따른 것이다. 이후의 개정은 반영하지 않는다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "절대보전지역 안에서 지정 목적에 위배되는 행위",
     "locator": "제355조제3항 본문",
     "quote": "건축물의 건축, 인공 구조물과 그 밖의 시설의 설치, 토지의 형질변경, 토지의 분할, 공유수면의 매립, 수목의 벌채, 흙ㆍ돌의 채취, 도로의 신설 등과 이와 유사한 행위를 할 수 없다",
     "acts": [
      "건축물의 건축",
      "인공 구조물과 그 밖의 시설의 설치",
      "토지의 형질변경",
      "토지의 분할",
      "공유수면의 매립",
      "수목의 벌채",
      "흙·돌의 채취",
      "도로의 신설",
      "이와 유사한 행위"
     ],
     "conditions": []
    }
   ],
   "permit_exceptions": {
    "summary": "아래 행위는 도지사의 허가를 받으면 할 수 있다",
    "permit_authority": "도지사",
    "locator": "제355조제3항 단서",
    "quote": "도지사의 허가를 받은 경우에는 그러하지 아니하다",
    "items": [
     {
      "id": "E1",
      "summary": "국가 또는 제주자치도가 시행하는 등산로, 산책로, 임도, 도로, 공중화장실, 정자, 기상관측시설과 공원시설의 설치",
      "locator": "제355조제3항제1호",
      "quote": "국가 또는 제주자치도가 시행하는 등산로, 산책로, 임도, 도로, 공중화장실, 정자, 기상관측시설과 「자연공원법」에 따른 공원시설의 설치"
     },
     {
      "id": "E2",
      "summary": "산림경영계획으로 시행하는 사업 중 모두베기나 형질변경을 수반하지 않는 행위",
      "locator": "제355조제3항제2호",
      "quote": "모두 베기나 토지의 형질변경을 수반하지 아니하는 행위"
     },
     {
      "id": "E3",
      "summary": "학술적 조사·연구를 목적으로 하는 행위",
      "locator": "제355조제3항제3호",
      "quote": "학술적 조사ㆍ연구를 목적으로 하는 행위"
     },
     {
      "id": "E4",
      "summary": "지정 전에 지어진 기존 종교시설 경내에서의 증축·개축",
      "locator": "제355조제3항제4호",
      "quote": "절대보전지역 지정 전에 건축된 기존 종교시설 경내에서의 건축물 증축ㆍ개축 행위"
     },
     {
      "id": "E5",
      "summary": "자연자원의 원형을 훼손하거나 변형시키지 않는 범위에서 도조례로 정하는 행위",
      "locator": "제355조제3항제5호",
      "quote": "그 밖에 자연자원의 원형을 훼손하거나 변형시키지 아니하는 범위에서 도조례로 정하는 행위",
      "delegated_to": "O01",
      "detail": {
       "src": "O01",
       "locator": "조례 제6조",
       "quote": "절대보전지역 안에서 도지사의 허가를 받아 할 수 있는 행위는 다음 각 호와 같다",
       "item_count": 39,
       "tourism_relevant_note": "tourism_relevant 표시는 작성자가 관광·탐방 기획과 관련 있다고 본 호이며 검수하지 않았다",
       "items": [
        {
         "no": "1",
         "summary": "수도시설과 하수도의 설치",
         "quote": "「수도법」 제3조제17호에 따른 수도시설 및 「하수도법」 제2조제3호에 따른 하수도의 설치"
        },
        {
         "no": "2",
         "summary": "농어촌용수시설의 설치",
         "quote": "농어촌용수시설의 설치"
        },
        {
         "no": "3",
         "summary": "전선로의 설치와 전선로 주변 지장목의 가지치기",
         "quote": "전선로의 설치와 화재의 우려가 있는 전선로 주변 지장목의 가지치기"
        },
        {
         "no": "3의2",
         "summary": "신에너지·재생에너지 설비의 설치",
         "quote": "신에너지 및 재생에너지 설비의 설치"
        },
        {
         "no": "4",
         "summary": "정보통신 선로의 설치",
         "quote": "정보통신설비중 선로의 설치"
        },
        {
         "no": "5",
         "summary": "무선설비의 설치나 부대시설의 신·증축",
         "quote": "무선설비의 설치나 그 부대시설의 신ㆍ증축",
         "exclusion": {
          "summary": "오름에서는 할 수 없다",
          "quote": "보전지역 중 오름에서는 무선설비의 설치나 그 부대시설의 신ㆍ증축을 할 수 없다"
         }
        },
        {
         "no": "6",
         "summary": "국가유산의 보존·관리·활용을 위해 국가유산청장 또는 도지사의 허가를 받은 행위, 매장유산 발굴허가를 받은 행위",
         "quote": "국가유산청장 또는 도지사의 허가를 받은 행위이거나"
        },
        {
         "no": "6의2",
         "summary": "약식영향진단 결과 해당 없음으로 결정된 건설공사",
         "quote": "해당하지 않는 것으로 결정된 건설공사"
        },
        {
         "no": "7",
         "summary": "공원조성계획에 따른 공원사업의 시행",
         "quote": "공원조성계획에 의한 공원사업의 시행. 다만, 숙박시설은 제외한다",
         "tourism_relevant": true,
         "exclusion": {
          "summary": "숙박시설은 제외"
         }
        },
        {
         "no": "8",
         "summary": "지정 당시 건축물·시설물의 개축, 지정 당시 농림축수산업용 관리사·창고의 소규모 신·증축",
         "quote": "절대보전지역 지정 당시의 건축물ㆍ공작물 및 시설물의 개축"
        },
        {
         "no": "9",
         "summary": "항로표지의 설치",
         "quote": "항로표지의 설치"
        },
        {
         "no": "10",
         "summary": "군사시설의 설치",
         "quote": "군사시설의 설치"
        },
        {
         "no": "11",
         "summary": "자연환경보전·이용시설의 설치",
         "quote": "「자연환경보전법」 제38조에 따른 자연환경보전ㆍ이용시설의 설치",
         "tourism_relevant": true
        },
        {
         "no": "12",
         "summary": "지하수, 희귀 동식물, 보존자원 탐사를 위한 일시적 시설의 설치",
         "quote": "지하수와 희귀 동ㆍ식물 및 보존자원의 탐사를 위한 일시적인 시설의 설치"
        },
        {
         "no": "13",
         "summary": "지정 당시 유원지의 조성계획 시설(절대보전지역의 15퍼센트 이내)",
         "quote": "시설은 절대보전지역의 15퍼센트 이내에서 설치할 수 있다",
         "tourism_relevant": true
        },
        {
         "no": "14",
         "summary": "허용되는 시설 공사를 위한 임시가설건축물·공작물의 설치",
         "quote": "허용되는 시설관련공사를 위한 임시가설건축물 및 공작물의 설치"
        },
        {
         "no": "15",
         "summary": "3천300제곱미터 이하 토지에서 형질변경 없는 간벌",
         "quote": "토지형질변경이 수반되지 아니하는 입목ㆍ죽목의 간벌행위"
        },
        {
         "no": "16",
         "summary": "측량기준점표지의 설치",
         "quote": "측량기준점표지의 설치"
        },
        {
         "no": "17",
         "summary": "습지보전계획에 포함된 시설 또는 습지보전·이용시설의 설치",
         "quote": "습지보전ㆍ이용시설의 설치",
         "tourism_relevant": true
        },
        {
         "no": "18",
         "summary": "자연휴양림, 산림욕장, 숲길, 수목원의 조성",
         "quote": "자연휴양림, 같은 법 제20조에 따른 산림욕장 또는 같은 법 제23조에 따른 숲길의 조성에 따른 사업 시행",
         "tourism_relevant": true
        },
        {
         "no": "19",
         "summary": "채종림·시험림·산림유전자원보호구역·보호수 관리에 필요한 시설의 설치(국가 또는 지방자치단체 시행)",
         "quote": "보호수의 관리에 필요한 시설의 설치"
        },
        {
         "no": "20",
         "summary": "육상해수양식업·수산종자산업에 필요한 해수 취수·배수관로의 설치",
         "quote": "해수의 취수ㆍ배수관로의 설치"
        },
        {
         "no": "21",
         "summary": "사방사업의 시행, 산불 예방·진화 시설의 설치",
         "quote": "산불의 예방과 진화에 필요한 시설의 설치"
        },
        {
         "no": "22",
         "summary": "야생동물보호 시설의 설치, 산림생태계 교란 방지사업, 농작물 피해예방시설의 설치",
         "quote": "야생동물보호 관련사업을 위한 시설의 설치"
        },
        {
         "no": "23",
         "summary": "자연재해위험개선지구 정비사업과 재해복구계획의 수립·시행",
         "quote": "재해복구계획의 수립ㆍ시행"
        },
        {
         "no": "24",
         "summary": "하천공사와 유지·보수, 소하천 정비",
         "quote": "하천관리청의 하천공사 및 유지ㆍ보수"
        },
        {
         "no": "25",
         "summary": "연안정비사업에 따른 해안정비·보호사업, 해양동식물보호시설의 설치",
         "quote": "해안정비 및 보호사업의 실시나 해양동ㆍ식물보호시설의 설치",
         "tourism_relevant": true
        },
        {
         "no": "26",
         "summary": "자연환경을 현저히 훼손하지 않는 범위의 진입로 등 소로 개설, 개발사업 지구 안 도로·교량의 설치",
         "quote": "자연환경을 현저히 훼손하지 아니하는 범위에서 진입로 등 소로의 개설",
         "tourism_relevant": true
        },
        {
         "no": "27",
         "summary": "지정 해수욕장 구역 안 해수욕장시설의 설치, 개장 전 10일부터 폐장 후 10일까지 음식점·소매점용 가설건축물과 이동식 시설",
         "quote": "해수욕장시설 중 기본 및 기능시설과 지원시설 설치",
         "tourism_relevant": true,
         "period": {
          "summary": "가설건축물은 개장 전 10일부터 폐장 후 10일까지",
          "quote": "개장 전 10일부터 폐장 후 10일까지 음식점 및 소매점을 위한 가설건축물의 축조"
         }
        },
        {
         "no": "28",
         "summary": "산림자원의 조성·관리와 외래수종 제거를 위한 벌채",
         "quote": "외래수종제거를 위한 벌채사업"
        },
        {
         "no": "29",
         "summary": "전통사찰 보존 관련 허가를 받은 행위",
         "quote": "「전통사찰의 보존 및 지원에 관한 법률」 제9조의2제1항제1호에 따른 허가를 받은 행위"
        },
        {
         "no": "30",
         "summary": "가스배관시설",
         "quote": "가스공급시설 중 가스배관시설"
        },
        {
         "no": "31",
         "summary": "국가가 시행하는 국립묘지의 설치",
         "quote": "국가가 시행하는 국립묘지의 설치"
        },
        {
         "no": "32",
         "summary": "내수면어업 시설",
         "quote": "내수면어업의 설치"
        },
        {
         "no": "33",
         "summary": "공유수면 점용·사용허가를 받은 특정 사업",
         "quote": "공유수면의 점용ㆍ사용허가를 받은 행위. 다만, 화장실ㆍ샤워실 외의 건축물은 제외한다",
         "tourism_relevant": true,
         "exclusion": {
          "summary": "화장실·샤워실 외의 건축물은 제외"
         }
        },
        {
         "no": "34",
         "summary": "해안경계작전에 필요한 경계시설의 설치",
         "quote": "해안경계작전에 필요한 경계시설 설치"
        },
        {
         "no": "35",
         "summary": "국가지점번호 표기 시설물의 설치",
         "quote": "국가지점번호를 표기한 시설물의 설치"
        },
        {
         "no": "36",
         "summary": "소방용수시설, 소방·구조·구급 활동에 필요한 시설의 설치",
         "quote": "소방활동에 필요한 시설"
        },
        {
         "no": "37",
         "summary": "높이 5미터 이하의 4·3 위령탑, 유적지 해안침식 방지 시설, 상징조형물과 안내표지판",
         "quote": "높이 5미터 이하의 위령탑"
        }
       ]
      }
     }
    ]
   },
   "grandfathering": {
    "summary": "지정 당시 이미 인가·허가·승인을 받아 착수한 공사나 사업은 도지사의 허가 없이 계속할 수 있다",
    "locator": "제355조제4항",
    "quote": "도지사의 허가를 받지 아니하고 그 공사 또는 사업을 계속 시행할 수 있다"
   },
   "delegations": [
    {
     "to": "O01",
     "document": "제주특별자치도 보전지역 관리에 관한 조례",
     "text_read": true,
     "basis": {
      "src": "O01",
      "locator": "조례 제1조",
      "quote": "조례로 정하도록 위임한 절대보전지역ㆍ상대보전지역ㆍ관리보전지역의 관리"
     },
     "matters": [
      {
       "law": "제355조제1항제5호",
       "ordinance": "제2조제1항",
       "filled_in": "designation.criteria[D5].detail"
      },
      {
       "law": "제355조제2항",
       "ordinance": "제4조",
       "filled_in": "target_area.notice_requirements"
      },
      {
       "law": "제355조제3항제5호",
       "ordinance": "제6조",
       "filled_in": "permit_exceptions.items[E5].detail"
      },
      {
       "law": "제355조제3항(허가 절차)",
       "ordinance": "제8조",
       "filled_in": "permit_procedure"
      },
      {
       "law": "제358조의2제3항",
       "ordinance": "제17조",
       "filled_in": "penalties[X2].procedure"
      }
     ]
    }
   ],
   "penalties": [
    {
     "id": "X1",
     "violation": "절대보전지역에서 제355조제3항을 위반한 행위",
     "type": "형벌",
     "summary": "2년 이하의 징역 또는 2천만원 이하의 벌금",
     "imprisonment_max_years": 2,
     "fine_max_krw": 20000000,
     "locator": "제473조제2항제1호",
     "quote": "다음 각 호의 어느 하나에 해당하는 자는 2년 이하의 징역 또는 2천만원 이하의 벌금에 처한다",
     "applies_quote": {
      "quote": "절대보전지역에서 제355조제3항을 위반한 행위를 한 자"
     }
    },
    {
     "id": "X2",
     "violation": "제355조제3항을 위반한 행위",
     "type": "원상회복 명령",
     "summary": "도지사가 기간을 정해 원상회복을 명할 수 있고, 이행하지 않으면 대집행할 수 있다",
     "locator": "제358조의2제1항·제2항",
     "quote": "일정한 기간을 정하여 원상회복을 명할 수 있다",
     "follow_up": {
      "quote": "「행정대집행법」에 따라 대집행할 수 있다"
     },
     "procedure": {
      "src": "O01",
      "locator": "조례 제17조",
      "summary": "별표 5의2의 이행기간을 정해 서면으로 통지한다. 부득이한 사유가 있으면 기간이 끝나기 5일 전까지 연장을 신청할 수 있고 1회에 한해 연장된다",
      "quote": "별표 5의2에 따른 원상회복 이행기간을 정하여",
      "extension": {
       "quote": "1회에 한정하여 그 기간을 연장할 수 있다"
      },
      "periods": {
       "src": "O01-A5-2",
       "locator": "조례 별표 5의2",
       "needs_table_check": true,
       "note": "기간과 세부 구분의 짝은 표의 칸 안에 적힌 순서로 맞춘 것이다. 추출한 글에는 행 구분이 남지 않으므로 원본 표로 확인해야 한다.",
       "items": [
        {
         "act": "건축물, 인공 구조물과 그 밖의 시설의 설치나 이와 유사한 행위",
         "quote": "1. 건축물, 인공 구조물과 그 밖의 시설의 설치나 이와 유사한 행위",
         "cases": [
          {
           "summary": "연면적 100제곱미터 이하이고 콘크리트·철근을 쓰지 않은 건축물·공작물의 신축·증축",
           "months": 3,
           "quote": "가. 연면적이 100제곱미터 이하로서 콘크리트 및 철근이 사용되지 않은 건축물 또는 공작물의 신축 또는 증축"
          },
          {
           "summary": "연면적 100제곱미터 초과 또는 콘크리트·철근을 쓴 건축물·공작물의 신축·증축",
           "months": 6,
           "quote": "나. 연면적이 100제곱미터를 초과하거나 콘크리트 또는 철근이 사용된 건축물 또는 공작물의 신축 또는 증축"
          }
         ],
         "periods": {
          "quote": "3개월 / 6개월"
         }
        },
        {
         "act": "토지의 형질변경(공유수면 매립), 토지의 분할, 도로의 신설이나 이와 유사한 행위",
         "quote": "2. 토지의 형질변경(공유수면 매립), 토지의 분할, 도로의 신설이나 이와 유사한 행위",
         "cases": [
          {
           "summary": "전체 면적 100제곱미터 이하",
           "months": 3,
           "quote": "가. 전체 면적이 100제곱미터 이하"
          },
          {
           "summary": "전체 면적 100제곱미터 초과",
           "months": 6,
           "quote": "나. 전체 면적이 100제곱미터 초과"
          }
         ]
        },
        {
         "act": "수목의 벌채나 이와 유사한 행위",
         "quote": "3. 수목의 벌채나 이와 유사한 행위",
         "cases": [
          {
           "summary": "전체 면적 100제곱미터 이하",
           "months": 3
          },
          {
           "summary": "전체 면적 100제곱미터 초과",
           "months": 6
          }
         ]
        },
        {
         "act": "흙·돌 등의 채취나 이와 유사한 행위",
         "quote": "4. 흙ㆍ돌 등의 채취나 이와 유사한 행위",
         "cases": [
          {
           "summary": "채취·채굴량 100세제곱미터 이하",
           "months": 2,
           "quote": "가. 채취 또는 채굴량이 100세제곱미터 이하"
          },
          {
           "summary": "100세제곱미터 초과 200세제곱미터 이하",
           "months": 4,
           "quote": "나. 채취 또는 채굴량이 100세제곱미터 초과 200세제곱미터 이하"
          },
          {
           "summary": "200세제곱미터 초과",
           "months": 6,
           "quote": "다. 채취 또는 채굴량이 200세제곱미터 초과"
          }
         ],
         "periods": {
          "quote": "2개월 / 4개월 / 6개월"
         }
        }
       ]
      }
     }
    }
   ],
   "related": [
    {
     "relation": "준용",
     "note": "상대보전지역에 제355조제2항·제4항이 준용된다(제356조제3항). 제356조 본문은 이 카드의 원문 파일에 없다."
    }
   ],
   "open_questions": [
    "'이와 유사한 행위'의 범위. 탐방로 밖 출입, 야영, 드론 비행 같은 관광 활동이 여기에 드는지는 문언만으로 판단하지 않는다.",
    "조례 제6조의 39개 호는 모두 시설의 설치나 사업의 시행에 관한 것으로 읽었다. 시설을 설치하지 않는 탐방·해설 프로그램을 직접 다루는 호는 찾지 못했다. 이런 활동에 허가가 필요한지는 소관 부서 확인이 필요하다.",
    "허가의 판단 기준. 조례 제8조는 서류와 처리 기간만 정한다.",
    "별표 5의2의 이행기간과 세부 구분의 짝은 칸 안의 순서로 맞춘 것이다. 원본 표로 확인이 필요하다. 별지 서식은 읽지 않았다.",
    "조례 제6조 각 호가 인용하는 개별 법령 조문은 읽지 않았다. 호의 요약은 조례 문언만 옮긴 것이다.",
    "우도면의 절대보전지역 1,069,157㎡가 어느 필지인지. 지형도면이 있어야 안다."
   ],
   "additional_sources": [
    {
     "source_id": "O01",
     "document": "제주특별자치도 보전지역 관리에 관한 조례",
     "version": "시행 2025-12-31, 제주특별자치도조례 제4212호(2025-12-31 일부개정)",
     "version_check": "법령정보센터 연혁 목록의 첫 항목과 같은 판본이다(2026-11-22 관측)",
     "provisions": [
      "제1조",
      "제2조제1항",
      "제4조",
      "제6조",
      "제8조",
      "제17조"
     ],
     "url": "https://www.law.go.kr/자치법규/제주특별자치도보전지역관리에관한조례",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/ordinances/jeju-conservation-area-ordinance.txt",
     "text_sha256": "856e4f2c52c8d05b07ab6f1f59ca4dfca8bfd0a47fc394b1379615a4670ee31c"
    },
    {
     "source_id": "N04",
     "document": "제주특별자치도고시 제2025-180호(관리보전지역 해제 및 절대‧상대보전지역 지정, 지형도면 고시)",
     "published": "2025-07-25",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/notices/N_62647.txt",
     "text_sha256": "b86291de7a5f2f63b001aae87c6e88eda1788a6bfae96e2603694a5fed614375"
    },
    {
     "source_id": "N04a",
     "document": "제주특별자치도고시 제2019-116호(절대‧상대‧관리 보전지역 결정(변경) 및 지형도면 고시)",
     "published": "2019-07-15",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/notices/N_35966.txt",
     "text_sha256": "d3d6d24e0446da3bc0bb3ee3279ac0402be961ccf909145184ecc9d2c3534eb8"
    },
    {
     "source_id": "O01-A5-2",
     "document": "제주특별자치도 보전지역 관리에 관한 조례 별표 5의2(원상회복 이행기간)",
     "version": "시행 2025-12-31 판본의 별표",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/annexes/O01/22708261.txt",
     "text_sha256": "79cf7e80cbdc380df78ed7c5ed494cad0e270001a1d6554062ccdc94074c23e1"
    }
   ],
   "permit_procedure": {
    "src": "O01",
    "locator": "조례 제8조",
    "application": {
     "summary": "별지 제1호서식의 신청서에 토지 소유권·사용권 증명 서류, 공사·사업 관련 도서, 설계도서, 위해방지·환경오염방지·경관·조경 설계도서, 현황측량성과도 등을 붙여 낸다",
     "quote": "신청서를 제출하여 도지사의 허가를 받아야 한다"
    },
    "processing": {
     "summary": "특별한 사유가 없으면 5일 이내에 허가 또는 불허가 처분을 한다. 심의나 관계기관 협의 기간은 빼고 센다",
     "days": 5,
     "quote": "특별한 사유가 없는 한 5일 이내"
    },
    "refusal": {
     "summary": "불허가 시 사유를 서면으로 알린다",
     "quote": "불허가 처분 사유를 서면으로 알려야 한다"
    }
   }
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-beach-conduct-rules",
   "place_types": [
    "coast-sea"
   ],
   "title": "해수욕장에서의 준수사항(금지행위)과 이용 제한",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "JL04",
    "document": "해수욕장의 이용 및 관리에 관한 법률",
    "version": "조문 시행일 2026-07-01(수집본), 법률 제21519호(2026-03-31 일부개정)",
    "provisions": [
     "제2조",
     "제22조",
     "제23조",
     "제28조",
     "제47조"
    ],
    "url": "https://www.law.go.kr/법령/해수욕장의이용및관리에관한법률",
    "retrieved_at": "2026-11-23",
    "local_text": ".local/cards-src/jeju-beach-conduct-rules/JL04.txt",
    "text_sha256": "61740f30969f2a45524da915dc3a2823c7353b133a4ffbf51eaad34ca2433fd1"
   },
   "additional_sources": [
    {
     "source_id": "JO11",
     "document": "제주특별자치도 해수욕장의 이용 및 관리에 관한 조례",
     "version": "조문 시행일 2026-08-07(수집본), 제주특별자치도조례 제4348호(2026-08-07 일부개정)",
     "provisions": [
      "제2조",
      "제10조"
     ],
     "retrieved_at": "2026-11-23",
     "local_text": ".local/cards-src/jeju-beach-conduct-rules/JO11.txt",
     "text_sha256": "2f7e887cf4de252d4b7f78fcf1c28867eba6b791dc6efdd786710dd04a68c192"
    }
   ],
   "legal_basis": {
    "locator": "「해수욕장의 이용 및 관리에 관한 법률」 제22조제1항",
    "quote": "누구든지 해수욕장에서 다음 각 호에 해당하는 행위를 하여서는 아니 된다",
    "provisions": [
     {
      "src": "JL04",
      "provision": "법 제2조제6호",
      "summary": "관리청은 해수욕장이 있는 지역을 관할하는 특별자치도지사 또는 시장·군수·구청장이다",
      "quote": "해수욕장이 소재한 지역을 관할하는 특별자치도지사 또는 시장ㆍ군수ㆍ구청장"
     },
     {
      "src": "JO11",
      "provision": "조례 제10조",
      "summary": "도지사는 준수사항을 위반한 이용자에게 이용 금지나 퇴장을 명할 수 있다",
      "quote": "해수욕장 이용을 금지 또는 퇴장을 명할 수 있다"
     }
    ]
   },
   "obligation_type": "금지",
   "target_activity": "지정 해수욕장에서의 무허가 상행위·시설물 설치, 지정된 장소 밖의 취사·야영·해수욕, 차마 진입, 꽃불놀이, 흡연, 채취 등",
   "target_area": {
    "type": "designated",
    "value": "법 제6조에 따라 지정·고시된 해수욕장",
    "resolvable_from_text": false,
    "note": "해수욕장은 지정·고시된 구역(수역과 육역)이다. 제주의 지정 해수욕장 목록과 구역은 받지 않았다. 지정되지 않은 해변에는 이 카드가 적용되지 않는다.",
    "locator": "법 제2조제1호",
    "quote": "제6조에 따라 지정ㆍ고시된 구역을 말한다"
   },
   "validity": {
    "valid_from": null,
    "valid_until": null,
    "note": "법률과 조례의 조문이라 기간이 없다. 일부 호는 개장기간·개장시간에만 적용된다(R1-6, R1-10)."
   },
   "enforcement_status": "in_force",
   "status_note": "조문은 시행 중이다. '지정된 장소', 개장기간과 개장시간은 관리청이 정해 알리는데, 올해의 고지는 받지 않았다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "해수욕장에서 누구에게나 금지되는 행위",
     "locator": "법 제22조제1항",
     "quote": "누구든지 해수욕장에서 다음 각 호에 해당하는 행위를 하여서는 아니 된다",
     "acts": [
      "무허가 상행위",
      "시설물 무단 설치",
      "쓰레기 투기",
      "지정된 장소 밖의 취사·야영",
      "지정된 장소·시간 밖의 해수욕",
      "차마 진입",
      "꽃불놀이",
      "금연구역 흡연",
      "무선 동력 기구 조종",
      "토석·모래 채취",
      "시설 훼손"
     ],
     "conditions": [
      {
       "id": "R1-1",
       "summary": "관리청의 허가를 받지 않은 상행위 또는 지정된 장소 밖에서의 상행위",
       "quote": "관리청의 허가를 받지 아니한 상행위 또는 지정된 장소 밖에서의 상행위"
      },
      {
       "id": "R1-2",
       "summary": "피서용품 대여영업 허가를 받은 자가 허가구역 밖에서 이용객의 자기 소유 피서용품 설치·이용을 방해하는 행위",
       "quote": "해수욕장 이용객의 자기 소유 피서용품의 정당한 설치나 이용을 방해하는 행위"
      },
      {
       "id": "R1-3",
       "summary": "관리청의 허가 없이 시설물을 설치하는 행위",
       "quote": "관리청의 허가를 받지 아니하고 시설물을 설치하는 행위"
      },
      {
       "id": "R1-4",
       "summary": "지정된 장소가 아닌 곳에 쓰레기를 버리는 등 환경을 오염시키는 행위",
       "quote": "지정된 장소가 아닌 곳에 쓰레기를 버리는 등 해수욕장의 환경을 오염시키는 행위"
      },
      {
       "id": "R1-5",
       "summary": "지정된 장소가 아닌 곳에서 취사 또는 야영을 하는 행위",
       "quote": "지정된 장소가 아닌 곳에서 취사 또는 야영을 하는 행위"
      },
      {
       "id": "R1-6",
       "summary": "개장기간 중 지정된 장소 밖에서 해수욕을 하거나 지정된 시간 외에 바다에 들어가는 행위",
       "quote": "개장기간 중 지정된 장소 밖에서 해수욕을 하거나 지정된 시간 이외에 바다에 들어가는 행위"
      },
      {
       "id": "R1-7",
       "summary": "조례로 차마의 출입을 허용한 구역이 아닌 구역에 차마를 진입시키는 행위",
       "quote": "차마의 출입을 허용한 구역이 아닌 구역에 차마를 진입시키는 행위"
      },
      {
       "id": "R1-8",
       "summary": "조례로 정하는 장소와 시간 외에 장난감용 꽃불로 놀이를 하는 행위",
       "quote": "장난감용 꽃불로 놀이를 하는 행위",
       "exclusions": [
        {
         "summary": "관리청의 허가를 받은 경우는 제외",
         "quote": "다만, 관리청의 허가를 받은 경우에는 그러하지 아니하다"
        }
       ]
      },
      {
       "id": "R1-9",
       "summary": "금연구역에서 흡연하는 행위",
       "quote": "지정된 금연구역에서 흡연하는 행위"
      },
      {
       "id": "R1-10",
       "summary": "관리청의 허가 없이 개장시간 중 백사장에서 무선으로 동력 기구를 조종하는 행위",
       "quote": "관리청의 허가를 받지 아니하고 개장시간 중 백사장에서 무선으로 동력 기구를 조종하는 행위"
      },
      {
       "id": "R1-11",
       "summary": "관리청의 허가 없이 토석·자갈·몽돌 또는 모래를 채취하는 행위",
       "quote": "관리청의 허가를 받지 아니하고 토석ㆍ자갈ㆍ몽돌 또는 모래를 채취하는 행위"
      },
      {
       "id": "R1-12",
       "summary": "해수욕장시설을 훼손하는 행위",
       "quote": "해수욕장시설을 훼손하는 행위"
      },
      {
       "id": "R1-13",
       "summary": "그 밖에 조례로 정하는 행위",
       "quote": "그 밖에 해수욕장의 이용ㆍ관리에 중대한 지장을 초래할 수 있는 행위로서 특별자치도ㆍ시ㆍ군ㆍ구의 조례로 정하는 행위"
      }
     ]
    },
    {
     "id": "R2",
     "scope": "관리청이나 해양경찰서장이 금지·제한한 해수욕장 이용",
     "locator": "법 제28조제1항·제3항·제5항",
     "quote": "해수욕장의 전부 또는 일부에 대하여 그 이용을 금지하거나 제한할 수 있다",
     "acts": [
      "금지·제한된 해수욕장 이용",
      "금지된 물놀이"
     ],
     "conditions": [
      {
       "id": "R2-사유",
       "summary": "유해물질 유입, 유해생물 출현, 기상악화 등 대통령령으로 정하는 사유가 생긴 경우",
       "quote": "유해물질의 유입, 유해생물의 출현, 기상악화 등 대통령령으로 정하는 사유가 발생한 경우"
      },
      {
       "id": "R2-해경",
       "summary": "관할 해양경찰서장은 물놀이가 적절하지 않다고 인정하면 금지하거나 제한할 수 있다",
       "quote": "해수면에서의 물놀이가 적절하지 아니하다고 인정하는 때에는 이를 금지하거나 제한할 수 있다"
      },
      {
       "id": "R2-공지",
       "summary": "관리청은 금지·제한과 해제를 공보나 인터넷 홈페이지로 알려야 한다",
       "quote": "지체 없이 특별자치도ㆍ시ㆍ군ㆍ구의 공보 또는 인터넷 홈페이지 등을 통하여 알려야 한다"
      }
     ]
    }
   ],
   "measures": {
    "locator": "법 제22조제2항·제3항, 제23조제1항, 조례 제10조",
    "items": [
     {
      "summary": "관리청은 준수사항을 적은 안내판을 이용자가 쉽게 볼 수 있는 곳에 설치해야 한다",
      "quote": "제1항 각 호의 내용이 포함된 안내판을 해수욕장 이용자가 쉽게 볼 수 있는 장소에 설치하여야 한다"
     },
     {
      "summary": "위반한 자에게 원상회복, 시설물 제거, 행위중지를 명할 수 있다",
      "quote": "원상회복, 시설물 등의 제거 또는 행위중지를 명할 수 있으며"
     },
     {
      "src": "JO11",
      "summary": "도지사는 준수사항을 위반한 이용자에게 이용 금지나 퇴장을 명할 수 있다",
      "quote": "해수욕장 이용을 금지 또는 퇴장을 명할 수 있다"
     },
     {
      "src": "JO11",
      "summary": "도지사는 개장기간과 개장시간을 도보와 인터넷 홈페이지 등으로 알리고 잘 보이는 곳에 게시해야 한다",
      "quote": "제주특별자치도보 및 제주특별자치도 인터넷홈페이지 등을 통하여 고지하고, 여러 사람이 잘 볼 수 있는 곳에 게시하여야 한다"
     }
    ]
   },
   "penalties": [
    {
     "id": "X1",
     "violation": "제22조제1항 각 호의 행위(R1)",
     "type": "과태료",
     "summary": "10만원 이하의 과태료",
     "amount_krw_max": 100000,
     "locator": "법 제47조제3항",
     "quote": "제22조제1항 각 호의 어느 하나에 해당하는 행위를 한 자에게는 10만원 이하의 과태료를 부과한다"
    }
   ],
   "related": [
    {
     "relation": "같은 유형의 다른 규제",
     "card_id": "jeju-fishing-control-zones-2022-233",
     "note": "낚시통제구역"
    },
    {
     "relation": "해양도립공원과 겹칠 수 있음",
     "card_id": "jeju-natural-park-prohibited-acts",
     "note": "해수욕장이 도립공원 구역 안이면 자연공원법의 금지행위도 본다"
    }
   ],
   "open_questions": [
    "조례 12개 조 가운데 차마 출입 허용 구역(R1-7), 꽃불놀이의 장소와 시간(R1-8), 조례로 정하는 행위(R1-13)를 정한 조문을 찾지 못했다('차마', '꽃불'이 든 조문이 없다). 그 경우 R1-7과 R1-8이 어떻게 적용되는지는 문언만으로 판단하지 않는다. 시행규칙은 읽지 않았다.",
    "제주의 지정 해수욕장 목록과 구역, 올해의 개장기간·개장시간, '지정된 장소'는 받지 않았다.",
    "법 제28조제1항의 '대통령령으로 정하는 사유'(시행령)는 읽지 않았다.",
    "제26조(물놀이구역에서의 수상레저기구 운용, 100만원 이하의 과태료)는 이 카드에 옮기지 않았다.",
    "과태료는 대통령령으로 정하는 바에 따라 관리청이 부과한다(제47조제4항). 위반 행위별 금액 기준은 읽지 않았다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-fishing-control-zones-2022-233",
   "place_types": [
    "coast-sea"
   ],
   "title": "제주특별자치도 낚시통제구역",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "JN-2022-233",
    "document": "제주특별자치도 고시 제2022-233호",
    "published": "2022-10-17",
    "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
    "retrieved_at": "2026-11-23",
    "local_text": ".local/notices/N_50033.txt",
    "text_sha256": "32f4605e2ea8d251a0401d07bc284b0b5a8a33dc5c334aae9e49716eb41eca23"
   },
   "additional_sources": [
    {
     "source_id": "JL07",
     "document": "낚시 관리 및 육성법",
     "provisions": [
      "제6조",
      "제55조"
     ],
     "version": "조문 시행일 2025-06-21(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-fishing-control-zones-2022-233/JL07.txt",
     "text_sha256": "e2f3c6bb454eb15db880bd2608e584feb0a936ddf49a3efec0ddb10b94df7401"
    },
    {
     "source_id": "JO13",
     "document": "제주특별자치도 낚시통제구역 지정 및 운영에 관한 조례",
     "provisions": [
      "제4조"
     ],
     "version": "조문 시행일 2022-11-23(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-fishing-control-zones-2022-233/JO13.txt",
     "text_sha256": "2dead239777d0723e55c269ad00cf799e2d7d9c570a06a6249cde0de1cd86fad"
    }
   ],
   "legal_basis": {
    "locator": "고시 전문",
    "quote": "「낚시 관리 및 육성법」제6조 및 「제주특별자치도 낚시통제구역 지정 및 운영에 관한 조례」제4조에 따라",
    "provisions": [
     {
      "src": "JL07",
      "provision": "「낚시 관리 및 육성법」 제6조제1항",
      "summary": "수생태계와 수산자원의 보호, 낚시인의 안전사고 예방 등을 위해 낚시통제구역을 지정·고시할 수 있다",
      "quote": "일정한 지역을 낚시통제구역으로 지정하여 고시할 수 있다"
     },
     {
      "src": "JO13",
      "provision": "「낚시통제구역 지정 및 운영에 관한 조례」 제4조",
      "quote": "제4조(낚시통제구역의 지정 절차)"
     }
    ]
   },
   "obligation_type": "금지",
   "target_activity": "낚시통제구역에서의 낚시",
   "target_area": {
    "type": "named_places",
    "value": "낚시통제구역 10곳",
    "resolvable_from_text": true,
    "note": "이름, 위치, 면적이 고시의 표에 있다. 경계 도형은 없다.",
    "locator": "1.",
    "quote": "계 10개소",
    "areas": [
     {
      "name": "화도(대관탈) 동쪽여 및 끝여",
      "location": "제주시 추자면",
      "quote": "화도(대관탈) 동쪽여 및 끝여"
     },
     {
      "name": "화도(대관탈) 마당여",
      "location": "제주시 추자면",
      "quote": "화도(대관탈) 마당여"
     },
     {
      "name": "해암서(작은관탈) 및 부속여",
      "location": "제주시 추자면",
      "quote": "해암서(작은관탈) 및 부속여"
     },
     {
      "name": "절명이",
      "location": "제주시 추자면",
      "quote": "절명이"
     },
     {
      "name": "절명이 고구마여 및 끝여",
      "location": "제주시 추자면",
      "quote": "절명이 고구마여 및 끝여"
     },
     {
      "name": "직구 서쪽벽",
      "location": "제주시 추자면",
      "quote": "직구 서쪽벽"
     },
     {
      "name": "도두항동방파제 입구 갯바위",
      "location": "제주시 도두1동",
      "quote": "도두항동방파제 입구 갯바위"
     },
     {
      "name": "섭이여",
      "location": "차귀도~수월봉 사이",
      "quote": "섭이여"
     },
     {
      "name": "홀애미여",
      "location": "서귀포 가파도 서쪽",
      "quote": "홀애미여"
     },
     {
      "name": "형제섬 주변 홍합여",
      "location": "서귀포시 안덕면 사계리",
      "quote": "형제섬 주변 홍합여"
     }
    ]
   },
   "validity": {
    "valid_from": "2022-10-17",
    "valid_until": null,
    "until": "연중, 종료일 없음",
    "locator": "3., 4.",
    "quote": "3. 낚시통제구역의 통제기간 : 연중"
   },
   "enforcement_status": "in_force",
   "status_note": "기한이 없다. 지정 해제나 변경 고시가 나왔는지 확인해야 한다. 2026-11-23에 받은 게시판 목록에는 이 고시 뒤의 낚시통제구역 고시가 없었다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "낚시통제구역 10곳",
     "locator": "5.",
     "quote": "낚시통제구역에서 낚시를 한 자에게는 300만원 이하의 과태료 부과",
     "acts": [
      "낚시"
     ],
     "conditions": []
    }
   ],
   "penalties": [
    {
     "id": "X1",
     "violation": "낚시통제구역에서 낚시",
     "type": "과태료",
     "amount_krw_max": 3000000,
     "locator": "5.",
     "quote": "300만원 이하의 과태료 부과",
     "law": {
      "src": "JL07",
      "locator": "제55조제1항제1호",
      "quote": "제6조제1항에 따라 지정ㆍ고시한 낚시통제구역에서 낚시를 한 자"
     }
    }
   ],
   "open_questions": [
    "구역의 정확한 범위. 고시의 표에는 이름, 인근 지번, 면적만 있다.",
    "조례 제4조의 지정 절차 본문은 제목만 인용했다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-gotjawal-protection-area",
   "place_types": [
    "forest-wetland"
   ],
   "title": "곶자왈 보호지역(지정 근거. 조례에 행위제한 조문 없음)",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "L01",
    "document": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법",
    "version": "조문 시행일 2026-11-13(수집본), 법률 제21640호(2026-05-12 타법개정)",
    "provisions": [
     "제354조"
    ],
    "url": "https://www.law.go.kr/법령/제주특별자치도설치및국제자유도시조성을위한특별법",
    "retrieved_at": "2026-11-22",
    "local_text": ".local/cards-src/jeju-gotjawal-protection-area/L01.txt",
    "text_sha256": "5303d83caa2bf191508e6dfd7520b6704e73567f470eed60f65413e77fcf243f"
   },
   "additional_sources": [
    {
     "source_id": "JO01",
     "document": "제주특별자치도 곶자왈 보전 및 관리 조례",
     "version": "조문 시행일 2026-08-07(수집본), 제주특별자치도조례 제4348호(2026-08-07 일부개정)",
     "provisions": [
      "제2조",
      "제4조",
      "제8조",
      "제9조",
      "제10조",
      "제14조"
     ],
     "retrieved_at": "2026-11-23",
     "local_text": ".local/cards-src/jeju-gotjawal-protection-area/JO01.txt",
     "text_sha256": "8eb71e58c11beea4b7bdf104f29d5719e1b8974700d52a696e4d6cbbfa882af5"
    },
    {
     "source_id": "JO01-A",
     "document": "제주특별자치도 곶자왈 보전 및 관리 조례 별표(곶자왈 보호지역의 지정 대상지역)",
     "version": "시행 2026-08-07 판본의 별표",
     "retrieved_at": "2026-11-23",
     "local_text": ".local/annexes/JO01/22955695.txt",
     "text_sha256": "cd2d685d02706a48ffb77322af52e563259b5e2129c06aa708050d04913f4fa7"
    }
   ],
   "legal_basis": {
    "locator": "제주특별법 제354조제3항",
    "quote": "도지사는 곶자왈 중 특별히 보전할 가치가 있는 지역을 도조례로 정하는 바에 따라 곶자왈 보호지역으로 지정하여 그 보호에 필요한 조치를 할 수 있다",
    "provisions": [
     {
      "src": "L01",
      "provision": "제주특별법 제354조제1항",
      "summary": "곶자왈은 용암류가 만든 불규칙한 암괴지대로 숲과 덤불 등 다양한 식생을 이루는 곳이다",
      "quote": "제주도 화산활동 중 분출한 용암류가 만들어낸 불규칙한 암괴지대로서 숲과 덤불 등 다양한 식생을 이루는 곳"
     },
     {
      "src": "JO01",
      "provision": "조례 제2조제2호",
      "summary": "곶자왈 보호지역은 도지사가 지정·고시하는 지역이다",
      "quote": "곶자왈 중 특별히 보호할 필요가 있다고 인정되어 제주특별자치도지사(이하 “도지사”라 한다)가 지정ㆍ고시하는 지역을 말한다"
     }
    ]
   },
   "obligation_type": "지정 근거(조례에 행위제한·벌칙 조문 없음)",
   "target_activity": "곶자왈 보호지역의 지정과, 곶자왈 지역에서의 이용행위",
   "target_area": {
    "src": "JO01",
    "type": "designated",
    "value": "도지사가 지정·고시하는 곶자왈 보호지역",
    "resolvable_from_text": false,
    "note": "보호지역은 지정 고시와 지형도면으로 정해진다. 지정 고시는 찾지 못했다.",
    "locator": "조례 제8조제1항",
    "quote": "별표에 해당하는 지역으로서 특별히 보전할 가치가 있는 지역을 보호지역으로 지정할 수 있다"
   },
   "designation": {
    "authority": "도지사",
    "status": "지정 고시를 찾지 못함",
    "procedure": {
     "src": "JO01",
     "summary": "지역주민의 의견을 듣고 도의회의 동의를 거쳐, 지정·변경·해제 내역과 지형도면, 사유를 고시한다",
     "locator": "조례 제10조",
     "quote": "지역주민의 의견을 들은 후 도의회의 동의를 거쳐 다음 각 호의 사항을 고시하여야 한다"
    },
    "criteria": [
     {
      "id": "D1",
      "src": "JO01-A",
      "summary": "생태적 요소: 멸종위기야생식물·보호야생식물·천연기념물 군락지, 희귀·특산식물 군락지, 자연림, 고밀수림 지역, 멸종위기야생동물·천연기념물 서식지, 철새도래지",
      "locator": "조례 별표",
      "quote": "멸종위기야생식물 군락지"
     },
     {
      "id": "D2",
      "src": "JO01-A",
      "summary": "지질적 요소: 동굴, 숨골, 용암함몰지, 용암도랑, 튜물러스, 습지 등 특이 지형·지질 분포지역",
      "locator": "조례 별표",
      "quote": "용암함몰지"
     },
     {
      "id": "D3",
      "src": "JO01-A",
      "summary": "역사문화적 요소: 농경유적, 수렵유적, 생활유적, 신앙유적 등의 소재지역",
      "locator": "조례 별표",
      "quote": "농경유적"
     }
    ]
   },
   "validity": {
    "valid_from": null,
    "valid_until": null,
    "note": "법률과 조례의 조문이라 기간이 없다."
   },
   "enforcement_status": "in_force",
   "status_note": "조문은 시행 중이다. 그러나 조례 19개 조에는 출입, 채취 같은 행위를 제한하는 조문과 벌칙·과태료 조문이 없다(조문에서 '금지', '제한', '과태료', '벌칙'을 찾아 확인). 보호지역이 실제로 지정·고시됐는지도 확인하지 못했다. 이 카드로는 곶자왈에서 무엇이 금지되는지 답할 수 없다.",
   "duties": {
    "src": "JO01",
    "locator": "조례 제4조제2항",
    "note": "노력 의무다. 위반에 대한 벌칙은 조례에 없다.",
    "items": [
     {
      "summary": "곶자왈 지역에서 이용행위를 할 때는 자연환경자원, 역사문화적자원, 자연경관을 보전하도록 적극 노력해야 한다",
      "quote": "곶자왈 지역에서 이용행위를 할 경우에는 자연환경자원과 역사문화적자원 및 자연경관을 보전하기 위해 적극 노력하여야 한다"
     }
    ]
   },
   "other_provisions": {
    "src": "JO01",
    "items": [
     {
      "summary": "보호지역은 가치를 잃거나 보전할 필요가 없어지면 해제하거나 축소·변경할 수 있다",
      "locator": "조례 제9조",
      "quote": "지정을 해제하거나 그 지역을 축소ㆍ변경할 수 있다"
     },
     {
      "summary": "도유지 가운데 보호지역으로 지정된 보존용 재산은 보존용 외의 목적으로 매각할 수 없다",
      "locator": "조례 제14조제2항",
      "quote": "보존용 재산 중 곶자왈 보호지역으로 지정된 지역은 보존용 이외의 목적으로 매각해서는 안 된다"
     }
    ]
   },
   "penalties": [],
   "related": [
    {
     "relation": "곶자왈 안의 도립공원",
     "card_id": "jeju-natural-park-prohibited-acts",
     "note": "제주 곶자왈 도립공원(대정읍 보성리·구억리·신평리 일원)에는 자연공원법의 금지행위가 적용된다"
    },
    {
     "relation": "겹칠 수 있는 보전지역",
     "card_id": "jeju-absolute-conservation-area",
     "note": "곶자왈이 절대·상대·관리보전지역으로 지정된 곳이면 그 행위제한을 따로 본다. 겹치는 범위는 확인하지 않았다"
    }
   ],
   "open_questions": [
    "곶자왈 보호지역이 실제로 지정·고시됐는지. 도청 게시판의 제목 검색('곶자왈')으로는 생태탐방시설 설치계획 고시(제2026-238호, 제2026-239호)만 나왔다.",
    "특별법 제354조제3항의 '보호에 필요한 조치'가 무엇인지는 조례에 정해져 있지 않다. 보호지역에서 출입이나 채취가 제한되는지는 이 원문으로 알 수 없다.",
    "조례 제8조제1항은 자연환경보전법, 습지보전법, 산림보호법, 야생생물 보호 및 관리에 관한 법률 등 개별법의 보호지역을 따로 든다. 곶자왈 가운데 그런 보호지역이 어디인지, 거기서 무엇이 제한되는지는 보지 않았다.",
    "곶자왈의 식물·암석 채취와 반출은 「보존자원 관리에 관한 조례」 등 다른 규정에 걸릴 수 있다. 그 조례는 조문만 받고 읽지 않았다.",
    "조례 시행규칙(제19조)은 읽지 않았다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-natural-park-prohibited-acts",
   "place_types": [
    "provincial-park",
    "hallasan"
   ],
   "title": "자연공원(도립공원·국립공원)에서의 금지행위와 출입·영업 제한",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "L06",
    "document": "자연공원법",
    "version": "조문 시행일 2026-07-07(수집본), 법률 제21848호(2026-07-07 일부개정)",
    "provisions": [
     "제2조",
     "제27조",
     "제28조",
     "제29조",
     "제82조",
     "제84조",
     "제86조"
    ],
    "url": "https://www.law.go.kr/법령/자연공원법",
    "retrieved_at": "2026-11-22",
    "local_text": ".local/cards-src/jeju-natural-park-prohibited-acts/L06.txt",
    "text_sha256": "5bc9a71352f2faa049a00d03063bb2d8a110e84603b686122e1817d064c1e09c"
   },
   "additional_sources": [
    {
     "source_id": "JL12",
     "document": "자연공원법 시행령",
     "version": "조문 시행일 2026-09-18(수집본), 대통령령 제36586호(2026-08-18 타법개정)",
     "provisions": [
      "제25조",
      "제26조"
     ],
     "retrieved_at": "2026-11-23",
     "local_text": ".local/cards-src/jeju-natural-park-prohibited-acts/JL12.txt",
     "text_sha256": "d23111f568f602d2bedee0061a1cbc0cae34971bc3792236b2a24fd810338b30"
    },
    {
     "source_id": "O17",
     "document": "제주특별자치도립공원 관리 조례",
     "version": "조문 시행일 2026-08-07(수집본), 제주특별자치도조례 제4348호(2026-08-07 일부개정)",
     "provisions": [
      "제3조",
      "제31조",
      "제32조"
     ],
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-natural-park-prohibited-acts/O17.txt",
     "text_sha256": "943b52537ab0f427f7ed2e469deb83e2529d25ed39ad89e156e5dea8f56238c8"
    },
    {
     "source_id": "O17-A1",
     "document": "제주특별자치도립공원 관리 조례 별표 1(공원의 명칭 및 구역)",
     "version": "시행 2026-08-07 판본의 별표",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/annexes/O17/22708559.txt",
     "text_sha256": "9bd744e8012f519813aa426bc0ea5e4d6197b9e3c470d46f3ae8affa0fac9fea"
    },
    {
     "source_id": "L01",
     "document": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법",
     "version": "조문 시행일 2026-11-13(수집본), 법률 제21640호(2026-05-12 타법개정)",
     "provisions": [
      "제366조"
     ],
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-natural-park-prohibited-acts/L01.txt",
     "text_sha256": "6bf3a78e45f0e179a141e6ffb574f7e290de3011be494193d7a38e4a5a9c0e86"
    }
   ],
   "legal_basis": {
    "locator": "「자연공원법」 제27조제1항",
    "quote": "누구든지 자연공원에서 다음 각 호의 어느 하나에 해당하는 행위를 하여서는 아니 된다",
    "provisions": [
     {
      "src": "L06",
      "provision": "「자연공원법」 제2조제1호",
      "summary": "자연공원은 국립공원, 도립공원, 군립공원, 지질공원을 말한다",
      "quote": "\"자연공원\"이란 국립공원ㆍ도립공원ㆍ군립공원(郡立公園) 및 지질공원을 말한다"
     },
     {
      "src": "L01",
      "provision": "제주특별법 제366조제2항",
      "summary": "자연공원법이 대통령령으로 정하게 한 사항 가운데 도립공원에 관한 것은 도조례로 정할 수 있다",
      "quote": "도조례로 정할 수 있는 범위는 도립공원에 관한 사항으로 한정한다"
     },
     {
      "src": "O17",
      "provision": "「제주특별자치도립공원 관리 조례」 제3조",
      "summary": "도립공원의 명칭과 구역은 별표 1과 같고, 구체적인 관리범위는 도지사가 따로 정한다",
      "quote": "공원의 명칭 및 구역은 별표 1과 같되, 구체적인 관리범위는 도지사가 따로 정한다"
     }
    ]
   },
   "obligation_type": "금지",
   "target_activity": "자연공원 안에서의 훼손, 지정된 장소 밖의 상행위·야영·주차·취사·흡연, 음주, 오물 투기 등",
   "target_area": {
    "src": "O17-A1",
    "type": "named_places",
    "value": "자연공원. 제주의 도립공원은 조례 별표 1의 6곳",
    "resolvable_from_text": false,
    "note": "별표 1은 구역을 말로 적었고, 조례는 구체적인 관리범위를 도지사가 따로 정한다고 한다. 어느 지점이 공원구역 안인지는 공원계획 고시와 도면이 있어야 안다. 한라산국립공원의 구역은 이 카드의 원문에 없다.",
    "locator": "조례 별표 1",
    "quote": "공원의 명칭 및 구역(제3조 관련)",
    "areas": [
     {
      "name": "성산일출 해양도립공원",
      "location": "성산일출봉을 제외한 성산일출봉 일원 해면",
      "quote": "성산일출봉을 제외한 성산일출봉 일원 해면"
     },
     {
      "name": "서귀포 해양도립공원",
      "location": "문섬, 범섬, 섶섬, 서건도를 제외한 서귀포 앞바다 일원 해면",
      "quote": "문섬, 범섬, 섶섬, 서건도를 제외한 서귀포 앞바다 일원 해면"
     },
     {
      "name": "마라 해양도립공원",
      "location": "송악산·형제섬을 포함하되, 마라도·가파도를 제외한 마라도 일원 해면",
      "quote": "3. 마라 해양도립공원"
     },
     {
      "name": "우도 해양도립공원",
      "location": "우도를 제외한 우도섬 일원 해면(다만, 우도항, 하우목동항, 검멀레 일원은 포함한다)",
      "quote": "우도를 제외한 우도섬 일원 해면(다만, 우도항, 하우목동항, 검멀레 일원은 포함한다)"
     },
     {
      "name": "추자 해양도립공원",
      "location": "추자도, 4개 무인도(사수도, 가망여, 녹서, 절명여)를 제외한 34개 부속도서를 포함한 추자도 일원 해면",
      "quote": "추자도, 4개 무인도(사수도, 가망여, 녹서, 절명여)를 제외한 34개 부속도서를 포함한 추자도 일원 해면"
     },
     {
      "name": "제주 곶자왈 도립공원",
      "location": "서귀포시 대정읍 보성리·구억리·신평리 일원",
      "quote": "6. 제주 곶자왈 도립공원"
     }
    ]
   },
   "validity": {
    "valid_from": null,
    "valid_until": null,
    "note": "법률과 조례의 조문이라 기간이 없다. 수집한 판본의 조문 시행일은 원문 항목에 적었다."
   },
   "enforcement_status": "in_force",
   "status_note": "조문은 시행 중이다. 다만 '지정된 장소', 출입 금지 구역, 제한되는 영업은 공원관리청의 지정과 공고로 정해지는데, 공원별 공고는 받지 않았다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "자연공원에서 누구에게나 금지되는 행위",
     "locator": "「자연공원법」 제27조제1항",
     "quote": "누구든지 자연공원에서 다음 각 호의 어느 하나에 해당하는 행위를 하여서는 아니 된다",
     "acts": [
      "형상·시설 훼손",
      "나무를 말라죽게 하는 행위",
      "덫·올무 설치와 유해물질 살포",
      "총·석궁 휴대와 그물 설치",
      "지정된 장소 밖의 상행위",
      "지정된 장소 밖의 야영",
      "지정된 장소 밖의 주차",
      "지정된 장소 밖의 취사",
      "지정된 장소 밖의 흡연",
      "대피소 등에서의 음주",
      "오물·폐기물 투기",
      "외래 동식물 방사·식재 등"
     ],
     "conditions": [
      {
       "id": "R1-1",
       "summary": "자연공원의 형상을 해치거나 공원시설을 훼손하는 행위",
       "quote": "자연공원의 형상을 해치거나 공원시설을 훼손하는 행위"
      },
      {
       "id": "R1-2",
       "summary": "나무를 말라죽게 하는 행위",
       "quote": "나무를 말라죽게 하는 행위"
      },
      {
       "id": "R1-3",
       "summary": "야생동물을 잡으려고 화약류, 덫, 올무, 함정을 설치하거나 유해물질·농약을 뿌리는 행위",
       "quote": "야생동물을 잡기 위하여 화약류ㆍ덫ㆍ올무 또는 함정을 설치하거나"
      },
      {
       "id": "R1-4",
       "summary": "포획허가 없이 총 또는 석궁을 휴대하거나 그물을 설치하는 행위",
       "quote": "야생동물의 포획허가를 받지 아니하고 총 또는 석궁을 휴대하거나 그물을 설치하는 행위"
      },
      {
       "id": "R1-5",
       "summary": "지정된 장소 밖에서의 상행위",
       "quote": "지정된 장소 밖에서의 상행위"
      },
      {
       "id": "R1-6",
       "summary": "지정된 장소 밖에서의 야영",
       "quote": "지정된 장소 밖에서의 야영행위"
      },
      {
       "id": "R1-7",
       "summary": "지정된 장소 밖에서의 주차",
       "quote": "지정된 장소 밖에서의 주차행위"
      },
      {
       "id": "R1-8",
       "summary": "지정된 장소 밖에서의 취사",
       "quote": "지정된 장소 밖에서의 취사행위"
      },
      {
       "id": "R1-9",
       "summary": "지정된 장소 밖에서의 흡연",
       "quote": "지정된 장소 밖에서 흡연행위"
      },
      {
       "id": "R1-10",
       "summary": "대피소 등 대통령령으로 정하는 장소·시설에서의 음주",
       "quote": "대피소 등 대통령령으로 정하는 장소ㆍ시설에서 음주행위",
       "definitions": [
        {
         "src": "JL12",
         "term": "음주가 금지되는 장소·시설",
         "summary": "대피소와 그 부대시설",
         "quote": "대피소 및 그 부대시설"
        },
        {
         "src": "JL12",
         "term": "음주가 금지되는 장소·시설",
         "summary": "탐방로, 산의 정상 지점 등 공원관리청이 지정하는 장소·시설",
         "quote": "탐방로, 산의 정상 지점 등 공원관리청이 안전사고 예방 등을 위하여 음주행위를 금지할 필요가 있다고 인정하여 지정하는 장소ㆍ시설"
        }
       ]
      },
      {
       "id": "R1-11",
       "summary": "오물이나 폐기물을 함부로 버리거나 심한 악취가 나게 하는 등 혐오감을 일으키는 행위",
       "quote": "오물이나 폐기물을 함부로 버리거나 심한 악취가 나게 하는 등 다른 사람에게 혐오감을 일으키게 하는 행위"
      },
      {
       "id": "R1-12",
       "summary": "그 밖에 대통령령(도립공원은 도조례)으로 정하는 행위",
       "quote": "그 밖에 일반인의 자연공원 이용이나 자연공원의 보전에 현저하게 지장을 주는 행위로서 대통령령으로 정하는 행위",
       "definitions": [
        {
         "src": "JL12",
         "term": "대통령령으로 정하는 행위",
         "summary": "공원생태계를 교란시킬 수 있는 외래동물을 자연공원에 놓아주는 행위",
         "quote": "공원생태계를 교란시킬 수 있는 외래동물을 자연공원에 놓아주는 행위"
        },
        {
         "src": "JL12",
         "term": "대통령령으로 정하는 행위",
         "summary": "공원생태계를 교란시킬 수 있는 외래식물을 자연공원 내 임야에 심는 행위",
         "quote": "공원생태계를 교란시킬 수 있는 외래식물을 자연공원 내 임야에 심는 행위"
        },
        {
         "src": "O17",
         "term": "도립공원에서 조례가 더한 행위",
         "summary": "선상에서 무단으로 쓰레기를 투척하는 행위",
         "quote": "선상에서 무단으로 쓰레기를 투척하는 행위"
        }
       ]
      }
     ]
    },
    {
     "id": "R2",
     "scope": "공원관리청이 지정한 지역의 출입·차량 통행 금지와 탐방객 수 제한",
     "locator": "「자연공원법」 제28조제1항·제3항",
     "quote": "일정 기간 사람의 출입 또는 차량의 통행을 금지ㆍ제한하거나, 일정한 지역을 탐방예약구간으로 지정하여 탐방객 수를 제한할 수 있다",
     "acts": [
      "출입이 금지·제한된 지역의 출입",
      "차량 통행"
     ],
     "conditions": [
      {
       "id": "R2-공고",
       "summary": "공원관리청이 미리 인터넷 홈페이지에 싣고 안내판 등으로 공고해야 한다",
       "quote": "그 내용을 미리 인터넷 홈페이지에 게재하고, 안내판을 설치하는 등의 방법으로 공고하여야 한다"
      }
     ]
    },
    {
     "id": "R3",
     "scope": "공원관리청이 공원구역에서 제한하거나 금지할 수 있는 영업과 행위",
     "locator": "「자연공원법」 제29조제1항, 조례 제32조(도립공원), 시행령 제26조",
     "quote": "공원구역에서의 영업과 그 밖의 행위를 제한하거나 금지할 수 있다",
     "acts": [
      "사행행위",
      "톱·도끼 등 도구를 지닌 입장",
      "소음 유발 도구를 지닌 입장",
      "개·고양이 등 동물을 데린 입장",
      "인화물질 소지·흡연",
      "계곡에서의 목욕·세탁"
     ],
     "detail": {
      "src": "O17",
      "locator": "조례 제32조",
      "quote": "도지사가 공원구역에서 제한하거나 금지할 수 있는 영업 또는 행위는 다음 각 호와 같다",
      "items": [
       {
        "no": "1",
        "summary": "사행행위와 이와 유사한 행위",
        "quote": "사행행위와 이와 유사한 행위"
       },
       {
        "no": "2",
        "summary": "자연자원을 훼손할 우려가 있는 톱·도끼 등의 도구를 지니고 입장하는 행위",
        "quote": "자연자원을 훼손할 우려가 있는 톱ㆍ도끼 등의 도구를 지니고 입장하는 행위"
       },
       {
        "no": "3",
        "summary": "소음을 유발할 수 있는 도구를 지니고 입장하는 행위",
        "quote": "소음을 유발할 수 있는 도구를 지니고 입장하는 행위"
       },
       {
        "no": "4",
        "summary": "개(보조견 제외)·고양이 등 동물을 데리고 입장하는 행위",
        "quote": "고양이 등 동물을 데리고 입장하는 행위"
       },
       {
        "no": "5",
        "summary": "도지사가 정하는 지역에서 인화물질을 소지하거나 흡연을 하는 행위",
        "quote": "도지사가 정하는 지역에서 인화물질을 소지하거나 흡연을 하는 행위"
       },
       {
        "no": "6",
        "summary": "계곡에서 목욕 또는 세탁을 하는 행위",
        "quote": "계곡에서 목욕 또는 세탁을 하는 행위"
       },
       {
        "no": "7",
        "summary": "그 밖에 보전·관리에 현저한 장애가 된다고 인정되는 영업 또는 행위",
        "quote": "현저한 장애가 된다고 인정되는 영업 또는 행위"
       }
      ]
     },
     "conditions": [
      {
       "id": "R3-공고",
       "summary": "제한하거나 금지하려면 미리 인터넷 홈페이지에 싣고 안내판 등으로 공고해야 한다",
       "quote": "영업과 그 밖의 행위를 제한하거나 금지하려는 경우에는 그 내용을 미리 인터넷 홈페이지에 게재하고"
      }
     ]
    }
   ],
   "penalties": [
    {
     "id": "X1",
     "violation": "자연공원의 형상을 해치거나 공원시설을 훼손(R1-1)",
     "type": "형벌",
     "summary": "3년 이하의 징역 또는 3천만원 이하의 벌금",
     "imprisonment_max_years": 3,
     "fine_max_krw": 30000000,
     "locator": "「자연공원법」 제82조제3호",
     "quote": "3년 이하의 징역 또는 3천만원 이하의 벌금에 처한다",
     "applies_quote": {
      "quote": "제27조제1항제1호를 위반하여 자연공원의 형상을 해치거나 공원시설을 훼손한 자"
     }
    },
    {
     "id": "X2",
     "violation": "나무를 말라죽게 하거나 덫·올무 등을 설치(R1-2, R1-3)",
     "type": "형벌",
     "summary": "1년 이하의 징역 또는 1천만원 이하의 벌금",
     "imprisonment_max_years": 1,
     "fine_max_krw": 10000000,
     "locator": "「자연공원법」 제84조제2호·제3호",
     "quote": "1년 이하의 징역 또는 1천만원 이하의 벌금에 처한다",
     "applies_quote": {
      "quote": "제27조제1항제2호를 위반하여 나무를 말라죽게 한 자"
     }
    },
    {
     "id": "X3",
     "violation": "총·석궁 휴대와 그물 설치(R1-4), 지정된 장소 밖의 상행위(R1-5)·흡연(R1-9), 제한·금지된 영업이나 행위(R3)",
     "type": "과태료",
     "summary": "200만원 이하의 과태료",
     "amount_krw_max": 2000000,
     "locator": "「자연공원법」 제86조제1항제3호~제6호",
     "quote": "다음 각 호의 어느 하나에 해당하는 자에게는 200만원 이하의 과태료를 부과한다",
     "applies_quote": {
      "quote": "제29조제1항에 따라 제한 또는 금지된 영업이나 그 밖의 행위를 한 자"
     }
    },
    {
     "id": "X4",
     "violation": "지정된 장소 밖의 야영(R1-6), 출입이 제한·금지된 지역의 출입과 차량 통행(R2)",
     "type": "과태료",
     "summary": "50만원 이하의 과태료",
     "amount_krw_max": 500000,
     "locator": "「자연공원법」 제86조제2항제1호·제2호",
     "quote": "다음 각 호의 어느 하나에 해당하는 자에게는 50만원 이하의 과태료를 부과한다",
     "applies_quote": {
      "quote": "제28조제1항에 따라 제한되거나 금지된 지역에 출입하거나 차량 통행을 한 자"
     }
    },
    {
     "id": "X5",
     "violation": "지정된 장소 밖의 주차(R1-7)·취사(R1-8), 음주(R1-10), 오물 투기(R1-11), 대통령령·조례로 정한 행위(R1-12)",
     "type": "과태료",
     "summary": "20만원 이하의 과태료",
     "amount_krw_max": 200000,
     "locator": "「자연공원법」 제86조제3항",
     "quote": "제27조제1항제7호ㆍ제8호 또는 제10호부터 제12호까지의 규정을 위반하여 금지된 행위를 한 자에게는 20만원 이하의 과태료를 부과한다"
    }
   ],
   "related": [
    {
     "relation": "같은 법 제28조에 따른 탐방예약구간",
     "card_id": "hallasan-trail-reservation",
     "note": "한라산국립공원의 탐방예약제는 별도 카드에 있다"
    },
    {
     "relation": "우도 해양도립공원",
     "source_id": "N02",
     "note": "우도 수집 대상 목록의 우도해양도립공원 지정과 공원계획"
    }
   ],
   "open_questions": [
    "'지정된 장소'가 어디인지는 공원관리청의 지정과 안내판으로 정해진다(제27조제2항). 공원별 지정 내용은 받지 않았다.",
    "출입 금지·제한 지역(R2)과 제한·금지되는 영업(R3)은 공원관리청이 공고해야 적용된다. 도립공원별 공고는 받지 않았다.",
    "해양도립공원은 구역이 해면이다. 야영·주차·취사 같은 조문이 해면에서 어떻게 적용되는지는 문언만으로 판단하지 않는다.",
    "제23조의 행위허가(건축, 채취, 가축 방목, 수면 매립 등)는 이 카드에 옮기지 않았다.",
    "별표 1의 구역은 말로 적혀 있다. 어느 지점이 공원구역 안인지는 공원계획 고시와 도면이 있어야 안다.",
    "제86조제5항은 과태료를 군수가 부과·징수한다고 적는다. 제주에서 누가 부과하는지는 확인하지 않았다.",
    "시행령 제26조와 조례 제32조는 문언이 조금 다르다(조례 제5호에는 흡연이 들어 있다). 도립공원에는 조례를, 국립공원에는 시행령을 적용하는 것으로 읽었다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-non-fisher-harvest-restriction",
   "place_types": [
    "coast-sea"
   ],
   "title": "비어업인의 포획·채취의 제한 및 조건(폐지된 고시)",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "JN-2025-53",
    "document": "제주특별자치도 고시 제2025-53호(폐지 고시)",
    "published": "2025-03-07",
    "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
    "retrieved_at": "2026-11-23",
    "local_text": ".local/notices/N_60576.txt",
    "text_sha256": "a16a1438466718bb3adb04af859d9249be828ac4c18ecb160709185c5593dad4"
   },
   "additional_sources": [
    {
     "source_id": "JN-2021-86",
     "document": "제주특별자치도 고시 제2021-86호(폐지된 고시)",
     "published": "2021-04-09",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-23",
     "local_text": ".local/notices/N_43386.txt",
     "text_sha256": "229d798080abbc1ea603d05e34c4214c5dd47c3be27d13b106bf8fbe3c6512b5"
    },
    {
     "source_id": "L18",
     "document": "수산자원관리법",
     "provisions": [
      "제18조"
     ],
     "version": "조문 시행일 2026-09-18(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-non-fisher-harvest-restriction/L18.txt",
     "text_sha256": "2f38d500399907937ae972d1219d87c5322469b2c48ee040a30ed5b284dcf58f"
    }
   ],
   "obligation_type": "금지(폐지됨)",
   "target_activity": "마을어장에서 비어업인의 수산자원 포획·채취",
   "target_area": {
    "src": "JN-2021-86",
    "type": "jurisdiction",
    "value": "제주특별자치도의 마을어장",
    "resolvable_from_text": false,
    "note": "마을어장의 구역은 어업권 자료가 있어야 안다.",
    "locator": "제2021-86호 제2조",
    "quote": "제주특별자치도 마을어장 내에서 수산자원을 포획·채취하는 비어업인에 한하여 적용한다"
   },
   "validity": {
    "valid_from": "2021-04-09",
    "valid_until": "2025-03-06",
    "repealed_on": "2025-03-07",
    "locator": "제2025-53호",
    "quote": "고시는 이를 폐지한다",
    "effective": {
     "quote": "이 고시는 고시한 날로부터 시행한다"
    }
   },
   "enforcement_status": "repealed",
   "status_note": "고시는 2025-03-07에 폐지됐다. 폐지 뒤에는 「수산자원관리법」 제18조제1항이 정한 대통령령의 기준이 적용되는 것으로 읽힌다. 같은 조 제2항에 따른 제주 조례는 본청 자치법규 목록 1,346건에서 이름으로 찾지 못했다. '규제가 없다'고 답하지 않는다.",
   "repeal": {
    "locator": "제2025-53호 고시폐지 사유",
    "summary": "「수산자원관리법」이 개정(2023-06-20)·시행(2023-12-21)되어 비어업인 관리를 조례로 정할 수 있게 됨",
    "quote": "비어업인 관리를 지역별 특성에 맞게 조례로 제정할 수 있도록 변경됨"
   },
   "restricted": [
    {
     "src": "JN-2021-86",
     "id": "R1",
     "scope": "폐지된 고시가 정했던 제한(지금은 효력 없음)",
     "locator": "제2021-86호 제3조",
     "quote": "제3조(제한 및 조건)",
     "acts": [],
     "conditions": [
      {
       "summary": "포획·채취는 일출 전 30분부터 일몰 후 30분까지",
       "quote": "일출 전 30분부터 일몰 후 30분내로 한정한다"
      },
      {
       "summary": "변형 갈고리 등 어구와 잠수용 장비 사용 금지",
       "quote": "잠수용 장비(공기통, 호흡기, 부력조절기, 추 등)를 사용하여서는 아니된다"
      },
      {
       "summary": "신고어업인과 협업한 포획·채취 금지",
       "quote": "신고어업인과 협업하여"
      },
      {
       "summary": "어업권자가 관리·조성한 패류, 해조류, 정착성 수산동물의 포획·채취 금지",
       "quote": "정착성 수산동물(해삼 등)을 포획"
      }
     ],
     "exclusions": [
      {
       "summary": "낚시는 적용하지 않음",
       "quote": "(단, 낚시 행위에 대해서는 예외)"
      }
     ]
    }
   ],
   "current_law": {
    "src": "L18",
    "locator": "「수산자원관리법」 제18조",
    "items": [
     {
      "summary": "비어업인은 대통령령으로 정하는 포획·채취 기준을 위반해서는 안 된다",
      "quote": "대통령령으로 정하는 방법ㆍ수량ㆍ어구의 종류 등의 포획ㆍ채취 기준을 위반하여 수산자원을 포획ㆍ채취하여서는 아니 된다"
     },
     {
      "summary": "시·도는 조례로 기준을 달리 정할 수 있다",
      "quote": "그 시ㆍ도의 조례로 포획ㆍ채취 기준을 달리 정할 수 있다"
     },
     {
      "summary": "포획·채취한 수산자원의 판매 금지",
      "quote": "포획ㆍ채취한 수산자원을 판매하거나 판매할 목적으로 저장ㆍ운반 또는 진열하여서는 아니 된다"
     }
    ]
   },
   "penalties": [],
   "related": [
    {
     "relation": "지금 적용되는 기준",
     "card_id": "jeju-non-fisher-harvest-standards",
     "note": "수산자원관리법 제18조와 시행령 제7조의2의 포획·채취 기준, 벌칙은 별도 카드에 옮겼다"
    }
   ],
   "open_questions": [
    "제주에 제18조제2항에 따른 조례가 있는지. 이름에 '비어업인'이 든 조례는 없었으나 다른 조례의 조문에 들어갔을 수 있다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-non-fisher-harvest-standards",
   "place_types": [
    "coast-sea"
   ],
   "title": "비어업인의 수산자원 포획·채취 기준(해루질)",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "L18",
    "document": "수산자원관리법",
    "version": "조문 시행일 2026-09-18(수집본), 법률 제21467호(2026-03-17 타법개정)",
    "provisions": [
     "제18조",
     "제65조",
     "제70조"
    ],
    "url": "https://www.law.go.kr/법령/수산자원관리법",
    "retrieved_at": "2026-11-22",
    "local_text": ".local/cards-src/jeju-non-fisher-harvest-standards/L18.txt",
    "text_sha256": "4316f1c6448b82468b0afb4d117e97e9383de6c08195cbe33dede664461141e9"
   },
   "additional_sources": [
    {
     "source_id": "JL15",
     "document": "수산자원관리법 시행령",
     "version": "조문 시행일 2026-07-01(수집본)",
     "provisions": [
      "제7조의2"
     ],
     "url": "https://www.law.go.kr/법령/수산자원관리법시행령",
     "retrieved_at": "2026-11-23",
     "local_text": ".local/cards-src/jeju-non-fisher-harvest-standards/JL15.txt",
     "text_sha256": "6172a5d40b2dfd9c760176801db433415c42c31c6a0ee3f52569e7a067088e0a"
    }
   ],
   "legal_basis": {
    "locator": "「수산자원관리법」 제18조제1항",
    "quote": "대통령령으로 정하는 방법ㆍ수량ㆍ어구의 종류 등의 포획ㆍ채취 기준을 위반하여 수산자원을 포획ㆍ채취하여서는 아니 된다",
    "provisions": [
     {
      "src": "L18",
      "provision": "법 제18조제2항",
      "summary": "시·도는 대통령령으로 정하는 범위에서 조례로 포획·채취 기준을 달리 정할 수 있다",
      "quote": "그 시ㆍ도의 조례로 포획ㆍ채취 기준을 달리 정할 수 있다"
     },
     {
      "src": "JL15",
      "provision": "시행령 제7조의2제1항",
      "summary": "비어업인이 수산자원을 포획·채취하려면 어구·방법과 장비의 기준을 지켜야 한다",
      "quote": "법 제18조제1항에 따라 다음 각 호의 기준을 준수해야 한다"
     }
    ]
   },
   "obligation_type": "기준 준수(기준 밖의 포획·채취 금지)",
   "target_activity": "어업인이 아닌 사람의 수산자원 포획·채취(해루질 등)와 그 수산자원의 판매",
   "target_area": {
    "type": "jurisdiction",
    "value": "지역을 한정하지 않음(법률). 제주도 조례로 달리 정한 기준은 찾지 못함",
    "resolvable_from_text": true,
    "note": "법률과 시행령의 기준은 지역을 가리지 않는다. 시·도 조례로 달리 정할 수 있으나, 제주도 본청의 현행 자치법규 목록에서 이름에 '비어업인'이 든 조례를 찾지 못했다.",
    "locator": "법 제18조제1항",
    "quote": "어업인이 아닌 자(이하 \"비어업인\"이라 한다)"
   },
   "validity": {
    "valid_from": null,
    "valid_until": null,
    "note": "법률과 시행령의 조문이라 기간이 없다."
   },
   "enforcement_status": "in_force",
   "status_note": "제주도의 고시(제2021-86호)는 2025-03-07에 폐지됐고, 지금은 이 법률과 시행령의 기준이 적용되는 것으로 읽었다. 제주 조례가 따로 있는지는 이름 검색으로만 확인했다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "기준을 벗어난 포획·채취",
     "locator": "법 제18조제1항, 시행령 제7조의2제1항·제2항",
     "quote": "포획ㆍ채취 기준을 위반하여 수산자원을 포획ㆍ채취하여서는 아니 된다",
     "acts": [
      "기준에 없는 어구·방법의 사용",
      "기준에 없는 수중레저장비의 사용",
      "같은 종류의 어구를 한 사람이 둘 이상 동시에 사용",
      "동력 사용",
      "집어등 사용"
     ],
     "conditions": [
      {
       "id": "R1-어구",
       "src": "JL15",
       "summary": "정해진 어구나 방법만 쓸 수 있다",
       "quote": "어구ㆍ방법에 관한 기준: 다음 각 목의 어구나 방법만 사용할 수 있다"
      },
      {
       "id": "R1-장비",
       "src": "JL15",
       "summary": "수중레저장비는 정해진 것만 쓸 수 있다",
       "quote": "수중레저장비 중 다음 각 목에 해당하는 장비만 사용할 수 있다"
      },
      {
       "id": "R1-수량",
       "src": "JL15",
       "summary": "같은 종류의 어구를 한 사람이 동시에 하나를 넘겨 쓰지 않는다",
       "quote": "동일한 종류의 어구를 동시에 1인당 1개를 초과하여 사용하지 않을 것"
      },
      {
       "id": "R1-동력",
       "src": "JL15",
       "summary": "전기, 압축공기 등 동력을 쓰지 않는다",
       "quote": "전기, 압축공기 등 동력을 이용하지 않을 것"
      },
      {
       "id": "R1-집어등",
       "src": "JL15",
       "summary": "수산자원을 유인하는 집어등을 쓰지 않는다",
       "quote": "어획량을 높이기 위하여 수산자원을 유인하는 집어등(集魚燈)을 사용하지 않을 것",
       "exclusions": [
        {
         "summary": "야간에 시야를 확보하기 위한 휴대용 전등은 쓸 수 있다. 밝기는 해양수산부장관이 고시할 수 있다",
         "quote": "야간에 시야 확보를 위하여 휴대용 전등은 사용할 수 있으며"
        }
       ]
      }
     ]
    },
    {
     "id": "R2",
     "scope": "포획·채취한 수산자원의 판매",
     "locator": "법 제18조제4항",
     "quote": "포획ㆍ채취한 수산자원을 판매하거나 판매할 목적으로 저장ㆍ운반 또는 진열하여서는 아니 된다",
     "acts": [
      "판매",
      "판매할 목적의 저장·운반·진열"
     ],
     "conditions": []
    },
    {
     "id": "R3",
     "scope": "포획·채취 금지(기간·구역·체장 등)를 어긴 포획·채취",
     "locator": "법 제18조제5항",
     "quote": "비어업인은 제14조를 위반하여 수산자원을 포획ㆍ채취하여서는 아니 된다",
     "acts": [
      "금지 기간·구역·체장 등을 어긴 포획·채취"
     ],
     "conditions": []
    }
   ],
   "permitted_means": {
    "src": "JL15",
    "locator": "시행령 제7조의2제1항",
    "note": "비어업인이 쓸 수 있는 어구·방법과 장비. 이 밖의 것은 쓸 수 없다.",
    "gear": [
     {
      "summary": "투망",
      "quote": "가. 투망"
     },
     {
      "summary": "뜰채(쪽지), 반두(쪽대), 손들망",
      "quote": "뜰채(쪽지), 반두(쪽대), 손들망"
     },
     {
      "summary": "외줄낚시(대낚시 또는 손줄낚시)",
      "quote": "외줄낚시(대낚시 또는 손줄낚시)"
     },
     {
      "summary": "가리, 통발",
      "quote": "라. 가리, 통발"
     },
     {
      "summary": "낫대(비료용 해조를 채취하는 경우만)",
      "quote": "낫대[비료용 해조(海藻)를 채취하는 경우로 한정한다]"
     },
     {
      "summary": "집게, 갈고리, 호미, 삽",
      "quote": "집게, 갈고리, 호미, 삽"
     },
     {
      "summary": "손",
      "quote": "사. 손"
     },
     {
      "summary": "포획·채취용으로 만든 도구가 아닌 일상적인 도구로서 가로·세로·높이가 각각 1미터 미만(원형은 지름 50센티미터 미만)인 것",
      "quote": "가로, 세로, 높이의 길이가 각각 1미터(원형 형태인 경우에는 지름 50센티미터를 말한다) 미만인 도구"
     }
    ],
    "equipment": [
     {
      "summary": "수경",
      "quote": "가. 수경"
     },
     {
      "summary": "숨대롱",
      "quote": "나. 숨대롱"
     },
     {
      "summary": "잠수복과 잠수모",
      "quote": "잠수복 및 잠수모"
     },
     {
      "summary": "오리발",
      "quote": "라. 오리발"
     },
     {
      "summary": "수중칼",
      "quote": "마. 수중칼"
     },
     {
      "summary": "호루라기",
      "quote": "바. 호루라기"
     }
    ],
    "fishing_line": {
     "summary": "외줄낚시는 「낚시 관리 및 육성법」의 기준에 따라 써야 한다",
     "quote": "「낚시 관리 및 육성법」 제5조, 제8조 및 제40조에 따른 기준에 따라 사용해야 한다"
    }
   },
   "penalties": [
    {
     "id": "X1",
     "violation": "기준을 어기거나 포획·채취 금지를 어긴 비어업인의 포획·채취(R1, R3)",
     "type": "형벌",
     "summary": "1천만원 이하의 벌금",
     "fine_max_krw": 10000000,
     "locator": "법 제65조제2호",
     "quote": "1천만원 이하의 벌금에 처한다",
     "applies_quote": {
      "quote": "제18조제1항ㆍ제2항 또는 제5항을 위반하여 비어업인으로서 수산자원을 포획ㆍ채취한 자"
     }
    },
    {
     "id": "X2",
     "violation": "포획·채취한 수산자원의 판매 등(R2)",
     "type": "과태료",
     "summary": "200만원 이하의 과태료",
     "amount_krw_max": 2000000,
     "locator": "법 제70조제1항제2호의2",
     "quote": "다음 각 호의 어느 하나에 해당하는 자에게는 200만원 이하의 과태료를 부과한다",
     "applies_quote": {
      "quote": "제18조제4항을 위반하여 포획ㆍ채취한 수산자원을 판매하거나 판매할 목적으로 저장ㆍ운반 또는 진열한 자"
     }
    }
   ],
   "related": [
    {
     "relation": "폐지된 제주도 고시",
     "card_id": "jeju-non-fisher-harvest-restriction",
     "note": "마을어장에서의 제한을 정했던 고시(제2021-86호)는 2025-03-07에 폐지됐다"
    },
    {
     "relation": "외줄낚시의 다른 제한",
     "card_id": "jeju-fishing-control-zones-2022-233",
     "note": "낚시통제구역에서는 낚시 자체가 금지된다"
    }
   ],
   "open_questions": [
    "제주도 조례로 포획·채취 기준을 달리 정했는지. 본청의 현행 자치법규 목록에서 이름에 '비어업인'이 든 조례는 찾지 못했다. 다른 이름의 조례에 들어 있을 수 있다.",
    "마을어장(어업권이 설정된 수면)에서 비어업인이 채취하는 것이 「수산업법」 등 다른 법률로 제한되는지는 보지 않았다. 폐지된 고시는 마을어장에 적용됐다.",
    "법 제14조와 그 시행령이 정하는 포획·채취 금지 기간·구역·체장(R3)은 이 카드에 옮기지 않았다.",
    "어구의 형태와 사용방법은 해양수산부령으로 정한다(시행령 제7조의2제3항). 그 부령은 받지 않았다.",
    "휴대용 전등의 밝기에 관한 해양수산부장관 고시가 있는지 확인하지 않았다.",
    "시행령(JL15)은 이 카드를 만들며 따로 받았다. 수집 결과 요약 파일(data/jeju-collection-manifest.csv)에는 아직 행이 없다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-oreum-rest-year",
   "place_types": [
    "oreum"
   ],
   "title": "오름 자연휴식년제(출입제한)",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "JN-2024-278",
    "document": "제주특별자치도고시 제2024-278호(도너리오름)",
    "published": "2024-12-27",
    "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
    "retrieved_at": "2026-11-23",
    "local_text": ".local/notices/N_59580.txt",
    "text_sha256": "bed5a9c125b48a25e6836e1e32e6c780fd6107f462f0bf716b849fe360d7df9f"
   },
   "additional_sources": [
    {
     "source_id": "JN-2024-153",
     "document": "제주특별자치도고시 제2024-153호(백약이오름)",
     "published": "2024-07-24",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-23",
     "local_text": ".local/notices/N_58167.txt",
     "text_sha256": "f5b52784d6b57abeef9c949a2fb65e4e6931fa9ec480404ea6863f2a5e1511e2"
    },
    {
     "source_id": "JN-2023-128",
     "document": "제주특별자치도고시 제2023-128호(용눈이오름 해제)",
     "published": "2023-06-14",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-23",
     "local_text": ".local/notices/N_53450.txt",
     "text_sha256": "dcc4eb610dd89cc07ddf3a15aad5bebe718f1252efff8aeaa874f63329df6c65"
    },
    {
     "source_id": "O09",
     "document": "제주특별자치도 오름 보전 및 관리에 관한 조례",
     "provisions": [
      "제7조"
     ],
     "version": "조문 시행일 2022-12-30(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-oreum-rest-year/O09.txt",
     "text_sha256": "9828fc40ec94d47b6d860e058ed306f2cd0659ee717013b184ceacdd49114b05"
    },
    {
     "source_id": "L07",
     "document": "자연환경보전법",
     "provisions": [
      "제40조",
      "제66조"
     ],
     "version": "조문 시행일 2026-09-26(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-oreum-rest-year/L07.txt",
     "text_sha256": "da76fc7d70a04c94476a4e89c3e02aebd6c06e19678f8d0edd1b42d878ce2085"
    }
   ],
   "legal_basis": {
    "locator": "고시 전문",
    "quote": "「자연환경보전법」제40조,「제주특별자치도 자연환경관리 조례」제9조의4 및「제주특별자치도 오름 보전 및 관리에 관한 조례」제7조에 의거",
    "provisions": [
     {
      "src": "O09",
      "provision": "「오름 보전 및 관리에 관한 조례」 제7조",
      "summary": "국유지·공유지의 오름 등 탐방활동을 제한할 필요가 있는 오름에 자연휴식년제를 실시할 수 있다. 사유지 오름은 토지주와 협의한다",
      "quote": "탐방활동을 제한할 필요가 있는 오름에 대하여 자연휴식년제를 실시할 수 있다"
     },
     {
      "src": "L07",
      "provision": "「자연환경보전법」 제40조",
      "quote": "출입ㆍ취사ㆍ야영행위를 제한할 수 있다"
     }
    ]
   },
   "obligation_type": "금지",
   "target_activity": "자연휴식년제 대상 오름의 출입",
   "target_area": {
    "type": "named_places",
    "value": "고시로 정한 오름",
    "resolvable_from_text": true,
    "note": "오름마다 고시가 따로 나온다. 이 카드는 받은 고시 가운데 세 건만 옮겼다.",
    "locator": "제2024-278호 3.",
    "quote": "도너리오름 전면 출입제한"
   },
   "validity": {
    "valid_from": null,
    "valid_until": null,
    "note": "오름마다 기간이 다르다. instances를 본다."
   },
   "instances": [
    {
     "name": "도너리오름",
     "location": "서귀포시 안덕면 동광리 산90-1 일대",
     "area_m2": 306309,
     "method": "전면 출입제한",
     "valid_from": "2025-01-01",
     "valid_until": "2026-12-31",
     "status": "in_force",
     "note": "12차 연장. 2026-12-31 뒤의 연장 여부는 새 고시로 확인한다",
     "quote": "| 도너리오름 | 서귀포시 안덕면 동광리 산90-1 일대 | 306,309 | 2023. 1. 1. ~ / 2024. 12. 31. | 2025. 1. 1. ~ / 2026. 12. 31. | 2년 연장(12차) |"
    },
    {
     "src": "JN-2024-153",
     "name": "백약이오름",
     "location": "서귀포시 표선면 성읍리",
     "area_m2": 140,
     "method": "정상부 봉우리 출입제한",
     "valid_from": "2024-08-01",
     "valid_until": null,
     "until": "별도 고시일까지",
     "status": "in_force_until_notice",
     "quote": "백약이오름 정상부 봉우리 출입제한",
     "period": {
      "quote": "별도 고시일까지"
     }
    },
    {
     "src": "JN-2023-128",
     "name": "용눈이오름",
     "location": "제주시 구좌읍 종달리 산28 일대",
     "area_m2": 404264,
     "method": "자연휴식년제 해제",
     "lifted_on": "2023-07-01",
     "status": "lifted",
     "quote": "용눈이오름에 대하여 자연휴식년제 해제 고시합니다",
     "effective": {
      "quote": "2. 시행일 : 2023. 7. 1.부터"
     }
    }
   ],
   "enforcement_status": "varies",
   "status_note": "오름마다 다르다. 도너리오름은 2026-12-31까지, 백약이오름 정상부는 별도 고시일까지 제한이고, 용눈이오름은 2023-07-01에 해제됐다. 이 카드에 없는 오름은 판정하지 않는다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "자연휴식년제 대상 오름",
     "locator": "제2024-278호 1.",
     "quote": "일정기간 탐방을 제한하는 자연휴식년제를 시행함으로써",
     "acts": [
      "출입"
     ],
     "conditions": []
    }
   ],
   "exceptions": {
    "locator": "제2024-278호 5.",
    "items": [
     {
      "summary": "군사 목적상 필요한 출입",
      "quote": "군사 목적상 필요한 행위를 하고자 출입하는 경우"
     },
     {
      "summary": "토지 소유자·관리자의 영농 등 출입",
      "quote": "토지를 소유하거나 관리하는 자로서 출입제한의 목적 범위를 벗어나지 않는 범위 내에서 영농행위 등을 위하여 출입하는 경우"
     },
     {
      "summary": "도지사가 인정하는 학술조사·연구, 재해 조치, 공무수행, 행사 등",
      "quote": "학술조사, 연구 등을 위하여 출입하는 경우"
     }
    ]
   },
   "penalties": [
    {
     "id": "X1",
     "violation": "출입제한 위반",
     "type": "과태료",
     "amount_krw_max": 2000000,
     "locator": "제2024-278호 4.",
     "quote": "「자연환경보전법」제66조제2항에 의거 200만원 이하의 과태료 부과",
     "law": {
      "src": "L07",
      "locator": "제66조제2항제4호",
      "quote": "제40조에 따른 입목의 벌채, 토지의 형질변경, 출입ㆍ취사ㆍ야영행위의 제한을 위반한 사람"
     }
    }
   ],
   "open_questions": [
    "물찻오름, 문석이오름, 송악산 정상부 등 다른 오름의 고시는 받아 두었으나 이 카드에 옮기지 않았다. 지금 어느 오름이 대상인지 전체 목록은 이 카드로 알 수 없다.",
    "조례 제7조제2항은 시행에 필요한 사항을 규칙으로 정한다고 한다. 그 규칙은 읽지 않았다.",
    "도너리오름의 2027-01-01 이후."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-oreum-vehicle-cooking-camping-2026-140",
   "place_types": [
    "oreum"
   ],
   "title": "국·공유지 오름 내 차마 출입·취사·야영 행위 제한",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "JN-2026-140",
    "document": "제주특별자치도고시 제2026-140호",
    "published": "2026-05-08",
    "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
    "retrieved_at": "2026-11-23",
    "local_text": ".local/notices/N_66251.txt",
    "text_sha256": "c20a54d1ac3976a048d69c291a9e89e4cf82d73ab6097fb0b3c3b8a9d33c478c"
   },
   "additional_sources": [
    {
     "source_id": "L07",
     "document": "자연환경보전법",
     "provisions": [
      "제40조",
      "제66조"
     ],
     "version": "조문 시행일 2026-09-26(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-oreum-vehicle-cooking-camping-2026-140/L07.txt",
     "text_sha256": "da76fc7d70a04c94476a4e89c3e02aebd6c06e19678f8d0edd1b42d878ce2085"
    },
    {
     "source_id": "O07",
     "document": "제주특별자치도 자연환경관리 조례",
     "provisions": [
      "제9조의4"
     ],
     "version": "조문 시행일 2025-10-01(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-oreum-vehicle-cooking-camping-2026-140/O07.txt",
     "text_sha256": "af58eb8b8017d19e9f1fe9911e05fdf4fb610301bca1047052809619d00b0919"
    }
   ],
   "legal_basis": {
    "locator": "고시 전문과 2. 근거",
    "quote": "「자연환경보전법」 제40조,「제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법」 제365조,「제주특별자치도 자연환경관리 조례」 제9조의4에 의거",
    "provisions": [
     {
      "src": "L07",
      "provision": "「자연환경보전법」 제40조",
      "summary": "지방자치단체의 장은 조례로 정하는 바에 따라 출입·취사·야영행위를 제한할 수 있다",
      "quote": "출입ㆍ취사ㆍ야영행위를 제한할 수 있다"
     },
     {
      "src": "O07",
      "provision": "「자연환경관리 조례」 제9조의4",
      "summary": "제한하려면 지역의 명칭, 구역, 제한방법, 목적, 기간을 밝혀 고시한다",
      "quote": "제한하고자 하는 지역의 명칭, 구역, 제한방법, 목적 및 기간을 명시하여야 한다"
     },
     {
      "provision": "제주특별법 제365조",
      "text_read": true,
      "note": "고시문이 근거로 든 조문. 이 카드의 인용문에는 넣지 않았다"
     }
    ]
   },
   "obligation_type": "금지",
   "target_activity": "국·공유지 오름에서 차마를 이용한 출입, 취사, 야영",
   "target_area": {
    "type": "named_places",
    "value": "가문이오름 등 국·공유지 오름 27곳",
    "resolvable_from_text": true,
    "note": "오름 이름과 지번, 면적이 고시의 표에 있다. 경계 도형은 없다.",
    "locator": "3. 가.",
    "quote": "가문이오름 등 27개 오름(국·공유지인 오름)",
    "areas": [
     {
      "name": "가문이오름",
      "location": "서귀포시 표선면 가시리 산 158-2번지 일대",
      "area_m2": 116176,
      "quote": "| 가문이오름 | 서귀포시 표선면 가시리 산 158-2번지 일대 | 116,176 |"
     },
     {
      "name": "개오름",
      "location": "서귀포시 표선면 성읍리 2974번지",
      "area_m2": 338028,
      "quote": "| 개오름 | 서귀포시 표선면 성읍리 2974번지 | 338,028 |"
     },
     {
      "name": "거미오름",
      "location": "제주시 구좌읍 종달리 산 70번지",
      "area_m2": 466283,
      "quote": "| 거미오름 | 제주시 구좌읍 종달리 산 70번지 | 466,283 |"
     },
     {
      "name": "골체오름",
      "location": "제주시 조천읍 선흘리 1912번지",
      "area_m2": 25726,
      "quote": "| 골체오름 | 제주시 조천읍 선흘리 1912번지 | 25,726 |"
     },
     {
      "name": "구두리오름",
      "location": "서귀포시 표선면 가시리 산 158-2번지 일대",
      "area_m2": 451437,
      "quote": "| 구두리오름 | 서귀포시 표선면 가시리 산 158-2번지 일대 | 451,437 |"
     },
     {
      "name": "까그래기",
      "location": "제주시 조천읍 교래리 128번지 일대",
      "area_m2": 132944,
      "quote": "| 까그래기 | 제주시 조천읍 교래리 128번지 일대 | 132,944 |"
     },
     {
      "name": "남산봉",
      "location": "서귀포시 성산읍 신풍리 1675-21번지 일대",
      "area_m2": 185332,
      "quote": "| 남산봉 | 서귀포시 성산읍 신풍리 1675-21번지 일대 | 185,332 |"
     },
     {
      "name": "낭끼오름",
      "location": "서귀포시 성산읍 수산리 3954번지 일대",
      "area_m2": 82601,
      "quote": "| 낭끼오름 | 서귀포시 성산읍 수산리 3954번지 일대 | 82,601 |"
     },
     {
      "name": "노꼬메족은오름",
      "location": "제주시 애월읍 유수암리 산 138번지 일대",
      "area_m2": 601440,
      "quote": "| 노꼬메족은오름 | 제주시 애월읍 유수암리 산 138번지 일대 | 601,440 |"
     },
     {
      "name": "노꼬메큰오름",
      "location": "제주시 애월읍 유수암리 산 138번지 일대",
      "area_m2": 923692,
      "quote": "| 노꼬메큰오름 | 제주시 애월읍 유수암리 산 138번지 일대 | 923,692 |"
     },
     {
      "name": "다랑쉬",
      "location": "제주시 구좌읍 세화리 산 6번지",
      "area_m2": 705099,
      "quote": "| 다랑쉬 | 제주시 구좌읍 세화리 산 6번지 | 705,099 |"
     },
     {
      "name": "대병악",
      "location": "서귀포시 안덕면 상창리 산 2-1번지",
      "area_m2": 301657,
      "quote": "| 대병악 | 서귀포시 안덕면 상창리 산 2-1번지 | 301,657 |"
     },
     {
      "name": "도청오름",
      "location": "서귀포시 표선면 표선리 2450~6, 산4-1번지",
      "area_m2": 152322,
      "quote": "| 도청오름 | 서귀포시 표선면 표선리 2450~6, 산4-1번지 | 152,322 |"
     },
     {
      "name": "돌오름(상천)",
      "location": "서귀포시 안덕면 상천리 산 1번지 일대",
      "area_m2": 406036,
      "quote": "| 돌오름(상천) | 서귀포시 안덕면 상천리 산 1번지 일대 | 406,036 |"
     },
     {
      "name": "마은이",
      "location": "서귀포시 남원읍 수망리 산 203번지",
      "area_m2": 115182,
      "quote": "| 마은이 | 서귀포시 남원읍 수망리 산 203번지 | 115,182 |"
     },
     {
      "name": "물메",
      "location": "제주시 애월읍 수산리 산1-1,산1-2,산1-5,산1-6, / 산1-10,산1-11,산1-12,산1-13,산1-26",
      "area_m2": 170103,
      "quote": "| 물메 | 제주시 애월읍 수산리 산1-1,산1-2,산1-5,산1-6, / 산1-10,산1-11,산1-12,산1-13,산1-26 | 170,103 |"
     },
     {
      "name": "물영아리",
      "location": "서귀포시 남원읍 수망리 산 10-4번지 일대",
      "area_m2": 717013,
      "quote": "| 물영아리 | 서귀포시 남원읍 수망리 산 10-4번지 일대 | 717,013 |"
     },
     {
      "name": "바농오름",
      "location": "제주시 조천읍 교래리 산 108, 산 109 번지",
      "area_m2": 473953,
      "quote": "| 바농오름 | 제주시 조천읍 교래리 산 108, 산 109 번지 | 473,953 |"
     },
     {
      "name": "바리메",
      "location": "제주시 애월읍 어름리 산 21번지 일대",
      "area_m2": 1288365,
      "quote": "| 바리메 | 제주시 애월읍 어름리 산 21번지 일대 | 1,288,365 |"
     },
     {
      "name": "새별오름",
      "location": "제주시 애월읍 봉성리 산 59-3, 산59-8, 4554-12번지",
      "area_m2": 522216,
      "quote": "| 새별오름 | 제주시 애월읍 봉성리 산 59-3, 산59-8, 4554-12번지 | 522,216 |"
     },
     {
      "name": "영주산",
      "location": "서귀포시 표선면 성읍리 산 18-1번지",
      "area_m2": 926824,
      "quote": "| 영주산 | 서귀포시 표선면 성읍리 산 18-1번지 | 926,824 |"
     },
     {
      "name": "유건에오름",
      "location": "서귀포시 성산읍 난산리 2302번지 일대",
      "area_m2": 204487,
      "quote": "| 유건에오름 | 서귀포시 성산읍 난산리 2302번지 일대 | 204,487 |"
     },
     {
      "name": "이승악",
      "location": "서귀포시 남원읍 신례리 산 2-4번지",
      "area_m2": 332070,
      "quote": "| 이승악 | 서귀포시 남원읍 신례리 산 2-4번지 | 332,070 |"
     },
     {
      "name": "저지오름",
      "location": "제주시 한경면 저지리 산50-1, 산50-6, 산51번지",
      "area_m2": 227704,
      "quote": "| 저지오름 | 제주시 한경면 저지리 산50-1, 산50-6, 산51번지 | 227,704 |"
     },
     {
      "name": "족은바리메",
      "location": "제주시 애월읍 상가리 산 124번지",
      "area_m2": 688020,
      "quote": "| 족은바리메 | 제주시 애월읍 상가리 산 124번지 | 688,020 |"
     },
     {
      "name": "쳇망오름(가시)",
      "location": "서귀포시 표선면 가시리 산 158-2번지 일대",
      "area_m2": 140916,
      "quote": "| 쳇망오름(가시) | 서귀포시 표선면 가시리 산 158-2번지 일대 | 140,916 |"
     },
     {
      "name": "후곡악",
      "location": "서귀포시 성산읍 수산리 4504번지",
      "area_m2": 54168,
      "quote": "| 후곡악 | 서귀포시 성산읍 수산리 4504번지 | 54,168 |"
     }
    ]
   },
   "validity": {
    "valid_from": "2026-05-08",
    "valid_until": null,
    "until": "별도 고시일까지",
    "locator": "3. 가. 표, 6.",
    "quote": "6. 시행일: 2026. 5. 8.",
    "period": {
     "quote": "2026. 5. 8. ~ / 별도 고시일까지"
    }
   },
   "enforcement_status": "in_force_until_notice",
   "status_note": "끝나는 날이 정해져 있지 않다. 해제나 변경 고시가 나왔는지 확인해야 한다. 2026-11-23에 게시판 제목 검색으로 받은 목록에는 이 고시 뒤의 변경 고시가 없었다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "탐방로가 있는 국·공유지 오름의 정상부와 사면",
     "locator": "3. 나.",
     "quote": "탐방로가 있는 국·공유지 오름 정상부 및 오름사면에서 이뤄지는 차마를 이용한 출입, 취사, 야영 행위를 제한함",
     "acts": [
      "차마를 이용한 출입",
      "취사",
      "야영"
     ],
     "conditions": []
    }
   ],
   "exceptions": {
    "locator": "5.",
    "items": [
     {
      "summary": "군사 목적상 출입이 필요한 경우",
      "quote": "가. 군사 목적상 출입이 필요한 경우"
     },
     {
      "summary": "국·공유지를 임차하거나 관리하는 지역주민의 영농 출입",
      "quote": "해당 지역주민이 영농행위 등을 위하여 출입하는 경우"
     },
     {
      "summary": "오름의 생태·경관 보전 사업을 위한 출입",
      "quote": "다. 오름의 생태·경관을 보전하기 위한 사업을 하기 위하여 출입하는 경우"
     },
     {
      "summary": "자연재해의 예방·응급대책·복구와 구호를 위한 출입",
      "quote": "자연재해의 예방·응급대책 및 복구 등을 위한 활동 및 구호 등에 필요한 조치를 위하여 출입하는 경우"
     },
     {
      "summary": "국유림 경영·관리를 위한 출입",
      "quote": "국유림 경영·관리를 위하여 출입하는 경우"
     },
     {
      "summary": "산림경영계획, 산림보호, 산림유전자원보호구역의 보전·관리를 위한 출입",
      "quote": "산림유전자원보호구역의 보전·관리를 위하여 출입하는 경우"
     },
     {
      "summary": "차마로 도로를 통행하는 경우",
      "quote": "사. 차마를 이용해 도로를 통행하는 경우"
     },
     {
      "summary": "도지사가 인정하는 학술조사·연구, 재해 조치, 공무수행, 행사 등",
      "quote": "도지사가 인정하는 각종 행사에 필요한 경우"
     }
    ]
   },
   "penalties": [
    {
     "id": "X1",
     "violation": "출입·취사·야영행위의 제한 위반",
     "type": "과태료",
     "amount_krw_max": 2000000,
     "locator": "4.",
     "quote": "「자연환경보전법」제66조제2항에 의거 200만원 이하의 과태료 부과",
     "law": {
      "src": "L07",
      "locator": "제66조제2항제4호",
      "quote": "제40조에 따른 입목의 벌채, 토지의 형질변경, 출입ㆍ취사ㆍ야영행위의 제한을 위반한 사람"
     }
    }
   ],
   "open_questions": [
    "제한되는 것이 '차마를 이용한' 출입·취사·야영인지, 걸어서 들어가 하는 취사·야영도 포함하는지. 제목은 '차마 출입·취사·야영'이고 본문은 '차마를 이용한 출입, 취사, 야영'이다. 문언만으로 정하지 않는다.",
    "고시의 둘째 첨부(기타사항, PDF)는 받지 않았다. 위치도가 들어 있을 수 있다.",
    "고시문은 근거 법률의 이름을 한 곳에서 '법률'로 적었다. 제주특별법 제365조를 가리키는 것으로 읽었다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-personal-mobility-duties",
   "place_types": [
    "mobility"
   ],
   "title": "개인형 이동장치의 무단방치 금지와 이용자·대여 사업자 준수사항",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "JO31",
    "document": "제주특별자치도 개인형 이동장치 이용 안전 증진 조례",
    "version": "조문 시행일 2021-05-20(수집본), 제주특별자치도조례 제2818호(2021-05-20 제정)",
    "provisions": [
     "제2조",
     "제8조",
     "제9조",
     "제10조"
    ],
    "url": "https://www.law.go.kr/자치법규/제주특별자치도개인형이동장치이용안전증진조례",
    "retrieved_at": "2026-11-23",
    "local_text": ".local/cards-src/jeju-personal-mobility-duties/JO31.txt",
    "text_sha256": "29da9a3422c46a7f9f06aed687bde9c2bd950c7323c3a4b4ccab48482a797f45"
   },
   "legal_basis": {
    "locator": "조례 제2조제1호",
    "quote": "“개인형 이동장치”란 「도로교통법」 제2조제19호의2호에 따른 이동장치를 말한다",
    "provisions": []
   },
   "obligation_type": "금지와 노력 의무(조례에 벌칙 조문 없음)",
   "target_activity": "개인형 이동장치(전동킥보드 등)의 이용, 주차, 대여",
   "target_area": {
    "type": "jurisdiction",
    "value": "제주특별자치도 전역",
    "resolvable_from_text": true,
    "note": "조례라 제주도 전역에 적용된다. 우도면 안의 대여 이동수단 운행제한은 별도 공고(우도 운행제한 카드)에 있다.",
    "locator": "조례 제2조제2호·제3호",
    "quote": "“이용자”란 개인형 이동장치를 이용하는 사람을 말한다"
   },
   "validity": {
    "valid_from": null,
    "valid_until": null,
    "note": "조례의 조문이라 기간이 없다. 2021-05-20에 제정된 뒤 개정 이력이 수집본에 없다."
   },
   "enforcement_status": "in_force",
   "status_note": "조문은 시행 중이다. 그러나 조례 11개 조에는 벌칙·과태료 조문이 없고('과태료', '벌칙'이 든 조문이 없다), 이용자와 대여 사업자의 준수사항은 '노력하여야 한다'로 적혀 있다. 면허, 안전모, 승차정원, 범칙금 같은 실제 의무는 「도로교통법」에 있고 이 카드에 없다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "개인형 이동장치의 무단방치",
     "locator": "조례 제8조",
     "quote": "개인형 이동장치는 별도의 주차시설에 보관하여야 하며, 무단으로 방치하면 안된다",
     "acts": [
      "무단방치"
     ],
     "conditions": []
    }
   ],
   "duties": {
    "note": "'준수하도록 노력하여야 한다'로 적힌 노력 의무다. 위반에 대한 벌칙은 조례에 없다.",
    "users": {
     "locator": "조례 제9조",
     "quote": "이용자는 다음 각 호의 사항을 준수하도록 노력하여야 한다",
     "items": [
      {
       "summary": "안전모 등 보호 장구 착용",
       "quote": "안전사고 예방을 위해 안전모 등 보호 장구 착용"
      },
      {
       "summary": "교통과 통행에 방해되지 않게 주차질서 이행",
       "quote": "교통과 통행에 방해되지 않도록 주차질서 이행"
      },
      {
       "summary": "「도로교통법」에 따른 운전자의 의무 준수",
       "quote": "「도로교통법」에 따른 운전자의 의무 준수사항 이행"
      }
     ]
    },
    "rental_operators": {
     "locator": "조례 제10조",
     "quote": "대여 사업자는 개인형 이동장치의 이용안전 증진을 위하여 다음 각 호의 사항을 준수하도록 노력하여야 한다",
     "items": [
      {
       "summary": "대여·반납 장소의 지정 운영",
       "quote": "개인형 이동장치 대여 및 반납 장소의 지정 운영"
      },
      {
       "summary": "안전장비 제공",
       "quote": "개인형 이동장치 이용에 따른 안전장비의 제공"
      },
      {
       "summary": "피해 배상을 위한 보험 가입과 보장범위 안내",
       "quote": "인적ㆍ물적 피해 배상을 위한 보험 가입 및 보장범위 안내"
      },
      {
       "summary": "안전 운행 가이드라인과 운전자 준수사항 안내문 부착",
       "quote": "안전 운행 가이드라인 및 운전자 준수사항 안내문 부착"
      },
      {
       "summary": "무단방치된 이동장치의 신속한 이동 조치",
       "quote": "무단방치 개인형 이동장치에 대한 신속한 이동 조치"
      },
      {
       "summary": "그 밖에 도지사가 필요하다고 인정하는 사항",
       "quote": "도지사가 필요하다고 인정하는 사항"
      }
     ]
    }
   },
   "penalties": [],
   "related": [
    {
     "relation": "우도면의 대여 이동수단 운행제한",
     "card_id": "udo-vehicle-restriction-2026-715",
     "note": "우도면 안에서 대여 목적으로 운행하는 개인형 이동장치는 운행제한 대상이다(공고의 기간은 2026-07-31까지)"
    }
   ],
   "open_questions": [
    "면허, 안전모 착용, 승차정원, 통행 방법, 범칙금 등 「도로교통법」의 개인형 이동장치 규정은 이 카드에 옮기지 않았다. 조례 제9조제3호가 그 법을 가리킨다.",
    "무단방치(R1)를 어긴 경우의 조치(견인, 과태료 등)는 조례에 없다. 다른 법령이나 조례에 있는지 확인하지 않았다.",
    "조례 제7조의 주차시설이 어디에 설치됐는지는 받지 않았다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-relative-conservation-area",
   "place_types": [
    "conservation-area"
   ],
   "title": "상대보전지역에서의 행위제한",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "L01",
    "document": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법",
    "version": "시행 2026-11-13, 법률 제21640호(2026-05-12 타법개정)",
    "provisions": [
     "제356조",
     "제355조제2항·제4항(준용)",
     "제357조제1항(관련)",
     "제358조의2",
     "제473조제2항제2호"
    ],
    "url": "https://www.law.go.kr/법령/제주특별자치도설치및국제자유도시조성을위한특별법",
    "retrieved_at": "2026-11-22",
    "local_text": ".local/laws/jeju-special-act-relative-conservation.txt",
    "text_sha256": "382d47f3042408e6287b6adbffb185f08ce4b32d43671b4d6b6bf7897e0fb3de"
   },
   "additional_sources": [
    {
     "source_id": "O01",
     "document": "제주특별자치도 보전지역 관리에 관한 조례",
     "version": "시행 2025-12-31, 제주특별자치도조례 제4212호(2025-12-31 일부개정)",
     "version_check": "법령정보센터 연혁 목록의 첫 항목과 같은 판본이다(2026-11-22 관측)",
     "provisions": [
      "제2조제2항",
      "제4조",
      "제7조",
      "제8조",
      "제17조"
     ],
     "url": "https://www.law.go.kr/자치법규/제주특별자치도보전지역관리에관한조례",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/ordinances/jeju-conservation-area-ordinance.txt",
     "text_sha256": "856e4f2c52c8d05b07ab6f1f59ca4dfca8bfd0a47fc394b1379615a4670ee31c"
    },
    {
     "source_id": "N04",
     "document": "제주특별자치도고시 제2025-180호(관리보전지역 해제 및 절대‧상대보전지역 지정, 지형도면 고시)",
     "published": "2025-07-25",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/notices/N_62647.txt",
     "text_sha256": "b86291de7a5f2f63b001aae87c6e88eda1788a6bfae96e2603694a5fed614375"
    },
    {
     "source_id": "N04a",
     "document": "제주특별자치도고시 제2019-116호(절대‧상대‧관리 보전지역 결정(변경) 및 지형도면 고시)",
     "published": "2019-07-15",
     "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/notices/N_35966.txt",
     "text_sha256": "d3d6d24e0446da3bc0bb3ee3279ac0402be961ccf909145184ecc9d2c3534eb8"
    },
    {
     "source_id": "O01-A5-2",
     "document": "제주특별자치도 보전지역 관리에 관한 조례 별표 5의2(원상회복 이행기간)",
     "version": "시행 2025-12-31 판본의 별표",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/annexes/O01/22708261.txt",
     "text_sha256": "79cf7e80cbdc380df78ed7c5ed494cad0e270001a1d6554062ccdc94074c23e1"
    },
    {
     "source_id": "O01-A1",
     "document": "제주특별자치도 보전지역 관리에 관한 조례 별표 1(보전지구별 등급지정기준)",
     "version": "시행 2025-12-31 판본의 별표",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/annexes/O01/22708251.txt",
     "text_sha256": "e9154e83b909186b60e73a1197714d9d4fc1f0b4c617aa403652c4a0802bcaf3"
    }
   ],
   "obligation_type": "금지(허가 시 예외)",
   "target_activity": "상대보전지역 안에서의 건축, 시설 설치, 형질변경 등",
   "target_area": {
    "type": "designated_zone",
    "value": "도지사가 지정·고시한 상대보전지역",
    "resolvable_from_text": false,
    "note": "어느 땅이 상대보전지역인지는 지정 고시와 구역도로 정해진다. 구역 데이터를 연결하기 전에는 특정 위치에 대해 판정하지 않는다.",
    "locator": "제356조제3항, 제355조제2항(준용)",
    "quote": "상대보전지역에 관하여는 제355조제2항ㆍ제4항을 준용한다",
    "applied": {
     "quote": "도조례로 정하는 바에 따라 지체 없이 고시하여야 한다"
    },
    "notice_requirements": {
     "src": "O01",
     "locator": "조례 제4조",
     "summary": "지정·변경 시 내역, 지형도면 등, 사유를 고시한다",
     "quote": "다음 각 호의 사항을 고시하여야 한다"
    },
    "designated_areas": {
     "src": "N04",
     "locator": "고시 제2025-180호 4. 나. 절대‧상대보전지역 지정 표",
     "note": "면적은 고시문의 표에서 읽은 것이다(변경 후 값). 어느 필지가 해당하는지는 지형도면이 있어야 안다.",
     "jeju_total": {
      "summary": "제주 전체: 절대보전지역 202,195,020㎡, 상대보전지역 14,540,120㎡",
      "absolute_m2": 202195020,
      "relative_m2": 14540120,
      "quote": "| 전체 | 합 계 | 214,489,437 | 216,735,140 | 증)2,245,703 || 절대보전지역 | 201,974,033 | 202,195,020 | 증)220,987 || 상대보전지역 | 12,515,404 | 14,540,120 | 증)2,024,716 |"
     },
     "udo": {
      "summary": "우도면: 절대보전지역 1,069,157㎡, 상대보전지역 15,870㎡. 이 고시에서 변동 없음",
      "absolute_m2": 1069157,
      "relative_m2": 15870,
      "quote": "| 우도면 | 소계 | 1,085,027 | 1,085,027 | - || 절대보전지역 | 1,069,157 | 1,069,157 | - || 상대보전지역 | 15,870 | 15,870 | - |"
     },
     "udo_first_designation": {
      "src": "N04a",
      "locator": "고시 제2019-116호의 절대‧상대보전지역 표",
      "summary": "우도면에 처음 지정된 고시. 기정 값이 없고 절대보전지역 1,069,452㎡, 상대보전지역 15,575㎡가 새로 생겼다. 합계는 지금과 같고 둘 사이의 배분만 295㎡ 다르다",
      "published": "2019-07-15",
      "quote": "| 우도면 | 소계 | - | 1,085,027 | 1,085,027 || 절대보전지역 | - | 1,069,452 | 1,069,452 || 상대보전지역 | - | 15,575 | 15,575 |"
     }
    }
   },
   "designation": {
    "authority": "도지사",
    "purpose": {
     "summary": "자연환경의 보전과 적정한 개발의 유도",
     "locator": "제356조제1항",
     "quote": "자연환경의 보전과 적정한 개발을 유도하기 위한 지역"
    },
    "procedure": {
     "summary": "지정과 변경 모두 도의회의 동의가 필요하다",
     "locator": "제356조제1항",
     "quote": "도지사는 도의회의 동의를 받아 다음 각 호의 어느 하나에 해당하는 지역을 자연환경의 보전과 적정한 개발을 유도하기 위한 지역"
    },
    "criteria": [
     {
      "id": "D1",
      "summary": "오름, 하천, 계곡, 주요도로변, 해안 등 생태계 또는 경관보전이 필요한 지역",
      "locator": "제356조제1항제1호",
      "quote": "오름ㆍ하천ㆍ계곡ㆍ주요도로변ㆍ해안 등 생태계 또는 경관보전이 필요한 지역"
     },
     {
      "id": "D2",
      "summary": "절대보전지역을 제외한 지역 중 보전할 필요가 있는 지역",
      "locator": "제356조제1항제2호",
      "quote": "절대보전지역을 제외한 지역 중 보전할 필요가 있는 지역",
      "detail": {
       "src": "O01",
       "locator": "조례 제2조제2항",
       "summary": "보전지구별 등급지정기준(별표 1)의 지하수자원·생태계·경관보전지구 2등급 지역",
       "quote": "상대보전지역 지정기준은 보전지구별 등급지정기준 별표 1의 지하수자원ㆍ생태계ㆍ경관보전지구 2등급 지역으로 한다",
       "grade2_criteria": {
        "src": "O01-A1",
        "locator": "조례 별표 1",
        "summary": "상대보전지역 지정기준인 '보전지구 2등급'의 내용",
        "items": [
         {
          "zone": "지하수자원보전지구 2등급",
          "summary": "지하수 오염취약성 높음. 토양요소는 미악통, 암석지, 용암류. 투수성 지질요소는 곶자왈, 오름, 스코리아층",
          "quote": "미악통, 암석지, 용암류"
         },
         {
          "zone": "생태계보전지구 2등급",
          "summary": "희귀식물·특산식물 군락지, 자연림",
          "quote": "희귀식물, 특산식물 군락지"
         },
         {
          "zone": "경관보전지구 2등급",
          "summary": "경관평가점수 9점. H-L-근, 오름 지역 내 경작지",
          "quote": "H-L-근, 오름 지역내 경작지"
         }
        ]
       }
      }
     }
    ]
   },
   "validity": {
    "valid_from": null,
    "valid_until": null,
    "note": "기간이 정해진 규제가 아니다. 읽은 판본의 시행일은 2026-11-13이다."
   },
   "enforcement_status": "in_force",
   "status_note": "법령정보센터에서 2026-11-22에 연 판본의 표기에 따른 것이다. 이후의 개정은 반영하지 않는다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "상대보전지역 안에서 지정 목적에 위배되는 행위",
     "locator": "제356조제2항 본문",
     "quote": "건축물의 건축, 인공 구조물과 그 밖의 시설의 설치 및 토지의 형질변경 등이나 이와 유사한 행위를 할 수 없다",
     "acts": [
      "건축물의 건축",
      "인공 구조물과 그 밖의 시설의 설치",
      "토지의 형질변경",
      "이와 유사한 행위"
     ],
     "conditions": []
    }
   ],
   "permit_exceptions": {
    "summary": "아래 행위는 도지사의 허가를 받으면 할 수 있다",
    "permit_authority": "도지사",
    "locator": "제356조제2항 단서",
    "quote": "다음 각 호의 어느 하나에 해당하는 행위로서 도지사의 허가를 받은 경우에는 그러하지 아니하다",
    "items": [
     {
      "id": "E1",
      "summary": "절대보전지역에서 허가 대상인 공공 시설(국가·제주자치도가 시행하는 등산로, 산책로, 공원시설 등)의 설치",
      "locator": "제356조제2항제1호",
      "quote": "제355조제3항제1호에 해당하는 시설의 설치",
      "refers_to": "jeju-absolute-conservation-area#E1"
     },
     {
      "id": "E2",
      "summary": "절대보전지역에서 허가 대상인 나머지 행위(조례 제6조의 39개 호 포함)",
      "locator": "제356조제2항제2호",
      "quote": "제355조제3항제2호부터 제5호까지의 어느 하나에 해당하는 행위",
      "refers_to": "jeju-absolute-conservation-area#E2~E5"
     },
     {
      "id": "E3",
      "summary": "박물관·미술관의 건축",
      "locator": "제356조제2항제3호",
      "quote": "박물관ㆍ미술관의 건축",
      "tourism_relevant": true
     },
     {
      "id": "E4",
      "summary": "농림축수산업을 하거나 숙박·판매 등 소득과 연관되는 2층 이하 건축물의 건축(부대건축물, 부설 주차장 포함)",
      "locator": "제356조제2항제4호",
      "quote": "숙박, 판매 등의 소득과 연관되는 2층 이하의 건축물(부대건축물과 부설 주차장시설을 포함한다)의 건축",
      "tourism_relevant": true
     },
     {
      "id": "E5",
      "summary": "취락지구, 지구단위계획구역, 지목이 대인 토지에서의 2층 이하 건축물의 건축",
      "locator": "제356조제2항제5호",
      "quote": "지목이 대(垈)인 토지에서의 2층 이하 건축물의 건축"
     },
     {
      "id": "E6",
      "summary": "도로, 관측시설, 배수로와 농림축수산업에 부수되는 구조물·시설의 설치",
      "locator": "제356조제2항제6호",
      "quote": "농업ㆍ임업ㆍ축산업ㆍ수산업에 부수되는 인공 구조물 또는 시설의 설치"
     },
     {
      "id": "E7",
      "summary": "수목의 벌채 또는 토석의 채취",
      "locator": "제356조제2항제7호",
      "quote": "수목의 벌채 또는 토석의 채취"
     },
     {
      "id": "E8",
      "summary": "이동이 쉽지 않은 물건의 설치 또는 퇴적",
      "locator": "제356조제2항제8호",
      "quote": "이동이 쉽지 아니한 물건의 설치 또는 퇴적"
     },
     {
      "id": "E9",
      "summary": "그 밖에 도조례로 정하는 종류와 규모의 건축, 시설 설치, 형질변경",
      "locator": "제356조제2항제9호",
      "quote": "그 밖에 도조례로 정하는 종류와 규모의 건축물의 건축, 인공 구조물ㆍ시설물의 설치 또는 토지의 형질변경",
      "delegated_to": "O01",
      "detail": {
       "src": "O01",
       "locator": "조례 제7조",
       "quote": "상대보전지역 안에서 도지사의 허가를 받아 할 수 있는 행위는 다음 각 호와 같다",
       "item_count": 15,
       "tourism_relevant_note": "tourism_relevant 표시는 작성자가 관광·탐방 기획과 관련 있다고 본 호이며 검수하지 않았다",
       "items": [
        {
         "no": "1",
         "summary": "학교의 설치",
         "quote": "학교의 설치"
        },
        {
         "no": "2",
         "summary": "농어촌 관광휴양사업 시설의 설치",
         "quote": "농어촌 관광휴양사업 시설의 설치",
         "tourism_relevant": true
        },
        {
         "no": "3",
         "summary": "10만제곱미터 이하의 청소년수련원·청소년야영장의 설치",
         "quote": "10만제곱미터 이하의 청소년수련원 및 청소년야영장의 설치",
         "tourism_relevant": true,
         "limit": {
          "summary": "건축물은 2층 이하, 연면적 1천650제곱미터 이하",
          "quote": "2층 이하로서 연면적 1천650제곱미터 이하의 것에 한정한다"
         }
        },
        {
         "no": "4",
         "summary": "10만제곱미터 미만의 묘지, 연면적 3만3천제곱미터 이하의 화장시설·봉안시설",
         "quote": "10만제곱미터 미만의 묘지이거나 연면적 3만3천제곱미터 이하의 화장시설 및 봉안시설"
        },
        {
         "no": "5",
         "summary": "체육시설의 설치(승마장은 1만6천500제곱미터 이하)",
         "quote": "체육시설의 설치(승마장인 경우는 1만6천500제곱미터 이하인 경우에 한정한다)",
         "tourism_relevant": true,
         "limit": {
          "summary": "건축물은 2층 이하, 연면적 500제곱미터 이하(승마장 부설건축물은 3천300제곱미터 이하)",
          "quote": "건축물은 2층 이하로서 연면적 500제곱미터 이하"
         }
        },
        {
         "no": "6",
         "summary": "자연환경을 현저히 훼손하지 않는 범위의 초지·농지 조성",
         "quote": "자연환경을 현저히 훼손하지 아니하는 범위에서 초지 및 농지의 조성"
        },
        {
         "no": "7",
         "summary": "지하자원의 탐사 및 채광",
         "quote": "지하자원의 탐사 및 채광"
        },
        {
         "no": "8",
         "summary": "부지면적 3천300제곱미터 이하의 노외주차장",
         "quote": "노외주차장(부지면적 3천300제곱미터 이하인 것에 한정한다)의 설치",
         "tourism_relevant": true,
         "limit": {
          "summary": "건축물은 연면적 100제곱미터 이하의 관리용 건축물만",
          "quote": "연면적 100제곱미터 이하의 관리용 건축물에 한정한다"
         }
        },
        {
         "no": "9",
         "summary": "소공원, 간이휴게소, 피크닉장, 야외공연장, 잔디광장, 야영장, 낚시터, 관망대, 조경시설, 해녀탈의장, 상여보관소",
         "quote": "소공원, 간이휴게소, 피크닉장, 야외공연장, 잔디광장, 야영장, 낚시터, 관망대, 조경시설",
         "tourism_relevant": true,
         "condition": {
          "summary": "상대보전지역의 관리에 지장이 없는 범위",
          "quote": "상대보전지역의 관리에 지장이 없는 범위에서"
         },
         "limit": {
          "summary": "건축물은 2층 이하, 연면적 330제곱미터 이하",
          "quote": "건축물은 2층 이하로서 연면적 330제곱미터 이하인 것에 한정한다"
         },
         "also": {
          "summary": "해녀탈의장, 상여보관소",
          "quote": "해녀탈의장, 상여보관소"
         }
        },
        {
         "no": "10",
         "summary": "발전소의 건설",
         "quote": "발전소의 건설"
        },
        {
         "no": "11",
         "summary": "재활용시설 중 수집·보관시설의 설치",
         "quote": "재활용시설 중 수집ㆍ보관시설의 설치"
        },
        {
         "no": "12",
         "summary": "도지사가 특히 필요하다고 인정하는 가설건축물(존치기간 6개월 이내)",
         "quote": "도지사가 특히 필요하다고 인정하여 허가하는 가설건축물 축조(존치기간이 6월 이내의 것에 한정한다",
         "tourism_relevant": true
        },
        {
         "no": "13",
         "summary": "휴양펜션업 시설의 설치",
         "quote": "휴양펜션업 시설의 설치",
         "tourism_relevant": true
        },
        {
         "no": "14",
         "summary": "「건축법 시행령」 별표 1의 건축물 중 조례가 열거한 10개 목(근린생활시설, 종교집회장, 노유자시설, 업무시설, 주유소 등)과 그 규모 제한",
         "quote": "영 별표 1에 따른 건축물 중 다음 각 목의 어느 하나에 해당하는 시설의 설치",
         "sample": {
          "summary": "예: 제1종 근린생활시설 일부는 2층 이하, 연면적 330제곱미터 이하",
          "quote": "제1종 근린생활시설 중 가목ㆍ나목ㆍ아목의 건축물로서 2층 이하이고 연면적 330제곱미터 이하인 것"
         },
         "note": "10개 목을 모두 옮기지 않았다. 별표 1의 각 목이 어떤 시설인지는 읽지 않았다"
        },
        {
         "no": "15",
         "summary": "제주자치도가 시설하는 폐기물처리시설(도서지역에 한정)",
         "quote": "폐기물처리시설의 설치(도서지역에 한정한다)"
        }
       ]
      }
     }
    ]
   },
   "permit_procedure": {
    "src": "O01",
    "locator": "조례 제8조",
    "application": {
     "summary": "별지 제1호서식의 신청서에 토지 소유권·사용권 증명 서류, 공사·사업 관련 도서, 설계도서 등을 붙여 낸다",
     "quote": "신청서를 제출하여 도지사의 허가를 받아야 한다"
    },
    "processing": {
     "summary": "특별한 사유가 없으면 5일 이내에 처분한다. 심의나 관계기관 협의 기간은 빼고 센다",
     "days": 5,
     "quote": "특별한 사유가 없는 한 5일 이내"
    },
    "refusal": {
     "summary": "불허가 시 사유를 서면으로 알린다",
     "quote": "불허가 처분 사유를 서면으로 알려야 한다"
    }
   },
   "grandfathering": {
    "summary": "지정 당시 이미 인가·허가·승인을 받아 착수한 공사나 사업은 허가 없이 계속할 수 있다(제355조제4항 준용)",
    "locator": "제356조제3항, 제355조제4항",
    "quote": "도지사의 허가를 받지 아니하고 그 공사 또는 사업을 계속 시행할 수 있다"
   },
   "delegations": [
    {
     "to": "O01",
     "document": "제주특별자치도 보전지역 관리에 관한 조례",
     "text_read": true,
     "matters": [
      {
       "law": "제356조제1항제2호",
       "ordinance": "제2조제2항",
       "filled_in": "designation.criteria[D2].detail"
      },
      {
       "law": "제355조제2항(준용)",
       "ordinance": "제4조",
       "filled_in": "target_area.notice_requirements"
      },
      {
       "law": "제356조제2항제9호",
       "ordinance": "제7조",
       "filled_in": "permit_exceptions.items[E9].detail"
      },
      {
       "law": "제356조제2항(허가 절차)",
       "ordinance": "제8조",
       "filled_in": "permit_procedure"
      },
      {
       "law": "제358조의2제3항",
       "ordinance": "제17조",
       "filled_in": "penalties[X2].procedure"
      }
     ]
    }
   ],
   "penalties": [
    {
     "id": "X1",
     "violation": "상대보전지역에서 제356조제2항을 위반한 행위",
     "type": "형벌",
     "summary": "2년 이하의 징역 또는 2천만원 이하의 벌금",
     "imprisonment_max_years": 2,
     "fine_max_krw": 20000000,
     "locator": "제473조제2항제2호",
     "quote": "다음 각 호의 어느 하나에 해당하는 자는 2년 이하의 징역 또는 2천만원 이하의 벌금에 처한다",
     "applies_quote": {
      "quote": "상대보전지역에서 제356조제2항을 위반한 행위를 한 자"
     }
    },
    {
     "id": "X2",
     "violation": "제356조제2항을 위반한 행위",
     "type": "원상회복 명령",
     "summary": "도지사가 기간을 정해 원상회복을 명할 수 있고, 이행하지 않으면 대집행할 수 있다",
     "locator": "제358조의2제1항제2호·제2항",
     "quote": "제356조제2항을 위반한 행위를 한 자",
     "order": {
      "quote": "일정한 기간을 정하여 원상회복을 명할 수 있다"
     },
     "follow_up": {
      "quote": "「행정대집행법」에 따라 대집행할 수 있다"
     },
     "procedure": {
      "src": "O01",
      "locator": "조례 제17조",
      "summary": "별표 5의2의 이행기간을 정해 서면으로 통지한다. 1회에 한해 연장할 수 있다",
      "quote": "별표 5의2에 따른 원상회복 이행기간을 정하여",
      "extension": {
       "quote": "1회에 한정하여 그 기간을 연장할 수 있다"
      },
      "periods": {
       "src": "O01-A5-2",
       "locator": "조례 별표 5의2",
       "needs_table_check": true,
       "note": "기간과 세부 구분의 짝은 표의 칸 안에 적힌 순서로 맞춘 것이다. 추출한 글에는 행 구분이 남지 않으므로 원본 표로 확인해야 한다.",
       "items": [
        {
         "act": "건축물, 인공 구조물과 그 밖의 시설의 설치나 이와 유사한 행위",
         "quote": "1. 건축물, 인공 구조물과 그 밖의 시설의 설치나 이와 유사한 행위",
         "cases": [
          {
           "summary": "연면적 100제곱미터 이하이고 콘크리트·철근을 쓰지 않은 건축물·공작물의 신축·증축",
           "months": 3,
           "quote": "가. 연면적이 100제곱미터 이하로서 콘크리트 및 철근이 사용되지 않은 건축물 또는 공작물의 신축 또는 증축"
          },
          {
           "summary": "연면적 100제곱미터 초과 또는 콘크리트·철근을 쓴 건축물·공작물의 신축·증축",
           "months": 6,
           "quote": "나. 연면적이 100제곱미터를 초과하거나 콘크리트 또는 철근이 사용된 건축물 또는 공작물의 신축 또는 증축"
          }
         ],
         "periods": {
          "quote": "3개월 / 6개월"
         }
        },
        {
         "act": "토지의 형질변경(공유수면 매립), 토지의 분할, 도로의 신설이나 이와 유사한 행위",
         "quote": "2. 토지의 형질변경(공유수면 매립), 토지의 분할, 도로의 신설이나 이와 유사한 행위",
         "cases": [
          {
           "summary": "전체 면적 100제곱미터 이하",
           "months": 3,
           "quote": "가. 전체 면적이 100제곱미터 이하"
          },
          {
           "summary": "전체 면적 100제곱미터 초과",
           "months": 6,
           "quote": "나. 전체 면적이 100제곱미터 초과"
          }
         ]
        },
        {
         "act": "수목의 벌채나 이와 유사한 행위",
         "quote": "3. 수목의 벌채나 이와 유사한 행위",
         "cases": [
          {
           "summary": "전체 면적 100제곱미터 이하",
           "months": 3
          },
          {
           "summary": "전체 면적 100제곱미터 초과",
           "months": 6
          }
         ]
        },
        {
         "act": "흙·돌 등의 채취나 이와 유사한 행위",
         "quote": "4. 흙ㆍ돌 등의 채취나 이와 유사한 행위",
         "cases": [
          {
           "summary": "채취·채굴량 100세제곱미터 이하",
           "months": 2,
           "quote": "가. 채취 또는 채굴량이 100세제곱미터 이하"
          },
          {
           "summary": "100세제곱미터 초과 200세제곱미터 이하",
           "months": 4,
           "quote": "나. 채취 또는 채굴량이 100세제곱미터 초과 200세제곱미터 이하"
          },
          {
           "summary": "200세제곱미터 초과",
           "months": 6,
           "quote": "다. 채취 또는 채굴량이 200세제곱미터 초과"
          }
         ],
         "periods": {
          "quote": "2개월 / 4개월 / 6개월"
         }
        }
       ]
      }
     }
    }
   ],
   "related": [
    {
     "relation": "상위 단계",
     "card_id": "jeju-absolute-conservation-area",
     "note": "허가 예외 E1·E2는 절대보전지역 카드의 허가 예외를 그대로 가져온다. 상대보전지역의 허가 범위가 더 넓다."
    },
    {
     "relation": "관리보전지역과 부속도서",
     "locator": "제357조제1항",
     "note": "관리보전지역은 부속도서를 제외한 지역에서 지정한다고 읽힌다. 고시문에서도 우도면에는 절대보전지역과 상대보전지역만 있고, 관리보전지역 수치는 2019-07-15 고시에서 없어졌다. 조례 제2조제2항의 '보전지구 2등급' 기준이 관리보전지역이 없는 우도에서 어떻게 적용됐는지는 확인하지 못했다.",
     "quote": "제주자치도의 부속도서를 제외한 지역 중 지하수자원ㆍ생태계 및 경관을 보전하기 위하여 필요한 지역을 관리보전지역으로 지정할 수 있다"
    }
   ],
   "open_questions": [
    "'이와 유사한 행위'의 범위. 시설을 설치하지 않는 탐방·체험 활동이 여기에 드는지는 문언만으로 판단하지 않는다.",
    "본문의 금지 목록에는 벌채와 토석 채취가 없는데 허가 대상 제7호에는 있다. '등'에 포함된다고 읽는 것이 자연스러우나 문언만으로 단정하지 않는다.",
    "E4의 '숙박, 판매 등의 소득과 연관되는 2층 이하의 건축물'에는 이 조문상 면적 제한이 없다. 용도지역, 건축, 숙박업 등 다른 법령의 제한은 이 카드에 없다.",
    "조례 제7조제14호가 인용하는 「건축법 시행령」 별표 1은 읽지 않았다. 별표 5의2의 이행기간과 세부 구분의 짝은 원본 표로 확인이 필요하다.",
    "조례 제7조 각 호가 인용하는 개별 법령 조문은 읽지 않았다.",
    "허가의 판단 기준. 조례 제8조는 서류와 처리 기간만 정한다.",
    "우도면의 상대보전지역 15,870㎡가 어느 필지인지. 지형도면이 있어야 안다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "jeju-rental-car-supply-control-2026-3044",
   "place_types": [
    "mobility"
   ],
   "title": "자동차대여사업 수급조절계획(렌터카 등록제한)",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-23",
   "reviewed_at": null,
   "source": {
    "source_id": "JN-2026-3044",
    "document": "제주특별자치도 공고 제2026-3044호",
    "published": "2026-09-16",
    "url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
    "retrieved_at": "2026-11-23",
    "local_text": ".local/notices/A_67780.txt",
    "text_sha256": "9140c4520c194f65eb04cf7dcdb3bb0d2281cb7ec2c4b89cc30f4798984c12d2"
   },
   "additional_sources": [
    {
     "source_id": "L01",
     "document": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법",
     "provisions": [
      "제427조의2"
     ],
     "version": "조문 시행일 2026-11-13(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-rental-car-supply-control-2026-3044/L01.txt",
     "text_sha256": "b3b63e584f86f71b059709b104e608e8d656da205a615148a770f0dfb34ee389"
    },
    {
     "source_id": "O05",
     "document": "제주특별자치도 여객자동차운수사업 조례",
     "provisions": [
      "제51조"
     ],
     "version": "조문 시행일 2026-06-30(수집본)",
     "retrieved_at": "2026-11-22",
     "local_text": ".local/cards-src/jeju-rental-car-supply-control-2026-3044/O05.txt",
     "text_sha256": "91e2b9f8f1c50b56df65b51fea41259b9cc126aea80e53b07db60a7b10a9333a"
    }
   ],
   "legal_basis": {
    "locator": "공고 전문",
    "quote": "「제주특별법」제427조의2(자동차대여사업 수급조절계획의 수립 등에 관한 특례)",
    "provisions": [
     {
      "src": "L01",
      "provision": "제주특별법 제427조의2제3항",
      "summary": "도지사는 수급조절계획에 따라 자동차대여사업의 등록을 3년 범위에서 제한할 수 있고 2년 단위로 연장할 수 있다",
      "quote": "도지사는 수급조절계획에 따라 자동차대여사업의 등록을 3년의 범위에서 일정 기간 제한할 수 있다"
     },
     {
      "src": "O05",
      "provision": "「여객자동차운수사업 조례」 제51조제2항",
      "summary": "수급조절계획은 2년 단위로 수립한다",
      "quote": "수급조절계획은 2년 단위로 수립하여야 한다"
     }
    ]
   },
   "obligation_type": "총량·등록제한",
   "target_activity": "제주도 안에서 자동차대여사업의 신규등록과 증차",
   "target_area": {
    "type": "jurisdiction",
    "value": "제주특별자치도 전역",
    "resolvable_from_text": true,
    "locator": "변경사항 ②",
    "quote": "제주도내 주사무소 및 영업소의 증차를 수반하는"
   },
   "validity": {
    "valid_from": "2026-09-21",
    "valid_until": "2028-09-20",
    "locator": "3., 변경사항",
    "quote": "3. 시 행 일: 2026. 9. 21.",
    "period": {
     "quote": "26. 9. 21. ~"
    },
    "note": "등록제한 기간은 공고문에 '26. 9. 21. ~ '28. 9. 20.(2년간)으로 적혀 있다. 직전 기간은 '24. 9. 21. ~ '26. 9. 20.이었다."
   },
   "enforcement_status": "in_force",
   "status_note": "2028-09-20에 끝난다. 그 뒤는 새 공고로 확인한다.",
   "figures": [
    {
     "name": "자동차대여사업 적정 공급규모",
     "value": 28499,
     "unit": "대",
     "previous": 28300,
     "quote": "(자동차대여사업 적정 공급규모) / - 28,499대",
     "previous_quote": {
      "quote": "(자동차대여사업 적정 공급규모) / - 28,300대"
     }
    }
   ],
   "restricted": [
    {
     "id": "R1",
     "scope": "신규등록",
     "locator": "변경사항 ①",
     "quote": "(신규등록의 제한)",
     "acts": [
      "자동차대여사업의 등록차량 신규등록"
     ],
     "detail": {
      "quote": "자동차대여사업의 등록차량"
     },
     "conditions": []
    },
    {
     "id": "R2",
     "scope": "변경등록",
     "locator": "변경사항 ②",
     "quote": "(변경등록의 제한)",
     "acts": [
      "대여사업용 차량의 증차",
      "증차를 수반하는 양도·양수 신고"
     ],
     "detail": {
      "quote": "대여사업용 차량의 증차차량"
     },
     "conditions": []
    }
   ],
   "exceptions": {
    "locator": "변경사항 ③",
    "quote": "(등록제한 예외)",
    "items": [
     {
      "summary": "감차목표를 완료한 업체의 양도·양수에 따른 등록",
      "quote": "도내 감차완료 업체(영업소 포함)끼리"
     },
     {
      "summary": "보조금으로 구입을 지원한 관광약자 리프트차량 5대 범위의 증차",
      "quote": "관광약자 리프트차량(5대)에 한하여"
     },
     {
      "summary": "초소형전기차 실증지원 사업용 차량의 예외는 이번 변경에서 삭제됨",
      "quote": "< 삭 제 >"
     }
    ]
   },
   "penalties": [],
   "open_questions": [
    "공고문에는 변경사항만 있다. 수급조절계획 전체와 감차목표는 받지 않았다.",
    "등록제한을 어긴 경우의 처분은 공고문에 없다.",
    "예외의 세부 조건(양도·양수 신고 수리 후 기한 등)은 표의 칸이 길어 일부만 옮겼다."
   ]
  },
  {
   "schema_version": "0.1-draft",
   "card_id": "udo-vehicle-restriction-2026-715",
   "place_types": [
    "island",
    "mobility"
   ],
   "title": "우도면 내 일부자동차 운행(통행)제한 명령",
   "evidence_grade": "extracted",
   "extracted_by": "model",
   "extracted_at": "2026-11-22",
   "reviewed_at": null,
   "source": {
    "source_id": "N01",
    "document": "제주특별자치도 공고 제2026-715호",
    "published": "2026-02-27",
    "issuer": "제주특별자치도지사",
    "amends": "제주특별자치도 공고 제2025-2407호(2025-07-15)",
    "url": "https://www.jeju.go.kr/tool/sido/file.jsp?mode=preview&fid=F2602271119526569&index=0",
    "retrieved_at": "2026-11-22",
    "local_text": ".local/notices/jeju-notice-2026-715.txt",
    "text_sha256": "08e29417a3f9155731391e4a16dfd1e015a719592ea78cb537d78364e0a2194f"
   },
   "legal_basis": {
    "locator": "전문",
    "quote": "제432조 및 제434조제6항, 「자동차관리법」 제25조, 「도로교통법」 제6조에 따라",
    "provisions": [
     {
      "source_id": "L01",
      "provision": "제432조",
      "text_read": true
     },
     {
      "source_id": "L01",
      "provision": "제434조제6항",
      "text_read": true
     },
     {
      "source_id": "L03",
      "provision": "제25조",
      "text_read": false
     },
     {
      "source_id": "L04",
      "provision": "제6조",
      "text_read": false
     }
    ]
   },
   "obligation_type": "금지",
   "target_activity": "우도면에서 일부 자동차·이동수단의 운행 및 통행",
   "target_area": {
    "value": "우도면 전역",
    "locator": "2",
    "quote": "우도면 전역"
   },
   "validity": {
    "valid_from": "2026-03-19",
    "valid_until": "2026-07-31",
    "locator": "3",
    "quote": "4차 연장 변경: 2026. 3. 19.~2026. 7. 31.",
    "history": [
     {
      "label": "최초",
      "from": "2017-08-01",
      "until": "2018-07-31"
     },
     {
      "label": "1차 연장",
      "from": "2018-08-01",
      "until": "2019-07-31"
     },
     {
      "label": "2차 연장",
      "from": "2019-08-01",
      "until": "2022-07-31"
     },
     {
      "label": "3차 연장",
      "from": "2022-08-01",
      "until": "2025-07-31"
     },
     {
      "label": "4차 연장",
      "from": "2025-08-01",
      "until": "2026-07-31"
     },
     {
      "label": "4차 연장 변경",
      "from": "2026-03-19",
      "until": "2026-07-31"
     }
    ]
   },
   "enforcement_status": "unconfirmed",
   "status_note": "이 공고문의 제한기간은 2026-07-31에 끝난다. 2026-08-01 이후의 연장 공고는 보도만 있고 원문을 찾지 못했다(수집 대상 목록 N07). valid_until 이후의 날짜에 대해서는 이 카드로 통과·저촉을 판정하지 않는다.",
   "restricted": [
    {
     "id": "R1",
     "scope": "전세버스 운송사업용 자동차와 자동차 대여사업용 자동차",
     "locator": "4 첫째 항목",
     "quote": "전세버스 운송사업용 자동차 및 같은 법 제28조에 따른 자동차 대여사업에 이용되는 자동차로서",
     "conditions": [
      {
       "id": "R1-가",
       "summary": "공고일 이후 우도면에 차고지를 설치하는 사업자의 자동차",
       "quote": "공고일 이후 우도면에 차고지를 설치하는 전세버스 운송사업자 및 자동차 대여사업자가 그 사업에 이용하는 자동차",
       "exclusions": [
        {
         "summary": "우도면에 차고지를 두고 이미 영업 중인 사업자의 자동차",
         "quote": "우도면에 차고지를 설치하여 기 영업 중인 전세버스 운송사업자 및 자동차 대여사업자가 사업에 이용하는 자동차는 제외한다"
        }
       ]
      },
      {
       "id": "R1-나",
       "summary": "우도면에서 이미 영업 중인 사업자가 변경등록으로 추가하는 자동차",
       "quote": "공고일 현재 우도면을 차고지로 하여 기 영업 중에 있는 전세버스 운송사업자 및 자동차 대여사업자가 차량대수 변경등록을 통해 추가로 그 사업에 이용하는 자동차",
       "exclusions": []
      },
      {
       "id": "R1-다",
       "summary": "본거지·차고지가 우도면이 아닌 사업자의 자동차",
       "quote": "등록된 본거지, 차고지가 우도면이 아닌 전세버스 운송사업자 및 자동차 대여사업자가 그 사업에 이용하는 자동차",
       "exclusions": [
        {
         "summary": "승차정원 16인승 전세버스, 제1종 저공해자동차인 대여자동차",
         "quote": "전세버스 운송사업에 사용되는 자동차 중 승차정원이 16인승인 자동차 및 자동차 대여사업에 사용되는 자동차 중 제1종 저공해자동차는 제외한다"
        }
       ],
       "definitions": [
        {
         "term": "제1종 저공해자동차",
         "summary": "전기자동차, 태양광자동차, 수소전기자동차",
         "quote": "제1종 저공해자동차를 말한다(전기자동차, 태양광자동차, 수소전기자동차)"
        }
       ]
      }
     ]
    },
    {
     "id": "R2",
     "scope": "우도면 안에서 대여 목적으로 운행하는 이동수단",
     "locator": "4 둘째 항목",
     "quote": "우도면 내에서 대여 목적으로 운행하는 다음 각 호의 이동수단",
     "conditions": [
      {
       "id": "R2-가",
       "summary": "사용신고를 하지 않은 이륜자동차",
       "quote": "사용신고를 하지 않은 이륜자동차",
       "exclusions": []
      },
      {
       "id": "R2-나",
       "summary": "원동기장치자전거와 개인형 이동장치",
       "quote": "원동기장치자전거 및 개인형 이동장치",
       "exclusions": [
        {
         "summary": "자전거로 분류되는 이동수단",
         "quote": "자전거로 분류되는 이동 수단은 제외한다"
        }
       ]
      },
      {
       "id": "R2-다",
       "summary": "공고일 이후 신규 등록·운행하는 이륜자동차",
       "quote": "공고일 이후 신규 등록·운행하는 이륜자동차",
       "exclusions": [
        {
         "summary": "전기를 동력원으로 하고 사용신고를 한 이륜자동차",
         "quote": "사용신고를 한 이륜자동차는 제외한다"
        }
       ]
      }
     ]
    },
    {
     "id": "R3",
     "scope": "의무보험 미가입 등으로 도로에서 운행할 수 없는 자동차",
     "locator": "4 셋째 항목",
     "quote": "「자동차손해배상 보장법」 제8조 본문에 따라 도로에서 운행할 수 없는 자동차",
     "conditions": []
    }
   ],
   "permitted_entry": {
    "locator": "5",
    "quote": "운행 제한 제외대상(우도면 반입 허용)",
    "items": [
     {
      "id": "P1",
      "summary": "교통약자가 이용하는 대여자동차",
      "quote": "교통약자 이용 대여자동차",
      "who": [
       {
        "summary": "장애의 정도가 심한 장애인",
        "quote": "장애의 정도가 심한 장애인"
       },
       {
        "summary": "65세 이상",
        "quote": "65세 이상인 자"
       },
       {
        "summary": "임신부",
        "quote": "임신부"
       },
       {
        "summary": "일시적으로 휠체어를 이용하는 사람",
        "quote": "일시적으로 휠체어를 이용하는 자"
       },
       {
        "summary": "위 교통약자를 동반하는 가족 또는 보호자",
        "quote": "교통약자를 동반하는 가족 또는 보호자"
       },
       {
        "summary": "영유아(7세 이하 취학 전 아동)를 동반한 사람",
        "quote": "7세 이하의 취학 전 아동"
       }
      ]
     },
     {
      "id": "P2",
      "summary": "제주도민 또는 우도면에 사업장을 등록한 자의 6개월 이상 장기 대여 차량",
      "quote": "제주도민 또는 우도면에 사업장을 등록한 자가 6개월 이상 장기 대여하는 차량"
     },
     {
      "id": "P3",
      "summary": "우도면 내 숙박시설을 이용하는 입도객의 대여자동차",
      "quote": "우도면 내 숙박시설을 이용하는 입도객이 운행하는 대여자동차"
     },
     {
      "id": "P4",
      "summary": "주민복리·농사·취재 목적 등으로 도지사가 인정하는 대여자동차",
      "quote": "도지사가 인정하는 대여자동차 등"
     }
    ],
    "proof": {
     "summary": "P1~P3은 신분증 또는 증명 서류 제시(임신부와 일시 휠체어 이용자는 육안 확인 가능). P4는 도지사 또는 시장의 승인 문서 제시",
     "quote": "신분증 또는 이를 증명할 서류 등을 제시하여야 하며"
    }
   },
   "penalties": [
    {
     "id": "X1",
     "violation": "「자동차관리법」 제25조제1항에 따른 운행제한 명령 위반",
     "basis": "「자동차관리법 시행령」 제20조",
     "type": "과태료",
     "amount_krw": 100000,
     "locator": "6 가",
     "quote": "10만원의 과태료 부과"
    },
    {
     "id": "X2",
     "violation": "「도로교통법」 제6조에 따른 통행금지 및 제한 위반",
     "basis": "「도로교통법 시행령」 제93조",
     "type": "범칙금",
     "amount_krw_range": [
      {
       "vehicle": "승합자동차 등",
       "min": 50000,
       "max": 90000,
       "quote": "승합자동차 등: 5~9만원"
      },
      {
       "vehicle": "승용자동차 등",
       "min": 40000,
       "max": 80000,
       "quote": "승용자동차 등: 4~8만원"
      },
      {
       "vehicle": "이륜자동차 등",
       "min": 30000,
       "max": 60000,
       "quote": "이륜자동차 등: 3~6만원"
      }
     ],
     "locator": "6 나"
    }
   ],
   "open_questions": [
    "2026-08-01 이후에도 같은 내용의 제한이 유효한지. 연장 공고 원문이 필요하다.",
    "전세버스 예외의 문언은 '승차정원이 16인승인 자동차'다. 16인승 미만이 포함되는지는 문언만으로 판단하지 않는다.",
    "R1-가·R1-나·R2-다의 '공고일'이 이 변경 공고의 게재일(2026-02-27)인지 원 공고의 공고일인지 확인이 필요하다.",
    "「자동차관리법」 제25조, 「도로교통법」 제6조, 각 시행령의 과태료·범칙금 조문은 아직 읽지 않았다."
   ]
  }
 ],
 "sources": [
  {
   "id": "L01",
   "category": "교통·보전·관광",
   "doc_type": "법률",
   "name": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법",
   "udo_relevance": "차량 운행제한·보전지역·도립공원·렌터카 수급조절의 근거",
   "relevance_basis": "조문 확인",
   "key_provisions": "제432조; 제434조제6항; 제355조~제358조; 제366조; 제427조의2; 제422조",
   "check_status": "provision_read",
   "observed_effective": "2026-11-13",
   "observed_promulgation": "법률 제21640호, 2026-05-12, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/제주특별자치도설치및국제자유도시조성을위한특별법",
   "observed_on": "2026-11-22",
   "note": "본문 842개 조문 제목을 추출해 해당 조문을 읽음"
  },
  {
   "id": "L02",
   "category": "교통·보전·관광",
   "doc_type": "대통령령",
   "name": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법 시행령",
   "udo_relevance": "특별법 위임 사항",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-10-20",
   "observed_promulgation": "대통령령 제36770호, 2026-10-20, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/제주특별자치도설치및국제자유도시조성을위한특별법시행령",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "L03",
   "category": "교통",
   "doc_type": "법률",
   "name": "자동차관리법",
   "udo_relevance": "특별법 제432조가 제25조의 권한을 도지사에게 이양",
   "relevance_basis": "조문 확인(특별법 쪽)",
   "key_provisions": "제25조",
   "check_status": "existence_observed",
   "observed_effective": "2026-10-02",
   "observed_promulgation": "법률 제21857호, 2026-08-04, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/자동차관리법",
   "observed_on": "2026-11-22",
   "note": "제25조 본문은 읽지 않음"
  },
  {
   "id": "L04",
   "category": "교통",
   "doc_type": "법률",
   "name": "도로교통법",
   "udo_relevance": "특별법 제434조가 통행 금지·제한 권한을 도지사에게 이양",
   "relevance_basis": "조문 확인(특별법 쪽)",
   "key_provisions": "제6조",
   "check_status": "existence_observed",
   "observed_effective": "2026-10-13",
   "observed_promulgation": "법률 제22067호, 2026-10-13, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/도로교통법",
   "observed_on": "2026-11-22",
   "note": "개인형 이동장치 규정도 대상"
  },
  {
   "id": "L05",
   "category": "교통",
   "doc_type": "법률",
   "name": "여객자동차 운수사업법",
   "udo_relevance": "렌터카·전세버스 영업",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-07-01",
   "observed_promulgation": "법률 제21710호, 2026-05-29, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/여객자동차운수사업법",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "L06",
   "category": "보전",
   "doc_type": "법률",
   "name": "자연공원법",
   "udo_relevance": "도립공원 지정과 행위제한. 특별법 제366조가 권한 이양",
   "relevance_basis": "조문 확인(특별법 쪽)",
   "key_provisions": "제4조의3; 제23조",
   "check_status": "existence_observed",
   "observed_effective": "2026-07-07",
   "observed_promulgation": "법률 제21848호, 2026-07-07, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/자연공원법",
   "observed_on": "2026-11-22",
   "note": "우도해양도립공원 지정 여부는 N02 참조"
  },
  {
   "id": "L07",
   "category": "생태관광",
   "doc_type": "법률",
   "name": "자연환경보전법",
   "udo_relevance": "생태관광 지정·육성",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-09-26",
   "observed_promulgation": "법률 제20857호, 2025-03-25, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/자연환경보전법",
   "observed_on": "2026-11-22",
   "note": "생태관광 조문 번호는 확인하지 않음"
  },
  {
   "id": "L08",
   "category": "관광",
   "doc_type": "법률",
   "name": "관광진흥법",
   "udo_relevance": "관광사업 등록·관광지 지정",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-10-29",
   "observed_promulgation": "법률 제21584호, 2026-04-28, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/관광진흥법",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "L09",
   "category": "보전",
   "doc_type": "법률",
   "name": "해양생태계의 보전 및 관리에 관한 법률",
   "udo_relevance": "해양보호구역",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-08-07",
   "observed_promulgation": "법률 제20231호, 2024-02-06, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/해양생태계의보전및관리에관한법률",
   "observed_on": "2026-11-22",
   "note": "우도 해역의 지정 여부는 확인하지 않음"
  },
  {
   "id": "L10",
   "category": "보전",
   "doc_type": "법률",
   "name": "자연유산의 보존 및 활용에 관한 법률",
   "udo_relevance": "천연기념물 보호",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-06-24",
   "observed_promulgation": "법률 제21335호, 2026-02-10, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/자연유산의보존및활용에관한법률",
   "observed_on": "2026-11-22",
   "note": "홍조단괴 해빈은 N03 참조"
  },
  {
   "id": "L11",
   "category": "숙박",
   "doc_type": "법률",
   "name": "농어촌정비법",
   "udo_relevance": "농어촌민박",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-09-11",
   "observed_promulgation": "법률 제21433호, 2026-03-10, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/농어촌정비법",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "L12",
   "category": "숙박",
   "doc_type": "법률",
   "name": "공중위생관리법",
   "udo_relevance": "숙박업 신고",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-11-12",
   "observed_promulgation": "법률 제21098호, 2025-11-11, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/공중위생관리법",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "L13",
   "category": "환경",
   "doc_type": "법률",
   "name": "자원의 절약과 재활용촉진에 관한 법률",
   "udo_relevance": "일회용품 사용 규제",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-08-20",
   "observed_promulgation": "법률 제21370호, 2026-02-19, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/자원의절약과재활용촉진에관한법률",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "L14",
   "category": "섬",
   "doc_type": "법률",
   "name": "섬 발전 촉진법",
   "udo_relevance": "섬 지역 개발·지원",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-01-17",
   "observed_promulgation": "법률 제20029호, 2024-01-16, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/섬발전촉진법",
   "observed_on": "2026-11-22",
   "note": "우도의 적용 대상 여부는 확인하지 않음"
  },
  {
   "id": "L15",
   "category": "교통",
   "doc_type": "법률",
   "name": "유선 및 도선 사업법",
   "udo_relevance": "도항선 운항",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2024-02-15",
   "observed_promulgation": "법률 제19225호, 2023-02-14, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/유선및도선사업법",
   "observed_on": "2026-11-22",
   "note": "우도 도항선에 해운법과 이 법 중 무엇이 적용되는지 확인하지 않음"
  },
  {
   "id": "L16",
   "category": "교통",
   "doc_type": "법률",
   "name": "해운법",
   "udo_relevance": "도항선 운항",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-10-27",
   "observed_promulgation": "법률 제22135호, 2026-10-27, 일부개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/해운법",
   "observed_on": "2026-11-22",
   "note": "L15와 함께 확인"
  },
  {
   "id": "L17",
   "category": "보전",
   "doc_type": "법률",
   "name": "공유수면 관리 및 매립에 관한 법률",
   "udo_relevance": "해안 점용·사용",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-09-18",
   "observed_promulgation": "법률 제21467호, 2026-03-17, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/공유수면관리및매립에관한법률",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "L18",
   "category": "수산",
   "doc_type": "법률",
   "name": "수산자원관리법",
   "udo_relevance": "비어업인의 수산물 포획·채취 제한",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-09-18",
   "observed_promulgation": "법률 제21467호, 2026-03-17, 타법개정",
   "collection_route": "법령 API",
   "source_url": "https://www.law.go.kr/법령/수산자원관리법",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O01",
   "category": "보전",
   "doc_type": "조례",
   "name": "제주특별자치도 보전지역 관리에 관한 조례",
   "udo_relevance": "절대·상대·관리보전지역의 세부 기준",
   "relevance_basis": "조문 확인(조례 제1조)",
   "key_provisions": "제1조; 제2조제1항; 제4조; 제6조; 제8조; 제17조",
   "check_status": "provision_read",
   "observed_effective": "2025-12-31",
   "observed_promulgation": "제주특별자치도조례 제4212호, 2025-12-31, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도보전지역관리에관한조례",
   "observed_on": "2026-11-22",
   "note": "연혁 목록의 첫 항목과 같은 판본. 제7조·제9조~제16조와 별표·서식은 읽지 않음"
  },
  {
   "id": "O02",
   "category": "생태관광",
   "doc_type": "조례",
   "name": "제주특별자치도 생태관광 육성 및 지원에 관한 조례",
   "udo_relevance": "생태관광 육성·지원",
   "relevance_basis": "명칭",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-03-19",
   "observed_promulgation": "제주특별자치도조례 제3919호, 2025-03-19, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도생태관광육성및지원에관한조례",
   "observed_on": "2026-11-22",
   "note": "정식 명칭에 '에 관한'이 들어감"
  },
  {
   "id": "O03",
   "category": "관광",
   "doc_type": "조례",
   "name": "제주특별자치도 관광진흥 조례",
   "udo_relevance": "관광사업 전반",
   "relevance_basis": "명칭",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-10-01",
   "observed_promulgation": "제주특별자치도조례 제4098호, 2025-10-01, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도관광진흥조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O04",
   "category": "관광",
   "doc_type": "조례",
   "name": "제주특별자치도 공정관광 육성 및 지원 조례",
   "udo_relevance": "공정관광 육성·지원",
   "relevance_basis": "명칭",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-03-19",
   "observed_promulgation": "제주특별자치도조례 제3919호, 2025-03-19, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도공정관광육성및지원조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O05",
   "category": "교통",
   "doc_type": "조례",
   "name": "제주특별자치도 여객자동차운수사업 조례",
   "udo_relevance": "렌터카 수급조절",
   "relevance_basis": "특별법 제427조의2의 위임(추정)",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-06-30",
   "observed_promulgation": "제주특별자치도조례 제4309호, 2026-06-30, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도여객자동차운수사업조례",
   "observed_on": "2026-11-22",
   "note": "수급조절 규정이 이 조례에 있는지 본문 확인 필요"
  },
  {
   "id": "O06",
   "category": "보전",
   "doc_type": "조례",
   "name": "제주특별자치도 유네스코 등록유산 관리에 관한 조례",
   "udo_relevance": "세계지질공원·생물권보전지역 관리",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-06-30",
   "observed_promulgation": "제주특별자치도조례 제4309호, 2026-06-30, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도유네스코등록유산관리에관한조례",
   "observed_on": "2026-11-22",
   "note": "검색 결과에는 2026-08-07 시행본이 보여 최신 연혁인지 불확실"
  },
  {
   "id": "O07",
   "category": "보전",
   "doc_type": "조례",
   "name": "제주특별자치도 자연환경관리 조례",
   "udo_relevance": "자연환경 관리 전반",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-10-01",
   "observed_promulgation": "제주특별자치도조례 제4097호, 2025-10-01, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도자연환경관리조례",
   "observed_on": "2026-11-22",
   "note": "본문에 '도립공원'이라는 낱말은 없었음"
  },
  {
   "id": "O08",
   "category": "보전",
   "doc_type": "조례",
   "name": "제주특별자치도 자연유산의 보존 및 활용에 관한 조례",
   "udo_relevance": "천연기념물 등 자연유산 관리",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-08-07",
   "observed_promulgation": "제주특별자치도조례 제4356호, 2026-08-07, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도자연유산의보존및활용에관한조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O09",
   "category": "보전",
   "doc_type": "조례",
   "name": "제주특별자치도 오름 보전 및 관리에 관한 조례",
   "udo_relevance": "오름 출입 제한·휴식년제",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2022-12-30",
   "observed_promulgation": "제주특별자치도조례 제3309호, 2022-12-30, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도오름보전및관리에관한조례",
   "observed_on": "2026-11-22",
   "note": "우도의 오름이 적용 대상인지 확인하지 않음"
  },
  {
   "id": "O10",
   "category": "보전",
   "doc_type": "조례",
   "name": "제주특별자치도 경관 조례",
   "udo_relevance": "경관 관리",
   "relevance_basis": "특별법 제422조",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-03-19",
   "observed_promulgation": "제주특별자치도조례 제3919호, 2025-03-19, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도경관조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O11",
   "category": "환경",
   "doc_type": "조례",
   "name": "제주특별자치도 환경기본조례",
   "udo_relevance": "환경 정책 기본",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-06-30",
   "observed_promulgation": "제주특별자치도조례 제4309호, 2026-06-30, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도환경기본조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O12",
   "category": "환경",
   "doc_type": "조례",
   "name": "제주특별자치도 1회용품 사용 줄이기 조례",
   "udo_relevance": "일회용품 사용 억제",
   "relevance_basis": "명칭",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2023-11-20",
   "observed_promulgation": "제주특별자치도조례 제3562호, 2023-11-20, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도1회용품사용줄이기조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O13",
   "category": "환경",
   "doc_type": "조례",
   "name": "제주특별자치도 폐기물 관리 조례",
   "udo_relevance": "폐기물 처리",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-07-11",
   "observed_promulgation": "제주특별자치도조례 제4007호, 2025-07-11, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도폐기물관리조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O14",
   "category": "환경",
   "doc_type": "조례",
   "name": "제주특별자치도 해양쓰레기 없는 아름다운 해안 가꾸기 조례",
   "udo_relevance": "해안 쓰레기 관리",
   "relevance_basis": "명칭",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2026-08-07",
   "observed_promulgation": "제주특별자치도조례 제4348호, 2026-08-07, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도해양쓰레기없는아름다운해안가꾸기조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O15",
   "category": "숙박",
   "doc_type": "조례",
   "name": "제주특별자치도 농어촌민박 지원 조례",
   "udo_relevance": "농어촌민박",
   "relevance_basis": "명칭",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-03-19",
   "observed_promulgation": "제주특별자치도조례 제3919호, 2025-03-19, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도농어촌민박지원조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O16",
   "category": "수산",
   "doc_type": "조례",
   "name": "제주특별자치도 해녀문화 보존 및 전승에 관한 조례",
   "udo_relevance": "해녀·마을어장 연계 체험",
   "relevance_basis": "작성자 추정",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "2025-03-19",
   "observed_promulgation": "제주특별자치도조례 제3919호, 2025-03-19, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도해녀문화보존및전승에관한조례",
   "observed_on": "2026-11-22",
   "note": ""
  },
  {
   "id": "O17",
   "category": "보전",
   "doc_type": "조례",
   "name": "제주특별자치도립공원 관리 조례",
   "udo_relevance": "도립공원의 명칭·구역·입장료",
   "relevance_basis": "별표 확인(별표 1에 우도 해양도립공원)",
   "key_provisions": "별표 1; 별표 3",
   "check_status": "provision_read",
   "observed_effective": "2026-08-07",
   "observed_promulgation": "제주특별자치도조례 제4348호, 2026-08-07, 일부개정",
   "collection_route": "자치법규 API",
   "source_url": "https://www.law.go.kr/자치법규/제주특별자치도립공원관리조례",
   "observed_on": "2026-11-22",
   "note": "별표 1의 구역: 우도를 제외한 우도섬 일원 해면(다만, 우도항, 하우목동항, 검멀레 일원은 포함한다). 본칙 조문은 수집만 하고 읽지 않음"
  },
  {
   "id": "N01",
   "category": "교통",
   "doc_type": "공고",
   "name": "우도면 내 일부자동차 운행(통행)제한 명령 연장(변경) 공고(제주특별자치도 공고 제2026-715호)",
   "udo_relevance": "우도 차량 반입·운행 제한의 대상·예외·벌칙",
   "relevance_basis": "공고문 확인",
   "key_provisions": "특별법 제432조·제434조제6항; 자동차관리법 제25조; 도로교통법 제6조",
   "check_status": "provision_read",
   "observed_effective": "2026-03-19",
   "observed_promulgation": "공고 제2026-715호, 2026-02-27 게재",
   "collection_route": "제주도청 고시·공고 게시판(첨부 미리보기 변환본)",
   "source_url": "https://www.jeju.go.kr/tool/sido/file.jsp?mode=preview&fid=F2602271119526569&index=0",
   "observed_on": "2026-11-22",
   "note": "공고문상 제한기간은 2026-07-31까지. 그 이후의 근거 공고는 N06 참조"
  },
  {
   "id": "N06",
   "category": "교통",
   "doc_type": "공고",
   "name": "우도면 내 일부자동차 운행(통행)제한 명령 연장(변경) 공고(제주특별자치도 공고 제2025-2407호)",
   "udo_relevance": "4차 연장의 원 공고. 제2026-715호가 이를 변경",
   "relevance_basis": "게시판 목록",
   "key_provisions": "",
   "check_status": "existence_observed",
   "observed_effective": "",
   "observed_promulgation": "공고 제2025-2407호, 2025-07-15 게재",
   "collection_route": "제주도청 고시·공고 게시판",
   "source_url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
   "observed_on": "2026-11-22",
   "note": "본문과 첨부를 수집함. 내용은 아직 카드로 옮기지 않음"
  },
  {
   "id": "N07",
   "category": "교통",
   "doc_type": "공고",
   "name": "2026-08-01 이후의 우도 운행제한 연장 공고",
   "udo_relevance": "현재 시점에 효력이 있는 제한의 근거",
   "relevance_basis": "보도",
   "key_provisions": "",
   "check_status": "secondary_only",
   "observed_effective": "",
   "observed_promulgation": "",
   "collection_route": "제주도청 고시·공고 게시판·도보",
   "source_url": "",
   "observed_on": "2026-11-22",
   "note": "보도상 2026-08-01~2029-07-31 연장. 게시판의 2016년 이후 운행제한 공고 11건(2017-05-12~2026-02-27)을 모두 받았으나 2026-07-31 이후를 정한 공고는 없었다"
  },
  {
   "id": "N02",
   "category": "보전",
   "doc_type": "고시",
   "name": "우도해양도립공원 지정과 공원계획",
   "udo_relevance": "도립공원 구역과 행위제한",
   "relevance_basis": "고시문 확인",
   "key_provisions": "고시 제2022-222호; 고시 제2021-272호; 고시 제2020-236호",
   "check_status": "provision_read",
   "observed_effective": "2022-09-22",
   "observed_promulgation": "고시 제2022-222호, 2022-09-22 게재",
   "collection_route": "제주도청 고시·공고 게시판",
   "source_url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
   "observed_on": "2026-11-22",
   "note": "공원계획 변경 결정 고시(2022-222호)에 공원구역 면적 25.863㎢와 공원시설계획이 있다. 글로 적은 구역은 O17 별표 1에 있다. 2016년 이전의 최초 지정 고시와 지형도면, 용도지구계획 본문은 미확보"
  },
  {
   "id": "N03",
   "category": "보전",
   "doc_type": "지정",
   "name": "천연기념물 제주 우도 홍조단괴 해빈",
   "udo_relevance": "해빈 보호",
   "relevance_basis": "국가유산포털",
   "key_provisions": "",
   "check_status": "official_record",
   "observed_effective": "2004-04-09",
   "observed_promulgation": "",
   "collection_route": "국가유산포털",
   "source_url": "https://www.heritage.go.kr/heri/cul/culSelectDetail.do?ccbaKdcd=16&ccbaAsno=04380000&ccbaCtcd=50",
   "observed_on": "2026-11-22",
   "note": "지정일 2004-04-09, 소재지 우도면 연평리 2215-5 등 지선에 인접한 공유수면, 면적 874,000㎡, 관리단체 제주특별자치도. 지정 고시 원문은 아님"
  },
  {
   "id": "N04",
   "category": "보전",
   "doc_type": "고시",
   "name": "우도 지역 절대·상대보전지역 지정 현황",
   "udo_relevance": "구역별 행위제한",
   "relevance_basis": "고시문 확인",
   "key_provisions": "고시 제2025-180호; 고시 제2019-116호",
   "check_status": "provision_read",
   "observed_effective": "2025-07-25",
   "observed_promulgation": "고시 제2025-180호, 2025-07-25 게재",
   "collection_route": "제주도청 고시·공고 게시판",
   "source_url": "https://www.jeju.go.kr/news/news/law/jeju2.htm",
   "observed_on": "2026-11-22",
   "note": "우도면: 절대보전지역 1,069,157㎡, 상대보전지역 15,870㎡(고시 제2025-180호의 표, 변동 없음). 2019-07-15 고시 제2019-116호에서 처음 지정되고 같은 고시에서 우도면의 관리보전지역 수치가 없어짐. 어느 필지인지는 지형도면이 있어야 안다"
  }
 ],
 "eco": {
  "theme": {
   "schema_version": "0.1-draft",
   "status": "proposal",
   "updated": "2026-11-23",
   "theme": {
    "id": "eco",
    "name": "에코투어리즘",
    "one_line": "규칙을 알고, 자연을 덜 건드리며 다니는 제주 여행",
    "principles": [
     "모든 아이템은 어떤 규제를 확인했는지를 함께 보여 준다.",
     "판정에 저촉이 있는 아이템은 테마에 넣지 않는다.",
     "확인하지 못한 것은 '확인 필요'로 적고 숨기지 않는다."
    ]
   },
   "subthemes": [
    {
     "id": "slow-move",
     "name": "느린 이동",
     "summary": "전기 이동수단, 자전거, 걷기로 섬과 마을을 다닌다"
    },
    {
     "id": "oreum-forest",
     "name": "오름과 숲",
     "summary": "쉬는 오름을 피하고, 취사·야영 없이 걷는다"
    },
    {
     "id": "coast-sea",
     "name": "바다와 해안",
     "summary": "해안과 바다의 보호 규칙을 알고 다닌다"
    },
    {
     "id": "protected-land",
     "name": "보전지역 곁에서",
     "summary": "시설을 짓지 않는 조사·해설 활동"
    },
    {
     "id": "stay-village",
     "name": "머무는 여행",
     "summary": "당일치기 대신 하루 머물며 마을을 본다"
    }
   ],
   "verdict_values": [
    "저촉",
    "허가 대상",
    "반입 허용",
    "제한 대상 아님",
    "해당 행위 없음",
    "확인 필요"
   ],
   "items": [
    {
     "id": "udo-low-carbon-pass",
     "place_types": [
      "island",
      "mobility"
     ],
     "name": "우도 저탄소 입도",
     "subtheme": "slow-move",
     "region": "우도",
     "summary": "본섬에서 전기 렌터카로 들어가거나 도항선에 걸어 타고, 섬 안에서는 자전거로 다닌다",
     "regulation_checks": [
      {
       "card_id": "udo-vehicle-restriction-2026-715",
       "item_id": "R1-다",
       "verdict": "제한 대상 아님",
       "note": "제1종 저공해자동차인 대여자동차는 제한에서 빠진다"
      },
      {
       "card_id": "udo-vehicle-restriction-2026-715",
       "item_id": "R2-나",
       "verdict": "제한 대상 아님",
       "note": "자전거로 분류되는 이동수단은 제한에서 빠진다"
      }
     ],
     "source_refs": [
      "N07"
     ],
     "criteria": {
      "C2": {
       "met": true,
       "how": "전기 렌터카, 도항선, 자전거",
       "evidence": "card"
      },
      "C3": {
       "met": true,
       "how": "시설을 새로 짓지 않는다",
       "evidence": "operator"
      },
      "C4": {
       "met": false,
       "how": "",
       "evidence": "operator"
      }
     },
     "open_points": [
      "2026-08-01 이후의 운행제한 공고를 확인하지 못했다"
     ]
    },
    {
     "id": "udo-accessible-trip",
     "place_types": [
      "island",
      "mobility"
     ],
     "name": "교통약자와 함께 가는 우도",
     "subtheme": "slow-move",
     "region": "우도",
     "summary": "65세 이상, 영유아 동반 가족 등이 렌터카 반입 조건과 증빙을 미리 준비해 간다",
     "regulation_checks": [
      {
       "card_id": "udo-vehicle-restriction-2026-715",
       "item_id": "P1",
       "verdict": "반입 허용",
       "note": "교통약자 이용 대여자동차. 증빙이 필요하다"
      }
     ],
     "source_refs": [
      "N07"
     ],
     "criteria": {
      "C2": {
       "met": false,
       "how": "렌터카를 쓴다",
       "evidence": "card"
      },
      "C3": {
       "met": true,
       "how": "시설을 새로 짓지 않는다",
       "evidence": "operator"
      },
      "C4": {
       "met": false,
       "how": "",
       "evidence": "operator"
      }
     },
     "open_points": [
      "2026-08-01 이후의 운행제한 공고를 확인하지 못했다"
     ]
    },
    {
     "id": "udo-one-night-stay",
     "place_types": [
      "island"
     ],
     "name": "우도 하루 머물기",
     "subtheme": "stay-village",
     "region": "우도",
     "summary": "우도 숙박시설에 묵으며 해 진 뒤와 이른 아침의 섬을 본다",
     "regulation_checks": [
      {
       "card_id": "udo-vehicle-restriction-2026-715",
       "item_id": "P3",
       "verdict": "반입 허용",
       "note": "우도면 내 숙박시설을 이용하는 입도객의 대여자동차. 증빙이 필요하다"
      }
     ],
     "source_refs": [
      "N07"
     ],
     "criteria": {
      "C2": {
       "met": false,
       "how": "렌터카 반입을 전제로 한다. 걸어 들어가면 채운다",
       "evidence": "operator"
      },
      "C3": {
       "met": true,
       "how": "기존 숙박시설을 쓴다",
       "evidence": "operator"
      },
      "C4": {
       "met": true,
       "how": "우도의 숙박시설과 식당을 이용한다",
       "evidence": "operator"
      }
     },
     "open_points": [
      "2026-08-01 이후의 운행제한 공고를 확인하지 못했다",
      "당일 방문을 나누는 효과는 부하 지표가 있어야 말할 수 있다"
     ]
    },
    {
     "id": "udo-rhodolith-walk",
     "place_types": [
      "island",
      "heritage"
     ],
     "name": "홍조단괴 해빈 해설 걷기",
     "subtheme": "coast-sea",
     "region": "우도",
     "summary": "시설 없이 해설사와 해빈을 걸으며 홍조단괴와 해빈 유실 문제를 듣는다",
     "regulation_checks": [
      {
       "card_id": "jeju-absolute-conservation-area",
       "item_id": "R1",
       "verdict": "확인 필요",
       "note": "시설을 설치하지 않는 탐방이 '이와 유사한 행위'에 드는지 알 수 없고, 그 위치가 절대보전지역인지도 모른다"
      }
     ],
     "source_refs": [
      "N03",
      "N04"
     ],
     "criteria": {
      "C2": {
       "met": true,
       "how": "걷는다",
       "evidence": "operator"
      },
      "C3": {
       "met": true,
       "how": "시설을 설치하지 않고 채취하지 않는다",
       "evidence": "operator"
      },
      "C4": {
       "met": true,
       "how": "지역 해설사",
       "evidence": "operator"
      }
     },
     "open_points": [
      "천연기념물의 행위제한 규정을 읽지 않았다",
      "해빈이 보전지역 구역 안인지 지형도면이 있어야 안다"
     ]
    },
    {
     "id": "udo-coast-monitoring",
     "place_types": [
      "island",
      "coast-sea"
     ],
     "name": "해안 생태 모니터링 참여",
     "subtheme": "protected-land",
     "region": "우도",
     "summary": "학술 조사와 연계해 여행자가 해안 생물과 쓰레기를 기록한다",
     "regulation_checks": [
      {
       "card_id": "jeju-absolute-conservation-area",
       "item_id": "E3",
       "verdict": "허가 대상",
       "note": "구역 안이라면 학술적 조사·연구를 목적으로 하는 행위는 도지사 허가 대상이다"
      }
     ],
     "source_refs": [
      "N04"
     ],
     "criteria": {
      "C2": {
       "met": true,
       "how": "걷는다",
       "evidence": "operator"
      },
      "C3": {
       "met": true,
       "how": "시설을 설치하지 않는다",
       "evidence": "operator"
      },
      "C4": {
       "met": false,
       "how": "",
       "evidence": "operator"
      }
     },
     "permit_obtained": false,
     "open_points": [
      "조사 지점이 절대보전지역 안인지 확인해야 한다",
      "허가를 받았는지는 운영자가 확인해 준다"
     ]
    },
    {
     "id": "oreum-reopened-walk",
     "place_types": [
      "oreum"
     ],
     "name": "다시 열린 오름 걷기",
     "subtheme": "oreum-forest",
     "region": "제주 동부",
     "summary": "자연휴식년제가 풀린 용눈이오름을 탐방로를 따라 걷는다. 쉬고 있는 오름은 일정에서 뺀다",
     "regulation_checks": [
      {
       "card_id": "jeju-oreum-rest-year",
       "item_id": "R1",
       "verdict": "제한 대상 아님",
       "note": "용눈이오름은 2023-07-01에 자연휴식년제가 해제됐다. 도너리오름과 백약이오름 정상부는 일정에 넣지 않는다"
      },
      {
       "card_id": "jeju-oreum-vehicle-cooking-camping-2026-140",
       "item_id": "R1",
       "verdict": "해당 행위 없음",
       "note": "차마로 오르지 않고 취사·야영을 하지 않는다"
      }
     ],
     "source_refs": [],
     "criteria": {
      "C2": {
       "met": true,
       "how": "걷는다",
       "evidence": "operator"
      },
      "C3": {
       "met": true,
       "how": "쉬는 오름을 피하고 취사·야영을 하지 않는다",
       "evidence": "card"
      },
      "C4": {
       "met": true,
       "how": "지역 해설사",
       "evidence": "operator"
      }
     },
     "open_points": [
      "용눈이오름이 오름 27곳의 제한 목록에 없다는 것은 카드의 목록으로 확인했다. 다른 오름의 휴식년제 고시는 카드에 다 옮기지 않았다"
     ]
    },
    {
     "id": "oreum-leave-no-trace",
     "place_types": [
      "oreum"
     ],
     "name": "흔적 없는 오름 탐방",
     "subtheme": "oreum-forest",
     "region": "제주 전역",
     "summary": "제한 고시가 있는 국·공유지 오름을 걸어서 오르고, 취사·야영 없이 내려온다",
     "regulation_checks": [
      {
       "card_id": "jeju-oreum-vehicle-cooking-camping-2026-140",
       "item_id": "R1",
       "verdict": "해당 행위 없음",
       "note": "제한되는 차마 출입·취사·야영을 하지 않는다"
      }
     ],
     "source_refs": [],
     "criteria": {
      "C2": {
       "met": true,
       "how": "걷는다",
       "evidence": "operator"
      },
      "C3": {
       "met": true,
       "how": "취사·야영을 하지 않는다",
       "evidence": "card"
      },
      "C4": {
       "met": false,
       "how": "",
       "evidence": "operator"
      }
     },
     "open_points": [
      "걸어서 들어가 하는 취사·야영도 제한되는지는 고시 문언이 분명하지 않다. 이 아이템은 어느 쪽이든 하지 않는다"
     ]
    },
    {
     "id": "hallasan-reserved-hike",
     "place_types": [
      "hallasan"
     ],
     "name": "예약하고 오르는 한라산",
     "subtheme": "oreum-forest",
     "region": "한라산",
     "summary": "정상 탐방로를 예약하고, 예약을 지키며, 인원 제한의 이유를 함께 안내한다",
     "regulation_checks": [
      {
       "card_id": "hallasan-trail-reservation",
       "item_id": "R1",
       "verdict": "확인 필요",
       "note": "예약제는 2020-11-10 공고 기준이다. 지금의 대상 구간과 인원을 확인하지 못했다"
      }
     ],
     "source_refs": [],
     "criteria": {
      "C2": {
       "met": true,
       "how": "걷는다. 등산로 입구까지의 이동은 따로 본다",
       "evidence": "operator"
      },
      "C3": {
       "met": true,
       "how": "예약 인원 안에서 지정 탐방로를 이용한다",
       "evidence": "card"
      },
      "C4": {
       "met": false,
       "how": "",
       "evidence": "operator"
      }
     },
     "open_points": [
      "2022년 이후의 운영 변경을 한라산국립공원관리소 공지에서 확인해야 한다"
     ]
    },
    {
     "id": "fishing-outside-control-zones",
     "place_types": [
      "coast-sea"
     ],
     "name": "통제구역을 피하는 책임 낚시",
     "subtheme": "coast-sea",
     "region": "제주 전역",
     "summary": "낚시통제구역 10곳을 일정에서 빼고, 쓰레기를 되가져오는 낚시 안내",
     "regulation_checks": [
      {
       "card_id": "jeju-fishing-control-zones-2022-233",
       "item_id": "R1",
       "verdict": "제한 대상 아님",
       "note": "통제구역 10곳 밖에서만 한다"
      }
     ],
     "source_refs": [],
     "criteria": {
      "C2": {
       "met": false,
       "how": "",
       "evidence": "operator"
      },
      "C3": {
       "met": true,
       "how": "통제구역을 피한다",
       "evidence": "card"
      },
      "C4": {
       "met": false,
       "how": "",
       "evidence": "operator"
      }
     },
     "open_points": [
      "낚시 관리 및 육성법의 다른 준수사항(쓰레기, 낚시제한기준)은 카드에 없다",
      "2022-10-17 이후 통제구역이 바뀌었는지 확인해야 한다"
     ]
    }
   ],
   "excluded": [
    {
     "id": "udo-kickboard-rental",
     "place_types": [
      "island",
      "mobility"
     ],
     "name": "우도 전동킥보드 대여",
     "region": "우도",
     "regulation_checks": [
      {
       "card_id": "udo-vehicle-restriction-2026-715",
       "item_id": "R2-나",
       "verdict": "저촉",
       "note": "우도면 내에서 대여 목적으로 운행하는 개인형 이동장치는 제한 대상이다"
      }
     ],
     "reason": "판정에 저촉이 있어 테마에 넣지 않는다"
    }
   ]
  },
  "badges": {
   "schema_version": "0.1-draft",
   "status": "proposal",
   "updated": "2026-11-23",
   "badge": {
    "id": "eco-badge",
    "name": "에코투어리즘 뱃지",
    "name_decision": "2026-11-23 사용자 결정으로 이 이름을 쓴다. 출시 전 소관 부서 확인은 남아 있다.",
    "one_line": "이 상품이 어떤 규제를 확인했고 무엇을 실천하는지 근거와 함께 보여 주는 표시",
    "what_it_is_not": "정부나 공공기관의 인증이 아니다. 상품이 친환경이라는 보증도 아니다.",
    "naming_caution": {
     "summary": "「자연환경보전법」 제41조의3제4항은 생태관광인증을 받지 않은 프로그램이 인증의 표시나 이와 유사한 표시를 할 수 없다고 정한다. 이 뱃지의 이름과 모양이 '유사한 표시'에 해당하는지는 조문만으로 판단하지 않는다. 출시 전에 소관 부서에 확인한다.",
     "provisions": [
      {
       "provision_id": "L07:제41조의3",
       "quote": "생태관광인증을 받은 생태관광프로그램등 이외에는 인증의 표시를 하거나 이와 유사한 표시를 할 수 없다"
      },
      {
       "provision_id": "L08:제86조",
       "quote": "인증표지 또는 이와 유사한 표지를 하거나 한국관광 품질인증을 받은 것으로 홍보한 자"
      }
     ],
     "rules": [
      "이름과 문구에 '인증', '공인', '우수 생태관광', '품질인증'을 쓰지 않는다.",
      "정부 인증표지와 비슷한 모양이나 색 구성을 쓰지 않는다.",
      "뱃지 옆에 '자체 확인 표시이며 정부 인증이 아닙니다'를 항상 적는다.",
      "이름은 '에코투어리즘 뱃지'로 한다. 소관 부서가 '유사한 표시'에 해당한다고 보면 이름을 바꾼다."
     ]
    }
   },
   "criteria": [
    {
     "id": "C1",
     "name": "규제 확인",
     "required": true,
     "meaning": "이 상품이 닿는 규제 카드를 모두 확인했고 저촉이 없다.",
     "evidence": "규제 카드의 항목과 판정. 카드가 없는 규제는 '확인 필요'로 남긴다.",
     "can_evaluate_now": true
    },
    {
     "id": "C2",
     "name": "저탄소 이동",
     "required": false,
     "meaning": "주된 이동이 도보, 자전거, 전기 이동수단, 대중교통, 도항선이다.",
     "evidence": "상품 구성(운영자가 적음). 차량 규제가 있는 지역은 그 카드와 맞는지 본다.",
     "can_evaluate_now": true
    },
    {
     "id": "C3",
     "name": "자연 훼손 최소",
     "required": false,
     "meaning": "시설을 새로 짓지 않고, 출입이 제한된 구역과 기간을 피하며, 취사·야영 등 제한된 행위를 하지 않는다.",
     "evidence": "보전지역, 자연휴식년제, 오름 출입·취사·야영 제한 카드.",
     "can_evaluate_now": true
    },
    {
     "id": "C4",
     "name": "지역과 함께",
     "required": false,
     "meaning": "지역 해설사, 주민 사업체, 마을 프로그램을 이용한다.",
     "evidence": "운영자가 적은 내용. 지금은 확인할 자료가 없어 항상 '운영자 기재'로 표시한다.",
     "can_evaluate_now": false
    },
    {
     "id": "C5",
     "name": "혼잡 분산",
     "required": false,
     "meaning": "붐비는 시기와 장소를 피하거나 체류를 늘려 방문을 나눈다.",
     "evidence": "지역·시기별 부하 지표. 아직 확보하지 못해 평가하지 않는다.",
     "can_evaluate_now": false
    }
   ],
   "levels": [
    {
     "level": 0,
     "name": "표시 없음",
     "rule": "C1을 채우지 못했다. 확인할 것이 남았거나 저촉이 있다."
    },
    {
     "level": 1,
     "name": "확인",
     "rule": "C1을 채우고 C2와 C3 가운데 하나를 채웠다."
    },
    {
     "level": 2,
     "name": "실천",
     "rule": "C1, C2, C3을 모두 채웠다."
    },
    {
     "level": 3,
     "name": "함께",
     "rule": "2단계에 더해 C4를 채웠다. C4는 확인 수단이 생기기 전까지 '운영자 기재'로 표시한다."
    }
   ],
   "states": [
    {
     "state": "confirmed",
     "label": "확인됨",
     "rule": "근거 카드가 모두 검수됐고(verified) 기준일에 유효하다."
    },
    {
     "state": "provisional",
     "label": "예비",
     "rule": "근거 카드에 검수 전(extracted)인 것이 있다. 지금은 모든 카드가 검수 전이라 가장 좋은 경우도 예비다."
    },
    {
     "state": "on_hold",
     "label": "보류",
     "rule": "근거 카드의 기간이 끝났거나, 현재 효력을 확인하지 못했거나, 판정에 '확인 필요'가 있다."
    },
    {
     "state": "not_eligible",
     "label": "대상 아님",
     "rule": "판정에 '저촉'이 있다. 뱃지를 붙이지 않고 테마에서도 뺀다."
    }
   ],
   "display_rules": [
    "뱃지에는 단계, 상태, 정보 기준일, 근거 보기(카드와 조문으로 가는 링크)를 함께 보여 준다.",
    "상태가 예비나 보류면 그 이유를 한 줄로 적는다.",
    "근거 카드의 기간이 끝나면 뱃지는 자동으로 보류가 된다(scripts/tools.py list_expiring과 같은 기준).",
    "탄소 절감량, 방문객 분산 효과 같은 수치를 적지 않는다. 근거가 없다.",
    "'허가 대상'인 활동은 허가를 받았다는 운영자의 확인이 있어야 C1을 채운 것으로 본다."
   ],
   "traveler_badges": {
    "note": "여행자가 스스로 체크해 모으는 실천 표시다. 위치나 행동을 추적하지 않는다. 제안 단계이며 화면은 없다.",
    "items": [
     {
      "id": "T1",
      "name": "미리 확인",
      "action": "방문 전 체크를 마치고 판정과 근거를 읽었다",
      "related_cards": [
       "udo-vehicle-restriction-2026-715"
      ]
     },
     {
      "id": "T2",
      "name": "느린 이동",
      "action": "도보, 자전거, 전기 이동수단, 대중교통을 골랐다",
      "related_cards": [
       "udo-vehicle-restriction-2026-715"
      ]
     },
     {
      "id": "T3",
      "name": "쉬는 오름 지키기",
      "action": "자연휴식년제 중인 오름 대신 열려 있는 오름을 골랐다",
      "related_cards": [
       "jeju-oreum-rest-year"
      ]
     },
     {
      "id": "T4",
      "name": "흔적 없이",
      "action": "오름에서 취사와 야영을 하지 않았고 쓰레기를 되가져왔다",
      "related_cards": [
       "jeju-oreum-vehicle-cooking-camping-2026-140"
      ]
     },
     {
      "id": "T5",
      "name": "예약하고 오르기",
      "action": "한라산 탐방을 예약하고 예약을 지켰다",
      "related_cards": [
       "hallasan-trail-reservation"
      ]
     }
    ]
   }
  }
 },
 "jeju_sources": [
  {
   "id": "JL01",
   "category": "습지",
   "doc_type": "법률",
   "name": "습지보전법",
   "check_status": "listed"
  },
  {
   "id": "JL02",
   "category": "야생생물",
   "doc_type": "법률",
   "name": "야생생물 보호 및 관리에 관한 법률",
   "check_status": "listed"
  },
  {
   "id": "JL03",
   "category": "생물다양성",
   "doc_type": "법률",
   "name": "생물다양성 보전 및 이용에 관한 법률",
   "check_status": "listed"
  },
  {
   "id": "JL04",
   "category": "해안·해양",
   "doc_type": "법률",
   "name": "해수욕장의 이용 및 관리에 관한 법률",
   "check_status": "listed"
  },
  {
   "id": "JL05",
   "category": "해안·해양",
   "doc_type": "법률",
   "name": "연안관리법",
   "check_status": "listed"
  },
  {
   "id": "JL06",
   "category": "해안·해양",
   "doc_type": "법률",
   "name": "수상레저안전법",
   "check_status": "listed"
  },
  {
   "id": "JL07",
   "category": "낚시",
   "doc_type": "법률",
   "name": "낚시 관리 및 육성법",
   "check_status": "listed"
  },
  {
   "id": "JL08",
   "category": "물",
   "doc_type": "법률",
   "name": "지하수법",
   "check_status": "listed"
  },
  {
   "id": "JL09",
   "category": "산림",
   "doc_type": "법률",
   "name": "산림보호법",
   "check_status": "listed"
  },
  {
   "id": "JL10",
   "category": "환경 재정·총량",
   "doc_type": "법률",
   "name": "환경영향평가법",
   "check_status": "listed"
  },
  {
   "id": "JL11",
   "category": "세계유산",
   "doc_type": "법률",
   "name": "세계유산의 보존ㆍ관리 및 활용에 관한 특별법",
   "check_status": "listed"
  },
  {
   "id": "JL12",
   "category": "국립·도립공원",
   "doc_type": "대통령령",
   "name": "자연공원법 시행령",
   "check_status": "listed"
  },
  {
   "id": "JL13",
   "category": "숙박·관광",
   "doc_type": "대통령령",
   "name": "관광진흥법 시행령",
   "check_status": "listed"
  },
  {
   "id": "JL14",
   "category": "생태관광",
   "doc_type": "대통령령",
   "name": "자연환경보전법 시행령",
   "check_status": "listed"
  },
  {
   "id": "JL15",
   "category": "해안·해양",
   "doc_type": "대통령령",
   "name": "수산자원관리법 시행령",
   "check_status": "listed"
  },
  {
   "id": "JO01",
   "category": "곶자왈",
   "doc_type": "조례",
   "name": "제주특별자치도 곶자왈 보전 및 관리 조례",
   "check_status": "listed"
  },
  {
   "id": "JO02",
   "category": "보존자원",
   "doc_type": "조례",
   "name": "제주특별자치도 보존자원 관리에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO03",
   "category": "습지",
   "doc_type": "조례",
   "name": "제주특별자치도 습지보전 및 관리 조례",
   "check_status": "listed"
  },
  {
   "id": "JO04",
   "category": "야생생물",
   "doc_type": "조례",
   "name": "제주특별자치도 야생생물 보호 및 관리 조례",
   "check_status": "listed"
  },
  {
   "id": "JO05",
   "category": "생물다양성",
   "doc_type": "조례",
   "name": "제주특별자치도 생물다양성 보전 및 이용에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO06",
   "category": "해안·해양",
   "doc_type": "조례",
   "name": "제주특별자치도 해안사구 보전 및 관리에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO07",
   "category": "해안·해양",
   "doc_type": "조례",
   "name": "제주특별자치도 해양환경 보전 및 활용에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO08",
   "category": "해안·해양",
   "doc_type": "조례",
   "name": "제주특별자치도 해양생물 보호 및 관리 조례",
   "check_status": "listed"
  },
  {
   "id": "JO09",
   "category": "해안·해양",
   "doc_type": "조례",
   "name": "제주특별자치도 연안관리에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO10",
   "category": "해안·해양",
   "doc_type": "조례",
   "name": "제주특별자치도 공유수면 관리ㆍ매립에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO11",
   "category": "해안·해양",
   "doc_type": "조례",
   "name": "제주특별자치도 해수욕장의 이용 및 관리에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO12",
   "category": "해안·해양",
   "doc_type": "조례",
   "name": "제주특별자치도 마을어장 자원생태환경 조사 및 관리 조례",
   "check_status": "listed"
  },
  {
   "id": "JO13",
   "category": "낚시",
   "doc_type": "조례",
   "name": "제주특별자치도 낚시통제구역 지정 및 운영에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO14",
   "category": "낚시",
   "doc_type": "조례",
   "name": "제주특별자치도 낚시 관리 및 산업 육성 조례",
   "check_status": "listed"
  },
  {
   "id": "JO15",
   "category": "물",
   "doc_type": "조례",
   "name": "제주특별자치도 용천수 활용 및 보전에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO16",
   "category": "물",
   "doc_type": "조례",
   "name": "제주특별자치도 지하수 관리 조례",
   "check_status": "listed"
  },
  {
   "id": "JO17",
   "category": "환경 재정·총량",
   "doc_type": "조례",
   "name": "제주특별자치도 환경보전기금 설치 및 운용 조례",
   "check_status": "listed"
  },
  {
   "id": "JO18",
   "category": "환경 재정·총량",
   "doc_type": "조례",
   "name": "제주특별자치도 생태계서비스지불제계약 운영 및 관리 조례",
   "check_status": "listed"
  },
  {
   "id": "JO19",
   "category": "환경 재정·총량",
   "doc_type": "조례",
   "name": "제주특별자치도 환경자원총량관리위원회 구성 및 운영 조례",
   "check_status": "listed"
  },
  {
   "id": "JO20",
   "category": "환경 재정·총량",
   "doc_type": "조례",
   "name": "제주특별자치도 탄소 없는 섬 조성에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO21",
   "category": "환경 재정·총량",
   "doc_type": "조례",
   "name": "제주특별자치도 환경영향평가 조례",
   "check_status": "listed"
  },
  {
   "id": "JO22",
   "category": "개발",
   "doc_type": "조례",
   "name": "제주특별자치도 개발사업시행 승인 등에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO23",
   "category": "숙박·관광",
   "doc_type": "조례",
   "name": "제주특별자치도 농어촌민박 시설기준 등에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO24",
   "category": "숙박·관광",
   "doc_type": "조례",
   "name": "제주특별자치도 농어촌관광 활성화 지원조례",
   "check_status": "listed"
  },
  {
   "id": "JO25",
   "category": "숙박·관광",
   "doc_type": "조례",
   "name": "제주특별자치도 자연휴양림  등 입장료 및 시설사용료 징수 등에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO26",
   "category": "숙박·관광",
   "doc_type": "조례",
   "name": "제주특별자치도 디지털관광증 발급 및 활성화 조례",
   "check_status": "listed"
  },
  {
   "id": "JO27",
   "category": "숙박·관광",
   "doc_type": "조례",
   "name": "제주특별자치도 공영관광지 운영평가 조례",
   "check_status": "listed"
  },
  {
   "id": "JO28",
   "category": "숙박·관광",
   "doc_type": "조례",
   "name": "제주특별자치도 유네스코 등록유산지구 내 해설사 운영 및 지원조례",
   "check_status": "listed"
  },
  {
   "id": "JO29",
   "category": "교통",
   "doc_type": "조례",
   "name": "제주특별자치도 도로 통행금지 및 제한에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO30",
   "category": "교통",
   "doc_type": "조례",
   "name": "제주특별자치도 차고지증명 및 관리 조례",
   "check_status": "listed"
  },
  {
   "id": "JO31",
   "category": "교통",
   "doc_type": "조례",
   "name": "제주특별자치도 개인형 이동장치 이용 안전 증진 조례",
   "check_status": "listed"
  },
  {
   "id": "JO32",
   "category": "교통",
   "doc_type": "조례",
   "name": "제주특별자치도 자동차 공회전 제한에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO33",
   "category": "부속 섬",
   "doc_type": "조례",
   "name": "제주특별자치도 가파도 아름다운 섬 만들기 지원  및 운영 등에 관한 조례",
   "check_status": "listed"
  },
  {
   "id": "JO34",
   "category": "부속 섬",
   "doc_type": "조례",
   "name": "제주특별자치도 마라도 공동차량 운행경비 지원 조례",
   "check_status": "listed"
  }
 ],
 "place_types": {
  "schema_version": "0.1-draft",
  "updated": "2026-11-23",
  "note": "제주 전역 확장의 단위(docs/13). 유형을 나눈 것과 수집 대상을 유형에 넣은 것은 작성자의 판단이다. 한 문서가 여러 유형에 들 수 있다. candidates는 수집 대상 목록에 없지만 docs/08에서 제목이나 존재만 확인한 것이다.",
  "candidate_status": {
   "title_only": "게시판 목록의 제목과 게재일만 확인했다",
   "not_collected": "있는 것은 알지만 원문을 받지 않았다",
   "not_found": "찾아봤으나 찾지 못했다",
   "unknown": "있는지 확인하지 않았다"
  },
  "types": [
   {
    "id": "island",
    "name": "부속 섬",
    "asks": "차를 가지고 들어가도 되나, 섬 안에서 무엇을 타도 되나",
    "source_ids": [
     "L14",
     "L15",
     "L16",
     "N01",
     "N06",
     "N07",
     "JO29",
     "JO30",
     "JO33",
     "JO34"
    ],
    "candidates": [
     {
      "name": "마라도·가파도·비양도의 차량 운행제한 공고",
      "status": "unknown",
      "note": "차고지증명 조례 별표 1에 도서지역별 선착장이 있다. 섬별 운행제한 공고가 있는지는 찾아보지 않았다"
     }
    ]
   },
   {
    "id": "oreum",
    "name": "오름",
    "asks": "올라가도 되나, 차로 가도 되나, 취사·야영은 되나",
    "source_ids": [
     "L07",
     "O07",
     "O09"
    ],
    "candidates": [
     {
      "name": "물찻오름·문석이오름 등 자연휴식년제 기간 연장 고시(제2022-319호)",
      "status": "title_only",
      "note": "2022-12-28 게재. 본문을 읽지 않았다"
     }
    ]
   },
   {
    "id": "hallasan",
    "name": "한라산",
    "asks": "예약이 필요한가, 국립공원 안에서 할 수 없는 것은",
    "source_ids": [
     "L06",
     "JL12"
    ],
    "candidates": [
     {
      "name": "2022년 이후 한라산 탐방예약제 운영 변경 공고",
      "status": "not_found",
      "note": "도청 게시판의 제목 검색(탐방예약)으로 찾지 못했다. 한라산국립공원관리소 공지는 받지 않았다"
     }
    ]
   },
   {
    "id": "coast-sea",
    "name": "해안과 바다",
    "asks": "낚시, 해루질, 물놀이, 수상레저를 해도 되나",
    "source_ids": [
     "L09",
     "L17",
     "L18",
     "O14",
     "O16",
     "JL04",
     "JL05",
     "JL06",
     "JL07",
     "JL15",
     "JO06",
     "JO07",
     "JO08",
     "JO09",
     "JO10",
     "JO11",
     "JO12",
     "JO13",
     "JO14"
    ],
    "candidates": [
     {
      "name": "수상레저활동 금지구역 지정 고시(제주해양경찰서)",
      "status": "title_only",
      "note": "도 공고 제2018-1848호(2018-06-15)가 알린 해경 고시. 다른 기관 소관이다"
     }
    ]
   },
   {
    "id": "forest-wetland",
    "name": "곶자왈·습지·숲",
    "asks": "들어가도 되나, 무엇을 가져가면 안 되나",
    "source_ids": [
     "JL01",
     "JL02",
     "JL03",
     "JL09",
     "JO01",
     "JO02",
     "JO03",
     "JO04",
     "JO05",
     "JO25"
    ],
    "candidates": [
     {
      "name": "저지·화순곶자왈 생태탐방시설 자연환경보전이용시설 설치계획 고시(제2026-238호, 제2026-239호)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     }
    ]
   },
   {
    "id": "heritage",
    "name": "세계자연유산·천연기념물",
    "asks": "예약이 필요한가, 출입과 채취는 되나",
    "source_ids": [
     "L10",
     "O06",
     "O08",
     "JL11",
     "JO28",
     "N03"
    ],
    "candidates": [
     {
      "name": "거문오름 탐방예약 인원제한 공고(제2020-3109호)",
      "status": "title_only",
      "note": "방역과 관련된 공고로 보인다. 본문을 읽지 않았다"
     },
     {
      "name": "역사문화환경 보존지역 내 건축행위 허용기준 조정 공고(2018, 2023, 2024)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     }
    ]
   },
   {
    "id": "provincial-park",
    "name": "도립공원",
    "asks": "공원 안에서 할 수 없는 것은",
    "source_ids": [
     "L06",
     "O17",
     "N02"
    ],
    "candidates": [
     {
      "name": "마라해양도립공원 구역 변경 고시(제2025-115호)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     }
    ]
   },
   {
    "id": "mobility",
    "name": "이동수단",
    "asks": "렌터카, 전세버스, 전동킥보드를 써도 되나",
    "source_ids": [
     "L03",
     "L04",
     "L05",
     "O05",
     "N01",
     "N06",
     "N07",
     "JO29",
     "JO31",
     "JO32"
    ],
    "candidates": [
     {
      "name": "일부 대여사업 자동차의 운행제한 고시(제2018-162호)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     },
     {
      "name": "자동차대여사업 차량 운행제한 공고(제2019-1420호)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     }
    ]
   },
   {
    "id": "conservation-area",
    "name": "보전지역과 개발",
    "asks": "시설을 지어도 되나, 허가가 필요한가",
    "source_ids": [
     "L01",
     "L02",
     "O01",
     "O10",
     "N04",
     "JL10",
     "JO21",
     "JO22"
    ],
    "candidates": [
     {
      "name": "절대·상대·관리보전지역의 지형도면(구역 데이터)",
      "status": "not_collected",
      "note": "어느 필지가 구역 안인지 알려면 필요하다. 구할 곳을 확인하지 않았다"
     }
    ]
   }
  ]
 },
 "coverage": {
  "schema_version": "0.1-draft",
  "generated_by": "scripts/coverage.py",
  "inputs": [
   "data/place-types.json",
   "data/cards/*.json",
   "data/udo-regulation-sources.csv",
   "data/jeju-regulation-sources.csv",
   "data/udo-collection-manifest.csv",
   "data/jeju-collection-manifest.csv"
  ],
  "status_meaning": {
   "in_card": "그 유형의 카드가 근거 문서로 쓴다",
   "text_only": "원문은 받았거나 읽었으나 그 유형의 카드가 쓰지 않는다",
   "missing": "원문이 없다"
  },
  "totals": {
   "types": 9,
   "cards": 14,
   "sources": 90,
   "sources_assigned": 66,
   "sources_unassigned": 24
  },
  "types": [
   {
    "id": "island",
    "name": "부속 섬",
    "cards": [
     "udo-vehicle-restriction-2026-715"
    ],
    "sources": [
     {
      "id": "L14",
      "name": "섬 발전 촉진법",
      "list": "udo",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "L15",
      "name": "유선 및 도선 사업법",
      "list": "udo",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "L16",
      "name": "해운법",
      "list": "udo",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "N01",
      "name": "우도면 내 일부자동차 운행(통행)제한 명령 연장(변경) 공고(제주특별자치도 공고 제2026-715호)",
      "list": "udo",
      "doc_type": "공고",
      "status": "in_card"
     },
     {
      "id": "N06",
      "name": "우도면 내 일부자동차 운행(통행)제한 명령 연장(변경) 공고(제주특별자치도 공고 제2025-2407호)",
      "list": "udo",
      "doc_type": "공고",
      "status": "missing"
     },
     {
      "id": "N07",
      "name": "2026-08-01 이후의 우도 운행제한 연장 공고",
      "list": "udo",
      "doc_type": "공고",
      "status": "missing"
     },
     {
      "id": "JO29",
      "name": "제주특별자치도 도로 통행금지 및 제한에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO30",
      "name": "제주특별자치도 차고지증명 및 관리 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO33",
      "name": "제주특별자치도 가파도 아름다운 섬 만들기 지원  및 운영 등에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO34",
      "name": "제주특별자치도 마라도 공동차량 운행경비 지원 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     }
    ],
    "candidates": [
     {
      "name": "마라도·가파도·비양도의 차량 운행제한 공고",
      "status": "unknown",
      "note": "차고지증명 조례 별표 1에 도서지역별 선착장이 있다. 섬별 운행제한 공고가 있는지는 찾아보지 않았다"
     }
    ],
    "counts": {
     "cards": 1,
     "cards_verified": 0,
     "in_card": 1,
     "text_only": 7,
     "missing": 2,
     "candidates": 1
    }
   },
   {
    "id": "oreum",
    "name": "오름",
    "cards": [
     "jeju-oreum-rest-year",
     "jeju-oreum-vehicle-cooking-camping-2026-140"
    ],
    "sources": [
     {
      "id": "L07",
      "name": "자연환경보전법",
      "list": "udo",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "O07",
      "name": "제주특별자치도 자연환경관리 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "in_card"
     },
     {
      "id": "O09",
      "name": "제주특별자치도 오름 보전 및 관리에 관한 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "in_card"
     }
    ],
    "candidates": [
     {
      "name": "물찻오름·문석이오름 등 자연휴식년제 기간 연장 고시(제2022-319호)",
      "status": "title_only",
      "note": "2022-12-28 게재. 본문을 읽지 않았다"
     }
    ],
    "counts": {
     "cards": 2,
     "cards_verified": 0,
     "in_card": 3,
     "text_only": 0,
     "missing": 0,
     "candidates": 1
    }
   },
   {
    "id": "hallasan",
    "name": "한라산",
    "cards": [
     "hallasan-trail-reservation",
     "jeju-natural-park-prohibited-acts"
    ],
    "sources": [
     {
      "id": "L06",
      "name": "자연공원법",
      "list": "udo",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "JL12",
      "name": "자연공원법 시행령",
      "list": "jeju",
      "doc_type": "대통령령",
      "status": "in_card"
     }
    ],
    "candidates": [
     {
      "name": "2022년 이후 한라산 탐방예약제 운영 변경 공고",
      "status": "not_found",
      "note": "도청 게시판의 제목 검색(탐방예약)으로 찾지 못했다. 한라산국립공원관리소 공지는 받지 않았다"
     }
    ],
    "counts": {
     "cards": 2,
     "cards_verified": 0,
     "in_card": 2,
     "text_only": 0,
     "missing": 0,
     "candidates": 1
    }
   },
   {
    "id": "coast-sea",
    "name": "해안과 바다",
    "cards": [
     "jeju-beach-conduct-rules",
     "jeju-fishing-control-zones-2022-233",
     "jeju-non-fisher-harvest-restriction",
     "jeju-non-fisher-harvest-standards"
    ],
    "sources": [
     {
      "id": "L09",
      "name": "해양생태계의 보전 및 관리에 관한 법률",
      "list": "udo",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "L17",
      "name": "공유수면 관리 및 매립에 관한 법률",
      "list": "udo",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "L18",
      "name": "수산자원관리법",
      "list": "udo",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "O14",
      "name": "제주특별자치도 해양쓰레기 없는 아름다운 해안 가꾸기 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "O16",
      "name": "제주특별자치도 해녀문화 보존 및 전승에 관한 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JL04",
      "name": "해수욕장의 이용 및 관리에 관한 법률",
      "list": "jeju",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "JL05",
      "name": "연안관리법",
      "list": "jeju",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "JL06",
      "name": "수상레저안전법",
      "list": "jeju",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "JL07",
      "name": "낚시 관리 및 육성법",
      "list": "jeju",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "JL15",
      "name": "수산자원관리법 시행령",
      "list": "jeju",
      "doc_type": "대통령령",
      "status": "in_card"
     },
     {
      "id": "JO06",
      "name": "제주특별자치도 해안사구 보전 및 관리에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO07",
      "name": "제주특별자치도 해양환경 보전 및 활용에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO08",
      "name": "제주특별자치도 해양생물 보호 및 관리 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO09",
      "name": "제주특별자치도 연안관리에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO10",
      "name": "제주특별자치도 공유수면 관리ㆍ매립에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO11",
      "name": "제주특별자치도 해수욕장의 이용 및 관리에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "in_card"
     },
     {
      "id": "JO12",
      "name": "제주특별자치도 마을어장 자원생태환경 조사 및 관리 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO13",
      "name": "제주특별자치도 낚시통제구역 지정 및 운영에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "in_card"
     },
     {
      "id": "JO14",
      "name": "제주특별자치도 낚시 관리 및 산업 육성 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     }
    ],
    "candidates": [
     {
      "name": "수상레저활동 금지구역 지정 고시(제주해양경찰서)",
      "status": "title_only",
      "note": "도 공고 제2018-1848호(2018-06-15)가 알린 해경 고시. 다른 기관 소관이다"
     }
    ],
    "counts": {
     "cards": 4,
     "cards_verified": 0,
     "in_card": 6,
     "text_only": 13,
     "missing": 0,
     "candidates": 1
    }
   },
   {
    "id": "forest-wetland",
    "name": "곶자왈·습지·숲",
    "cards": [
     "jeju-gotjawal-protection-area"
    ],
    "sources": [
     {
      "id": "JL01",
      "name": "습지보전법",
      "list": "jeju",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "JL02",
      "name": "야생생물 보호 및 관리에 관한 법률",
      "list": "jeju",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "JL03",
      "name": "생물다양성 보전 및 이용에 관한 법률",
      "list": "jeju",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "JL09",
      "name": "산림보호법",
      "list": "jeju",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "JO01",
      "name": "제주특별자치도 곶자왈 보전 및 관리 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "in_card"
     },
     {
      "id": "JO02",
      "name": "제주특별자치도 보존자원 관리에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO03",
      "name": "제주특별자치도 습지보전 및 관리 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO04",
      "name": "제주특별자치도 야생생물 보호 및 관리 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO05",
      "name": "제주특별자치도 생물다양성 보전 및 이용에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO25",
      "name": "제주특별자치도 자연휴양림  등 입장료 및 시설사용료 징수 등에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     }
    ],
    "candidates": [
     {
      "name": "저지·화순곶자왈 생태탐방시설 자연환경보전이용시설 설치계획 고시(제2026-238호, 제2026-239호)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     }
    ],
    "counts": {
     "cards": 1,
     "cards_verified": 0,
     "in_card": 1,
     "text_only": 9,
     "missing": 0,
     "candidates": 1
    }
   },
   {
    "id": "heritage",
    "name": "세계자연유산·천연기념물",
    "cards": [],
    "sources": [
     {
      "id": "L10",
      "name": "자연유산의 보존 및 활용에 관한 법률",
      "list": "udo",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "O06",
      "name": "제주특별자치도 유네스코 등록유산 관리에 관한 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "O08",
      "name": "제주특별자치도 자연유산의 보존 및 활용에 관한 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JL11",
      "name": "세계유산의 보존ㆍ관리 및 활용에 관한 특별법",
      "list": "jeju",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "JO28",
      "name": "제주특별자치도 유네스코 등록유산지구 내 해설사 운영 및 지원조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "N03",
      "name": "천연기념물 제주 우도 홍조단괴 해빈",
      "list": "udo",
      "doc_type": "지정",
      "status": "text_only"
     }
    ],
    "candidates": [
     {
      "name": "거문오름 탐방예약 인원제한 공고(제2020-3109호)",
      "status": "title_only",
      "note": "방역과 관련된 공고로 보인다. 본문을 읽지 않았다"
     },
     {
      "name": "역사문화환경 보존지역 내 건축행위 허용기준 조정 공고(2018, 2023, 2024)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     }
    ],
    "counts": {
     "cards": 0,
     "cards_verified": 0,
     "in_card": 0,
     "text_only": 6,
     "missing": 0,
     "candidates": 2
    }
   },
   {
    "id": "provincial-park",
    "name": "도립공원",
    "cards": [
     "jeju-natural-park-prohibited-acts"
    ],
    "sources": [
     {
      "id": "L06",
      "name": "자연공원법",
      "list": "udo",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "O17",
      "name": "제주특별자치도립공원 관리 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "in_card"
     },
     {
      "id": "N02",
      "name": "우도해양도립공원 지정과 공원계획",
      "list": "udo",
      "doc_type": "고시",
      "status": "in_card"
     }
    ],
    "candidates": [
     {
      "name": "마라해양도립공원 구역 변경 고시(제2025-115호)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     }
    ],
    "counts": {
     "cards": 1,
     "cards_verified": 0,
     "in_card": 3,
     "text_only": 0,
     "missing": 0,
     "candidates": 1
    }
   },
   {
    "id": "mobility",
    "name": "이동수단",
    "cards": [
     "jeju-personal-mobility-duties",
     "jeju-rental-car-supply-control-2026-3044",
     "udo-vehicle-restriction-2026-715"
    ],
    "sources": [
     {
      "id": "L03",
      "name": "자동차관리법",
      "list": "udo",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "L04",
      "name": "도로교통법",
      "list": "udo",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "L05",
      "name": "여객자동차 운수사업법",
      "list": "udo",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "O05",
      "name": "제주특별자치도 여객자동차운수사업 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "in_card"
     },
     {
      "id": "N01",
      "name": "우도면 내 일부자동차 운행(통행)제한 명령 연장(변경) 공고(제주특별자치도 공고 제2026-715호)",
      "list": "udo",
      "doc_type": "공고",
      "status": "in_card"
     },
     {
      "id": "N06",
      "name": "우도면 내 일부자동차 운행(통행)제한 명령 연장(변경) 공고(제주특별자치도 공고 제2025-2407호)",
      "list": "udo",
      "doc_type": "공고",
      "status": "missing"
     },
     {
      "id": "N07",
      "name": "2026-08-01 이후의 우도 운행제한 연장 공고",
      "list": "udo",
      "doc_type": "공고",
      "status": "missing"
     },
     {
      "id": "JO29",
      "name": "제주특별자치도 도로 통행금지 및 제한에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO31",
      "name": "제주특별자치도 개인형 이동장치 이용 안전 증진 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "in_card"
     },
     {
      "id": "JO32",
      "name": "제주특별자치도 자동차 공회전 제한에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     }
    ],
    "candidates": [
     {
      "name": "일부 대여사업 자동차의 운행제한 고시(제2018-162호)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     },
     {
      "name": "자동차대여사업 차량 운행제한 공고(제2019-1420호)",
      "status": "title_only",
      "note": "본문을 읽지 않았다"
     }
    ],
    "counts": {
     "cards": 3,
     "cards_verified": 0,
     "in_card": 5,
     "text_only": 3,
     "missing": 2,
     "candidates": 2
    }
   },
   {
    "id": "conservation-area",
    "name": "보전지역과 개발",
    "cards": [
     "jeju-absolute-conservation-area",
     "jeju-relative-conservation-area"
    ],
    "sources": [
     {
      "id": "L01",
      "name": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법",
      "list": "udo",
      "doc_type": "법률",
      "status": "in_card"
     },
     {
      "id": "L02",
      "name": "제주특별자치도 설치 및 국제자유도시 조성을 위한 특별법 시행령",
      "list": "udo",
      "doc_type": "대통령령",
      "status": "text_only"
     },
     {
      "id": "O01",
      "name": "제주특별자치도 보전지역 관리에 관한 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "in_card"
     },
     {
      "id": "O10",
      "name": "제주특별자치도 경관 조례",
      "list": "udo",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "N04",
      "name": "우도 지역 절대·상대보전지역 지정 현황",
      "list": "udo",
      "doc_type": "고시",
      "status": "in_card"
     },
     {
      "id": "JL10",
      "name": "환경영향평가법",
      "list": "jeju",
      "doc_type": "법률",
      "status": "text_only"
     },
     {
      "id": "JO21",
      "name": "제주특별자치도 환경영향평가 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     },
     {
      "id": "JO22",
      "name": "제주특별자치도 개발사업시행 승인 등에 관한 조례",
      "list": "jeju",
      "doc_type": "조례",
      "status": "text_only"
     }
    ],
    "candidates": [
     {
      "name": "절대·상대·관리보전지역의 지형도면(구역 데이터)",
      "status": "not_collected",
      "note": "어느 필지가 구역 안인지 알려면 필요하다. 구할 곳을 확인하지 않았다"
     }
    ],
    "counts": {
     "cards": 2,
     "cards_verified": 0,
     "in_card": 3,
     "text_only": 5,
     "missing": 0,
     "candidates": 1
    }
   }
  ],
  "unassigned": [
   {
    "id": "L08",
    "name": "관광진흥법",
    "list": "udo"
   },
   {
    "id": "L11",
    "name": "농어촌정비법",
    "list": "udo"
   },
   {
    "id": "L12",
    "name": "공중위생관리법",
    "list": "udo"
   },
   {
    "id": "L13",
    "name": "자원의 절약과 재활용촉진에 관한 법률",
    "list": "udo"
   },
   {
    "id": "O02",
    "name": "제주특별자치도 생태관광 육성 및 지원에 관한 조례",
    "list": "udo"
   },
   {
    "id": "O03",
    "name": "제주특별자치도 관광진흥 조례",
    "list": "udo"
   },
   {
    "id": "O04",
    "name": "제주특별자치도 공정관광 육성 및 지원 조례",
    "list": "udo"
   },
   {
    "id": "O11",
    "name": "제주특별자치도 환경기본조례",
    "list": "udo"
   },
   {
    "id": "O12",
    "name": "제주특별자치도 1회용품 사용 줄이기 조례",
    "list": "udo"
   },
   {
    "id": "O13",
    "name": "제주특별자치도 폐기물 관리 조례",
    "list": "udo"
   },
   {
    "id": "O15",
    "name": "제주특별자치도 농어촌민박 지원 조례",
    "list": "udo"
   },
   {
    "id": "JL08",
    "name": "지하수법",
    "list": "jeju"
   },
   {
    "id": "JL13",
    "name": "관광진흥법 시행령",
    "list": "jeju"
   },
   {
    "id": "JL14",
    "name": "자연환경보전법 시행령",
    "list": "jeju"
   },
   {
    "id": "JO15",
    "name": "제주특별자치도 용천수 활용 및 보전에 관한 조례",
    "list": "jeju"
   },
   {
    "id": "JO16",
    "name": "제주특별자치도 지하수 관리 조례",
    "list": "jeju"
   },
   {
    "id": "JO17",
    "name": "제주특별자치도 환경보전기금 설치 및 운용 조례",
    "list": "jeju"
   },
   {
    "id": "JO18",
    "name": "제주특별자치도 생태계서비스지불제계약 운영 및 관리 조례",
    "list": "jeju"
   },
   {
    "id": "JO19",
    "name": "제주특별자치도 환경자원총량관리위원회 구성 및 운영 조례",
    "list": "jeju"
   },
   {
    "id": "JO20",
    "name": "제주특별자치도 탄소 없는 섬 조성에 관한 조례",
    "list": "jeju"
   },
   {
    "id": "JO23",
    "name": "제주특별자치도 농어촌민박 시설기준 등에 관한 조례",
    "list": "jeju"
   },
   {
    "id": "JO24",
    "name": "제주특별자치도 농어촌관광 활성화 지원조례",
    "list": "jeju"
   },
   {
    "id": "JO26",
    "name": "제주특별자치도 디지털관광증 발급 및 활성화 조례",
    "list": "jeju"
   },
   {
    "id": "JO27",
    "name": "제주특별자치도 공영관광지 운영평가 조례",
    "list": "jeju"
   }
  ]
 }
}
''';
