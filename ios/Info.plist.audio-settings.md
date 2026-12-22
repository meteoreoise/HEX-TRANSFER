# إعدادات Xcode المطلوبة لـ HEX AUDIO PLAYER

هذه الملفات هي كود المصدر وإعدادات مرجعية، وليست بديلاً عن إعداد Target فعلي داخل Xcode.

## Main iOS target

فعّل:

- **Signing & Capabilities → Background Modes → Audio, AirPlay, and Picture in Picture**.
- **Signing & Capabilities → App Groups** مع المجموعة نفسها الموجودة في `HEXTransferAudio.entitlements`.
- **Privacy – Local Network Usage Description** لشرح اتصال HEX TRANSFER بالكمبيوتر داخل الشبكة المحلية.
- **Document Types / Imported Type Identifiers** لامتدادات الصوت التي سيستقبلها التطبيق عبر Open In.

أضف في `Info.plist` عند الحاجة:

```xml
<key>NSLocalNetworkUsageDescription</key>
<string>يستخدم HEX TRANSFER الشبكة المحلية لنقل الملفات بين iPhone وWindows.</string>
<key>UIBackgroundModes</key>
<array>
    <string>audio</string>
</array>
```

## Share Extension target

- أضف `ios/HEXTransferShare/ShareViewController.swift` إلى Target منفصل من نوع Share Extension.
- اربط Target بملف `HEXTransferShare.entitlements`.
- فعّل App Group نفسها للـ Main App والـ Share Extension.
- أضف `NSExtensionActivationRule` لقبول `public.audio` أو أنواع الصوت المطلوبة.
- يجب أن تنسخ الإضافة الملفات إلى `IncomingAudio` داخل App Group، ثم يقرأها التطبيق الأساسي عند فتحه.

## التشغيل الخلفي وشاشة القفل

الكود يضبط `AVAudioSession` على فئة `playback`، ويستخدم `AVPlayer` و`MPNowPlayingInfoCenter` و`MPRemoteCommandCenter`. لا يُعلن التشغيل في الخلفية جاهزاً قبل اختبار جهاز iPhone فعلي بعد قفل الشاشة، وتوصيل سماعة، واستقبال مقاطعة صوتية.

## التكامل مع نقل Windows

بعد اكتمال تنزيل ملف من Windows، يستدعي محرك النقل:

```swift
NotificationCenter.default.post(
    name: HEXTransferAudioEvents.receivedFile,
    object: nil,
    userInfo: [HEXTransferAudioEvents.fileURLKey: downloadedFileURL]
)
```

إذا كان الملف صوتياً، تضيفه `HEXTransferAudioBridge` تلقائياً إلى المكتبة. أما إرسال ملف صوتي إلى Windows فيتم عبر محرك النقل العام باستخدام `AudioLibraryStore.fileURL(for:)`.

