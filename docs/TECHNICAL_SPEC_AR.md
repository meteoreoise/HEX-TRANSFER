# HEX TRANSFER v78.5 — المواصفات التقنية

## 1. المعمارية

يتكون النظام من مكوّنين:

```text
iPhone App (SwiftUI)
        │  HTTP/HTTPS داخل الشبكة المحلية + X-HEX-Token
        ▼
Windows Desktop (PySide6 + FastAPI/Uvicorn)
        │
        ├── shared/   الملفات المتاحة للتنزيل
        ├── received/ الملفات المكتملة من الهاتف
        └── partial/  الأجزاء والعمليات المؤقتة
```

لا توجد خدمة سحابية مطلوبة في التصميم الأساسي. يعمل Windows كخادم محلي، ويعمل iPhone كعميل نقل ومكتبة صوتيات.

## 2. التقنيات المقترحة

### iPhone

- SwiftUI للواجهة.
- URLSession للاتصال والنقل.
- Background URLSession للعمليات التي تحتاج استكمالاً في الخلفية ضمن قيود iOS.
- Uniform Type Identifiers وDocument Picker لاختيار الملفات.
- Share Extension أو آليات المشاركة المدعومة.
- AVFoundation وAVPlayer للتشغيل.
- AVAudioSession لجلسة الصوت.
- MediaPlayer وMPNowPlayingInfoCenter لمعلومات شاشة القفل.
- MPRemoteCommandCenter لأوامر التشغيل الخارجية.
- Keychain لحفظ Token وبيانات الأجهزة الموثوقة.

### Windows

- Python 3.10 أو أحدث.
- FastAPI لبناء API المحلي.
- Uvicorn لتشغيل الخادم.
- PySide6 لواجهة سطح المكتب.
- hashlib/SHA-256 للتحقق من سلامة الملفات.
- مجلدات منفصلة للملفات المشتركة والمستلمة والمؤقتة.

## 3. ثوابت التشغيل المقترحة

| الثابت | القيمة/القاعدة |
|---|---|
| المنفذ الافتراضي | `8765` |
| فحص الصحة المحلي | `GET /api/health` |
| ترويسة المصادقة | `X-HEX-Token` |
| مجلد المشاركة | `windows/shared` أو مجلد يحدده المستخدم |
| مجلد الاستقبال | `windows/received` |
| المجلد المؤقت | `windows/partial` |
| عنوان الاختبار المحلي | `http://127.0.0.1:8765` |
| عنوان iPhone | عنوان IP الفعلي للكمبيوتر، وليس `127.0.0.1` |

## 4. عقد API المقترحة

> يجب تثبيت هذه العقود قبل ربط تطبيق iPhone بالخادم. أي تغيير في الاسم أو الشكل يحتاج تحديث العميل والخادم معاً.

### `GET /api/health`

فحص جاهزية الخادم.

مثال استجابة:

```json
{
  "status": "ready",
  "version": "0.1"
}
```

### `GET /api/files`

يعيد الملفات الموجودة في مجلد المشاركة فقط، مع بيانات وصفية مثل الاسم والحجم والتاريخ والبصمة عند توفرها.

مثال:

```json
{
  "files": [
    {
      "name": "example.pdf",
      "size": 1048576,
      "mime_type": "application/pdf",
      "modified_at": "2026-12-22T20:00:00Z"
    }
  ]
}
```

### `GET /api/files/{name}`

ينزل ملفاً من `shared` بعد التحقق من Token وتطبيع الاسم ومنع الخروج من المجلد.

### `POST /api/uploads/start`

ينشئ عملية رفع جديدة.

طلب مقترح:

```json
{
  "filename": "photo.heic",
  "size": 5242880,
  "sha256": "<64-hex-characters>",
  "mime_type": "image/heic"
}
```

استجابة مقترحة:

```json
{
  "upload_id": "<opaque-id>",
  "offset": 0,
  "status": "pending"
}
```

### `PUT /api/uploads/{upload_id}?offset=N`

يرسل جزءاً من الملف. يجب أن يساوي `offset` الموضع المسجل في الخادم. يعيد الخادم الموضع الجديد، مثلاً:

```json
{
  "upload_id": "<opaque-id>",
  "received": 1048576,
  "next_offset": 1048576
}
```

### `GET /api/uploads/{upload_id}/status`

يعيد الحالة والموضع الحالي والحجم المتوقع:

```json
{
  "upload_id": "<opaque-id>",
  "status": "transferring",
  "received": 1048576,
  "size": 5242880
}
```

### `POST /api/uploads/{upload_id}/complete`

يغلق العملية، يتحقق من الحجم وSHA-256، ثم ينقل الملف المؤقت إلى `received` فقط عند النجاح.

استجابة نجاح مقترحة:

```json
{
  "status": "completed",
  "filename": "photo.heic",
  "size": 5242880,
  "sha256": "<64-hex-characters>"
}
```

