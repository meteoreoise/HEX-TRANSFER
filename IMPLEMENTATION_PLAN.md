# HEX TRANSFER — خطة تنفيذ MVP

## القرار

تنفيذ MVP عملي على Windows داخل هذا المستودع، باستخدام Python وFastAPI وUvicorn، مع واجهة PySide6 اختيارية/أساسية. سيحافظ الخادم على توافق REST مع تطبيق iPhone لاحقاً. تطبيق iOS ومشغّل الصوتيات وQR وHTTPS والاستكمال المتقدم مراحل لاحقة؛ بناء iOS غير ممكن من بيئة Windows الحالية لغياب Xcode/macOS.

## نطاق MVP

- تشغيل خادم محلي على المنفذ `8765`.
- مجلدات `windows/shared`, `windows/received`, و`windows/partial`.
- `GET /api/health`.
- عرض الملفات المشتركة وتنزيلها بعد المصادقة.
- رفع الملفات إلى Windows على أجزاء مع `upload_id` و`offset`.
- التحقق من الحجم وSHA-256 قبل اعتماد الملف.
- Token في `X-HEX-Token`.
- منع Path Traversal وحصر الوصول في الجذر المصرح به.
- سياسة واضحة لتعارض أسماء الملفات.
- سجل نقل أساسي وحالات نجاح/فشل/إلغاء.
- واجهة PySide6 لبدء/إيقاف الخادم وعرض العنوان والمجلدات والعمليات.

## الملفات المقترحة

- `windows/requirements.txt` — الاعتمادات.
- `windows/hex_transfer/server.py` — تطبيق FastAPI والمسارات.
- `windows/hex_transfer/config.py` — إعدادات المسارات والمنفذ وToken.
- `windows/hex_transfer/security.py` — المصادقة وتطبيع المسارات.
- `windows/hex_transfer/storage.py` — إدارة المجلدات والملفات المؤقتة وSHA-256.
- `windows/hex_transfer/transfers.py` — حالات الرفع المجزأ والاستكمال والتحقق.
- `windows/hex_transfer/models.py` — نماذج الطلبات والاستجابات.
- `windows/hex_transfer/desktop.py` — واجهة PySide6.
- `windows/tests/` — اختبارات API والأمان وسلامة الملفات.
- `windows/shared`, `windows/received`, `windows/partial` — بيانات تشغيل محلية، مع `.gitkeep` فقط.
- `windows/README.md` — التثبيت والتشغيل والاختبار.

## ترتيب التنفيذ

1. إنشاء هيكل Windows وبيئة تشغيل موثقة.
2. بناء طبقة الإعدادات والتخزين ومسارات الملفات الآمنة.
3. تنفيذ health وlist/download مع Token.
4. تنفيذ start/chunk/status/complete/cancel للرفع المجزأ.
5. إضافة SHA-256 وسياسة التعارض والتنظيف الآمن.
6. إضافة سجل نقل محلي وحالات قابلة للعرض.
7. بناء واجهة PySide6 الأساسية وتشغيل الخادم منها.
8. إضافة اختبارات آلية ومختبرات Smoke محلية.
9. تحديث التوثيق بحالة الميزات الفعلية وقيود MVP.

## التحقق

- `python -m pytest windows/tests -q`.
- تشغيل الخادم والتحقق من `/api/health`.
- اختبار Token صحيح وخاطئ.
- اختبار قائمة وتنزيل ملف من `shared`.
- رفع ملف صغير وكبير على أجزاء والتحقق من SHA-256.
- اختبار اسم عربي ومسافات وتعارض اسم.
- اختبار `../` والمسارات المطلقة والروابط الرمزية عند الإمكان.
- اختبار إلغاء الرفع وبقاء/تنظيف `partial`.
- تشغيل الواجهة والتحقق من عرض الحالة والمنفذ والمجلدات.

## ما بعد MVP

إضافة iOS SwiftUI على Mac، الاقتران عبر QR، اكتشاف Bonjour/mDNS، HTTPS بشهادات مناسبة، Background URLSession، تطبيق سياسة الأجهزة الموثوقة، ثم Audio Player واختبارات الأجهزة الحقيقية.

