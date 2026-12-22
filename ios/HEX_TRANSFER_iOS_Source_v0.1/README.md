# HEX TRANSFER iOS — HEX AUDIO PLAYER

هذه الوحدة تضيف مشغّل صوتيات مدمجاً داخل تطبيق iPhone.

## الوظائف

- استيراد الصوت من Files عبر `fileImporter`.
- استقبال ملفات Open In عبر `onOpenURL`.
- استقبال Share Sheet عبر Target مستقل ينسخ الملف إلى App Group inbox.
- دعم MP3 وWAV وM4A وAAC وFLAC وفق دعم iOS الفعلي.
- مكتبة محلية داخل Application Support.
- استخراج الاسم والفنان والألبوم والمدة وصورة الغلاف عند توفرها.
- تشغيل عبر `AVPlayer` مع استمرار الصوت بعد قفل الشاشة عند ضبط Background Audio.
- تحكم من Lock Screen وControl Center.
- تشغيل/إيقاف، التالي، السابق، seek، repeat، shuffle.
- البحث، المفضلة، إعادة التسمية، الحذف، وقوائم التشغيل.
- حفظ موضع التشغيل في snapshot محلي.
- إضافة الملفات الصوتية الواردة من Windows تلقائياً إلى المكتبة.

## الملفات الرئيسية

- `HEXTransfer/Audio/AudioModels.swift`
- `HEXTransfer/Audio/AudioMetadataService.swift`
- `HEXTransfer/Audio/AudioLibraryStore.swift`
- `HEXTransfer/Audio/AudioPlayerService.swift`
- `HEXTransfer/Audio/AudioImportCoordinator.swift`
- `HEXTransfer/Audio/HEXTransferAudioBridge.swift`
- `HEXTransfer/Audio/AudioLibraryView.swift`
- `HEXTransfer/Audio/AudioPlayerView.swift`
- `HEXTransfer/App/HEXTransferApp.swift`
- `HEXTransferShare/ShareViewController.swift`

## دمج محرك النقل

محرك النقل العام لا يحتاج إلى معرفة تفاصيل المشغّل. بعد حفظ ملف وارد من Windows، ينشر إشعار `HEXTransferAudioEvents.receivedFile` مع `fileURL`. يتولى `HEXTransferAudioBridge` فحص النوع واستيراده إلى المكتبة.

لإرسال ملف صوتي إلى Windows، يحقن التطبيق كائناً يطابق `HEXTransferAudioFileSender` في `AudioLibraryView`. يمرر المشغّل `AudioLibraryStore.fileURL(for:)` إلى محرك النقل العام، مع الحفاظ على الملف كما هو دون تحويل.

## البناء والاختبار

لا يمكن تنفيذ `xcodebuild` في بيئة Windows. على Mac:

1. أنشئ Main App Target وShare Extension Target.
2. أضف ملفات Swift إلى Targets المناسبة.
3. فعّل Background Audio وApp Groups وLocal Network Usage.
4. استبدل `group.com.y785.hextransfer` بمعرف App Group الفعلي المسجل لدى Apple.
5. اختبر على iPhone حقيقي: الاستيراد، قفل الشاشة، شاشة القفل، Control Center، السماعات، انقطاع الشبكة، واستقبال ملف صوتي من Windows.

## قيود iOS

لا يستطيع التطبيق مراقبة تنزيلات التطبيقات الأخرى تلقائياً. يجب استخدام Share Sheet أو Open In أو Files. كما أن استمرار كل عمليات نقل الملفات في الخلفية يخضع لقيود iOS، بينما تشغيل الصوت في الخلفية يعتمد على تفعيل Audio Background Mode واختبار الجهاز الحقيقي.

