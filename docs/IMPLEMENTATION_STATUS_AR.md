# HEX TRANSFER — حالة التنفيذ الحالية

هذا الملف يميز بين متطلبات المواصفة الرئيسية وما تم تنفيذه فعلياً داخل المستودع.

## يعمل حالياً

### Windows MVP

- تطبيق سطح مكتب PySide6.
- EXE واحد قابل للتشغيل على Windows.
- تشغيل خادم محلي تلقائياً على المنفذ `8765`.
- مجلدات `shared`, `received`, و`partial`.
- Token عشوائي محفوظ محلياً.
- عرض الملفات المشتركة وتنزيلها.
- رفع مجزأ مع `upload_id` و`offset`.
- تحقق الحجم وSHA-256.
- منع المسارات خارج الجذر.
- سياسة اسم بديل عند تعارض الملفات.
- QR Pairing فعلي يعرض بيانات الاتصال.
- إعلان الجهاز على الشبكة عبر mDNS/Bonjour-compatible service.
- سجل SQLite لعمليات النقل و`GET /api/history`.
- اختبارات API: 5 اختبارات ناجحة.

### iPhone source

- مكتبة SwiftUI لمشغّل HEX AUDIO PLAYER.
- استيراد Files وOpen In وShare Sheet.
- تشغيل AVPlayer في الخلفية مع Lock Screen وControl Center.
- المفضلة، البحث، الترتيب، الحذف، إعادة التسمية، قوائم التشغيل، وحفظ الموضع.
- جسر لاستيراد الصوتيات الواردة من Windows.
- عقدة `HEXTransferAudioFileSender` لإرسال الملف الصوتي الأصلي إلى محرك النقل العام.
- `HEXTransferClient` لرفع وتنزيل الملفات على أجزاء وبشكل متدفق.
- لوحة نقل iPhone أساسية للاتصال ورفع الملفات وتنزيل الملفات المشتركة.
- `DeviceDiscoveryService` لاكتشاف خدمة Windows عبر Bonjour.

## غير مكتمل بعد

- لا يوجد حالياً تطبيق iPhone كامل لنقل جميع الملفات؛ الموجود هو وحدة الصوتيات ومكتبة المصدر.
- PIN Code مستقل وواجهة QR Scanner بالكاميرا لم تُنفذا بعد؛ parser الاقتران موجود.
- HTTPS/TLS لم يُفعّل في Windows MVP.
- واجهة Windows الحالية ليست C#/.NET/WPF؛ هي Python/FastAPI/PySide6 مؤقتاً.
- سجل SQLite موجود في Windows MVP، لكنه ليس بعد نموذج SQLite النهائي الذي يشمل Devices وTransferChunks وSettings وHistory بالكامل.
- الاستكمال بعد انقطاع الشبكة يحتاج محرك جلسات دائم بين الطرفين.
- اللغات الفرنسية والإنجليزية لم تكتمل.
- لا يوجد IPA؛ بناء iOS يحتاج Xcode على Mac وتوقيع Apple.
- لم تُجرَ اختبارات iPhone فعلية أو اختبار ملفات 4K/5GB من جهاز حقيقي.

## ملفات التسليم الحالية

- Windows: `windows/dist/HEX_TRANSFER.exe`.
- Windows ZIP: `windows/HEX_TRANSFER_Windows_v0.1.2.zip`.
- iOS source: `ios/HEX_TRANSFER_iOS_Source_v0.1.zip`.

## القرار الفني

النسخة الحالية قابلة للتشغيل كـ MVP Windows، لكنها ليست الإصدار النهائي HEX TRANSFER 1.0 حسب المواصفة الرئيسية. لا ينبغي إعلان ميزات QR أو TLS أو النقل الكامل على iPhone جاهزة قبل تنفيذها واختبارها على أجهزة حقيقية.