### `DELETE /api/uploads/{upload_id}`

يلغي العملية ويحذف بياناتها المؤقتة بعد التأكد من عدم استخدامها من عملية أخرى.

## 5. قواعد النقل

1. يحدد العميل الاسم والحجم وSHA-256 قبل بدء الرفع.
2. ينشئ الخادم مجلداً مؤقتاً باسم غير قابل للتخمين، وليس بناءً على اسم المستخدم مباشرة.
3. يستقبل الخادم أجزاء محدودة الحجم فقط.
4. يتحقق من `offset` قبل كتابة كل جزء.
5. لا يثق باسم الملف أو MIME type الوارد من العميل وحده.
6. بعد اكتمال الحجم، يعيد حساب SHA-256 من الملف الموجود على القرص.
7. يستخدم اسماً بديلاً أو يطلب سياسة استبدال صريحة عند وجود ملف بنفس الاسم.
8. ينقل الملف ذرياً قدر الإمكان من `partial` إلى `received`.
9. لا تعتبر العملية ناجحة إلا بعد إعادة نتيجة التحقق للعميل.

## 6. الأمان التقني

### المصادقة

- يجب إرسال Token مع كل مسار محمي.
- يكون Token عشوائياً وقوياً وقابلاً للإلغاء وإعادة الإصدار.
- لا يُسجل Token في سجلات عامة ولا يُضمّن في الشيفرة.
- تحفظ نسخة iPhone في Keychain.

### المسارات والملفات

- طبّع أسماء الملفات قبل الإنشاء.
- ارفض `..` والفواصل والمسارات المطلقة ومحاولات Null byte.
- اربط كل عملية بقاعدة المجلد المسموح به.
- امنع symlink/junction من تجاوز مجلد الجذر إذا كان ذلك ممكناً على Windows.
- لا تسمح بتنزيل ملف غير موجود في `shared`.

### الشبكة

- الاستماع على الشبكة المحلية فقط في الوضع التطويري.
- السماح عبر Windows Firewall على Private Network فقط.
- عدم فتح المنفذ على الإنترنت العام.
- استخدام HTTPS أو قناة موثوقة مشفرة عند التعامل مع شبكة غير موثوقة.

## 7. نموذج بيانات محلي مقترح

### TransferRecord

```text
id: string
filename: string
direction: iphone_to_windows | windows_to_iphone
size: integer
sha256: string?
status: enum
bytes_transferred: integer
started_at: datetime
completed_at: datetime?
error_code: string?
error_message: string?
temporary_path: string?
```

### TrustedDevice

```text
id: string
display_name: string
host: string
port: integer
token_reference: Keychain reference
last_seen_at: datetime?
is_trusted: boolean
```

### AudioItem

```text
id: string
local_path: string
filename: string
size: integer
duration: number?
artist: string?
album: string?
cover_art_path: string?
sha256: string?
is_favorite: boolean
last_position: number
```

## 8. أخطاء API المقترحة

يُفضّل توحيد الأخطاء في الشكل الآتي:

```json
{
  "error": {
    "code": "OFFSET_MISMATCH",
    "message": "The requested offset does not match the stored upload state.",
    "details": {
      "expected_offset": 1048576,
      "received_offset": 0
    }
  }
}
```

أكواد متوقعة: `UNAUTHORIZED`, `NOT_FOUND`, `INVALID_PATH`, `OFFSET_MISMATCH`, `SIZE_MISMATCH`, `HASH_MISMATCH`, `CONFLICT`, `DISK_FULL`, `RATE_LIMITED`, `INTERNAL_ERROR`.

## 9. الاختبارات المطلوبة

### وظيفية

- نقل صورة وفيديو وصوت ومستند وملف ثنائي.
- نقل عدة ملفات.
- اسم ملف عربي ومسافات وأحرف خاصة آمنة.
- ملف موجود مسبقاً وسياسة التعارض.
- Token صحيح وخاطئ ومنتهي/ملغى.
- ملف خارج المجلد المسموح ومحاولة `../`.

### الاعتمادية

- قطع الشبكة أثناء كل مرحلة.
- استئناف من offset صحيح.
- offset خاطئ أو جزء مكرر.
- امتلاء القرص.
- إغلاق الخادم وإعادة تشغيله.
- ملف كبير واستهلاك الذاكرة.

### iPhone والصوت

- استيراد Files وShare Sheet.
- تشغيل أمامي وخلفي على جهاز حقيقي.
- قفل الشاشة، Control Center، سماعات، ومقاطعة مكالمة.
- صيغ مدعومة وغير مدعومة.
- تصدير الملف إلى Files.

### التوافق

- Windows 10 وWindows 11 حسب نطاق الإصدار.
- iPhone وإصدارات iOS المستهدفة فعلياً.
- Wi‑Fi منزلي، LAN، وHotspot.
- شبكة ضيوف/عزل أجهزة لتوثيق الفشل المتوقع.

