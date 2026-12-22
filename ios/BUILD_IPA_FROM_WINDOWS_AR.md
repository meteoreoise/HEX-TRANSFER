# بناء IPA من Windows بدون Mac

## الحقيقة المهمة

لا يمكن بناء IPA قابل للتثبيت على iPhone من Windows وحده، لأن بناء iOS يحتاج Xcode على macOS، ولأن تطبيقات iPhone الحقيقية يجب أن تكون موقّعة بشهادة Apple وProvisioning Profile.

الحل العملي: ارفع مشروع Xcode إلى خدمة بناء macOS سحابية مثل Codemagic، ثم حمّل IPA الناتج.

## قبل البداية

تحتاج إلى:

1. حساب Apple Developer Program فعال.
2. حساب App Store Connect.
3. Bundle ID، مثال:

   ```text
   com.y785.hextransfer
   ```

4. مشروع Xcode كامل يحتوي على:
   - Main iOS App Target.
   - Share Extension Target.
   - Scheme باسم `HEXTransfer`.
   - ملفات Swift الموجودة في هذا المجلد.

> ملف `HEX_TRANSFER_iOS_Source_v0.2.0.zip` يحتوي على المصدر، لكنه ليس مشروع Xcode `.xcodeproj` مكتمل البناء. يجب إنشاء Target وScheme قبل تشغيل خدمة البناء.

## الطريقة الأسهل: Codemagic

### 1. إنشاء مشروع Xcode

من جهاز Mac مستعار أو خدمة Mac سحابية:

1. افتح Xcode.
2. اختر **Create a new Xcode project → iOS App**.
3. الاسم: `HEXTransfer`.
4. Interface: SwiftUI.
5. Language: Swift.
6. Bundle Identifier: `com.y785.hextransfer`.
7. أضف مجلدات `HEXTransfer` و`HEXTransferShare` من المصدر إلى Targets المناسبة.
8. أضف Share Extension باسم `HEXTransferShare`.
9. فعّل Background Audio وApp Groups وLocal Network.
10. تأكد أن Scheme اسمه `HEXTransfer`.

### 2. رفع المشروع إلى GitHub

أنشئ مستودعاً خاصاً وارفع:

```text
HEXTransfer.xcodeproj
HEXTransfer/
HEXTransferShare/
ios/HEXTransferAudio.entitlements
ios/HEXTransferShare.entitlements
```

لا ترفع ملفات `.p12` أو `.mobileprovision` أو مفاتيح Apple إلى GitHub.

### 3. إعداد Codemagic

1. أنشئ حساباً في Codemagic.
2. اختر **Add application**.
3. اربط GitHub واختر المستودع.
4. اختر **iOS / Native**.
5. حدّد Xcode والإصدار المطلوب.
6. أضف App Store Connect API Key في إعدادات Codemagic.
7. فعّل Automatic code signing.
8. اختر Bundle ID: `com.y785.hextransfer`.
9. اختر التوزيع:
   - `app_store` للحصول على IPA لـ TestFlight/App Store.
   - `ad_hoc` للتجربة على أجهزة مسجلة فقط.
10. ابدأ Build.

بعد نجاح البناء سيظهر ملف `.ipa` ضمن Artifacts ويمكن تنزيله مباشرة من Codemagic.

## TestFlight هو الاختيار الصحيح للاختبار

للاختبار على iPhone، استخدم توزيع `app_store` ثم ارفع البناء إلى TestFlight. هذا أفضل من محاولة استعمال IPA غير موقّع.

IPA غير موقّع لا يُثبت عادةً على iPhone. أما Ad Hoc فيحتاج تسجيل UDID لكل جهاز داخل Apple Developer، ثم إنشاء Provisioning Profile مناسب.

## بديل: GitHub Actions

يمكن استخدام GitHub Actions مع runner من نوع `macos-latest`، لكنك تحتاج أيضاً إلى:

- مشروع Xcode كامل.
- شهادة Apple Distribution أو Development.
- Provisioning Profile مطابق لـ Bundle ID.
- تخزين الشهادة والمفاتيح كـ GitHub Secrets.

هذه الطريقة أكثر تعقيداً من Codemagic، ولا تلغي الحاجة إلى حساب Apple Developer.

## إعدادات Xcode المطلوبة للمشروع

- Bundle ID: `com.y785.hextransfer`.
- App Group: `group.com.y785.hextransfer`.
- Background Mode: Audio, AirPlay, and Picture in Picture.
- Local Network Usage Description.
- Document Types للملفات الصوتية.
- Share Extension مع نفس App Group.

## روابط المصدر

- [Apple: إنشاء App Store provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile)
- [Apple: إنشاء Development provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile)
- [Codemagic: توقيع تطبيقات iOS](https://docs.codemagic.io/code-signing-yaml/signing/)
- [Codemagic: بناء تطبيق iOS أصلي](https://docs.codemagic.io/yaml-basic-configuration/building-a-native-ios-app/)

