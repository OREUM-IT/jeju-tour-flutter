/// Screen strings that exist only in the app (no web TSX key, so neither the
/// bundled snapshot nor the live refresh of the web dictionaries has them).
///
/// They belong to the native certification gates kept on purpose
/// (docs/MIGRATION.md 결정이 필요한 항목 5: the transfer consent and the
/// 2-minute location freshness check) and to the import offer for the old
/// app's device 등반 일정 (내 여행 › 한라산 등반 일정). Lowest priority in the merge — a web
/// dictionary that later carries the same key wins.
library;

const appOnlyStrings = <String, Map<String, String>>{
  'en': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        'Hiking plans saved by the earlier app on this device can be moved to your account.',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?':
        'Move the earlier hiking plans on this device to the account you are signed in to?',
    '기존 등반 일정 가져오기': 'Import earlier hiking plans',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.':
        'Please measure your location again. Certification uses a location from the last 2 minutes.',
    '전송 동의를 확인해 주세요.': 'Please confirm that you agree to send this.',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.':
        'Your nickname, location and photo are sent to the OREUM IT certification server.',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.':
        'The photo and location are sent when you press the certify button.',
  },
  'id': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        'Rencana pendakian dari aplikasi lama di perangkat ini bisa dipindahkan ke akunmu.',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?':
        'Pindahkan rencana pendakian lama di perangkat ini ke akun yang sedang masuk?',
    '기존 등반 일정 가져오기': 'Impor rencana pendakian lama',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.':
        'Ukur ulang lokasimu. Sertifikasi memakai lokasi dari 2 menit terakhir.',
    '전송 동의를 확인해 주세요.': 'Centang persetujuan pengiriman terlebih dahulu.',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.':
        'Nama panggilan, lokasi, dan foto dikirim ke server sertifikasi OREUM IT.',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.':
        'Foto dan lokasi dikirim saat kamu menekan tombol sertifikasi.',
  },
  'ja': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        'この端末に残っている以前のアプリの登山日程をアカウントに移せます。',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?': 'この端末の以前の登山日程を、ログイン中のアカウントに移しますか？',
    '기존 등반 일정 가져오기': '以前の登山日程を取り込む',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.':
        '位置をもう一度測定してください。認証には直近2分以内の位置を使います。',
    '전송 동의를 확인해 주세요.': '送信への同意を確認してください。',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.': 'ニックネーム・位置・写真をOREUM IT認証サーバーに送信します。',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.': '写真と位置は認証ボタンを押したときに送信されます。',
  },
  'ms': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        'Rancangan mendaki daripada aplikasi lama pada peranti ini boleh dipindahkan ke akaun anda.',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?':
        'Pindahkan rancangan mendaki lama pada peranti ini ke akaun yang sedang log masuk?',
    '기존 등반 일정 가져오기': 'Import rancangan mendaki lama',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.':
        'Sila ukur semula lokasi anda. Pensijilan menggunakan lokasi dalam 2 minit terakhir.',
    '전송 동의를 확인해 주세요.': 'Sila sahkan persetujuan penghantaran.',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.':
        'Nama samaran, lokasi dan foto dihantar ke pelayan pensijilan OREUM IT.',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.':
        'Foto dan lokasi dihantar apabila anda menekan butang pensijilan.',
  },
  'th': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        'ย้ายแผนเดินเขาที่บันทึกจากแอปเดิมในอุปกรณ์นี้ไปยังบัญชีของคุณได้',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?':
        'ย้ายแผนเดินเขาเดิมในอุปกรณ์นี้ไปยังบัญชีที่เข้าสู่ระบบอยู่หรือไม่',
    '기존 등반 일정 가져오기': 'นำเข้าแผนเดินเขาเดิม',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.':
        'โปรดวัดตำแหน่งอีกครั้ง การยืนยันใช้ตำแหน่งภายใน 2 นาทีล่าสุด',
    '전송 동의를 확인해 주세요.': 'โปรดยืนยันการยินยอมส่งข้อมูล',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.':
        'ระบบจะส่งชื่อเล่น ตำแหน่ง และรูปภาพไปยังเซิร์ฟเวอร์ยืนยันของ OREUM IT',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.': 'รูปภาพและตำแหน่งจะถูกส่งเมื่อกดปุ่มยืนยัน',
  },
  'yue': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        '呢部裝置入面舊版 App 嘅登山行程可以搬去你個帳戶。',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?': '要將呢部裝置嘅舊登山行程搬去而家登入緊嘅帳戶嗎？',
    '기존 등반 일정 가져오기': '匯入舊登山行程',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.': '請重新量度位置。認證會用最近 2 分鐘內嘅位置。',
    '전송 동의를 확인해 주세요.': '請確認同意傳送。',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.': '暱稱、位置同相片會傳送去 OREUM IT 認證伺服器。',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.': '相片同位置會喺你撳認證掣嗰陣傳送。',
  },
  'zh-TW': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.': '此裝置上舊版 App 的登山行程可以移到你的帳戶。',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?': '要將此裝置上的舊登山行程移到目前登入的帳戶嗎？',
    '기존 등반 일정 가져오기': '匯入舊登山行程',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.': '請重新測量位置。認證使用最近 2 分鐘內的位置。',
    '전송 동의를 확인해 주세요.': '請確認同意傳送。',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.': '暱稱、位置與照片將傳送至 OREUM IT 認證伺服器。',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.': '照片與位置會在按下認證按鈕時傳送。',
  },
  'zh': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.': '此设备上旧版应用的登山行程可以移到你的账户。',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?': '要将此设备上的旧登山行程移到当前登录的账户吗？',
    '기존 등반 일정 가져오기': '导入旧登山行程',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.': '请重新测量位置。认证使用最近 2 分钟内的位置。',
    '전송 동의를 확인해 주세요.': '请确认同意发送。',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.': '昵称、位置和照片将发送至 OREUM IT 认证服务器。',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.': '照片和位置会在按下认证按钮时发送。',
  },
  'ru': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        'Графики восхождений, оставшиеся от прежнего приложения на этом устройстве, можно перенести в текущий аккаунт.',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?':
        'Перенести прежние графики восхождений с этого устройства в аккаунт, в который вы вошли?',
    '기존 등반 일정 가져오기': 'Импортировать прежние графики восхождений',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.':
        'Определите местоположение ещё раз. Для подтверждения используется местоположение, полученное за последние 2 минуты.',
    '전송 동의를 확인해 주세요.': 'Подтвердите согласие на отправку.',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.':
        'Никнейм, местоположение и фото отправляются на сервер подтверждения OREUM IT.',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.':
        'Фото и местоположение отправляются при нажатии кнопки подтверждения.',
  },
  'es': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        'Puedes importar a tu cuenta actual los itinerarios de senderismo que la app anterior dejó en este dispositivo.',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?':
        '¿Importar los itinerarios de senderismo anteriores de este dispositivo a la cuenta con la que has iniciado sesión?',
    '기존 등반 일정 가져오기': 'Importar itinerarios de senderismo anteriores',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.':
        'Vuelve a medir tu ubicación. La verificación usa una ubicación de los últimos 2 minutos.',
    '전송 동의를 확인해 주세요.': 'Confirma que aceptas el envío.',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.':
        'Tu apodo, tu ubicación y tu foto se envían al servidor de verificación de OREUM IT.',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.':
        'La foto y la ubicación se envían al pulsar el botón de verificación.',
  },
  'vi': {
    '이 기기에 남아 있는 예전 앱의 등반 일정을 현재 계정으로 가져올 수 있어요.':
        'Bạn có thể nhập các lịch trình leo núi mà ứng dụng cũ còn lưu trên thiết bị này vào tài khoản hiện tại.',
    '이 기기의 예전 등반 일정을 현재 로그인한 계정으로 가져올까요?':
        'Nhập các lịch trình leo núi cũ trên thiết bị này vào tài khoản bạn đang đăng nhập?',
    '기존 등반 일정 가져오기': 'Nhập lịch trình leo núi cũ',
    '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.':
        'Vui lòng đo lại vị trí. Việc xác minh dùng vị trí trong vòng 2 phút gần nhất.',
    '전송 동의를 확인해 주세요.': 'Vui lòng xác nhận đồng ý gửi dữ liệu.',
    '닉네임·위치·사진을 오름잇 인증 서버에 전송합니다.':
        'Biệt danh, vị trí và ảnh của bạn sẽ được gửi đến máy chủ xác minh của OREUM IT.',
    '사진과 위치는 인증 버튼을 누를 때 전송됩니다.':
        'Ảnh và vị trí được gửi khi bạn nhấn nút xác minh.',
  },
};
