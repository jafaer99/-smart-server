# دليل النشر خطوة بخطوة

اعمل خطوة واحدة كل مرة. إذا توقفت بأي خطوة اسأل Claude عنها.

## 1. الحسابات
- [ ] افتح حساب Google Play Console: https://play.google.com/console (رسم 25$ مرة واحدة).
- [ ] افتح حساب AdMob: https://admob.google.com وتأكد أن بلدك مدعوم للدفع قبل كل شيء.
- [ ] لبيع "إزالة الإعلانات" تحتاج ملف دفع (Payments profile) داخل Play Console. تأكد أن بلدك مدعوم للبيع. إذا لم يكن مدعومًا تبقى اللعبة تعمل بالإعلانات فقط.

## 2. AdMob
- [ ] Apps ثم Add app ثم Android، والاسم Block Craft: Paper Puzzle.
- [ ] أنشئ 4 وحدات: Banner و Interstitial و Rewarded و App open.
- [ ] انسخ 5 أرقام (رقم التطبيق فيه علامة ~ والوحدات فيها /) وأعطها لـ Claude ليبني النسخة النهائية.
- [ ] Privacy & messaging: أنشئ رسالة European regulations وانشرها.
- [ ] لا تضغط أبدًا على إعلانات لعبتك الحقيقية. Google توقف الحساب بسببها. سجّل هاتفك من Settings ثم Test devices.

## 3. سياسة الخصوصية
- [ ] بملف `docs/privacy_policy.html` بدّل REPLACE_DATE و REPLACE_CONTACT_EMAIL.
- [ ] ارفعه على رابط عام (مثل Google Sites أو GitHub Pages) واحفظ الرابط.

## 4. Play Console
- [ ] Create app: لعبة، مجانية.
- [ ] Store listing: النصوص من `docs/store_listing.md` والصور من مجلد `store`.
- [ ] App content:
  - Privacy policy: الرابط من الخطوة 3.
  - Ads: نعم.
  - Advertising ID: نعم، للإعلانات والتحليل ومنع الاحتيال.
  - Target audience: 13 سنة فما فوق. لا تختر الأطفال.
  - Content rating: املأ الاستبيان (لا عنف، لا قمار، نعم للمشتريات).
  - Data safety: اتبع صفحة Google لمكتبة الإعلانات:
    https://developers.google.com/admob/android/privacy/play-data-disclosure
    (موقع تقريبي من IP، تفاعل، تشخيص، معرّفات جهاز. تُجمع وتُشارك، ومشفّرة بالنقل.)
- [ ] ارفع ملف AAB على Closed testing.
- [ ] Monetize ثم Products ثم One-time products: المعرّف `remove_ads` بالضبط، السعر 2.99$، ثم Activate.
- [ ] Settings ثم License testing: أضف بريدك حتى تجرب الشراء بدون دفع.

## 5. الاختبار المغلق (12 شخص، 14 يوم)
الحسابات الشخصية الجديدة لازم 12 مختبِر على الأقل مشتركين 14 يوم متواصلة قبل طلب النشر:
https://support.google.com/googleplay/android-developer/answer/14151465
- [ ] اجمع 15 إلى 20 شخص احتياطًا، كل واحد بحساب Google على أندرويد.
- [ ] أضف بريدهم، وأرسل لهم رابط الاشتراك.
- [ ] اطلب منهم فتح اللعبة كل يوم وكتابة ملاحظاتهم.
- [ ] بعد 14 يوم: Apply for production.

## 6. بعد النشر
- [ ] اربط اللعبة بالمتجر من AdMob (App settings).
- [ ] انشر ملف app-ads.txt إذا طلبه AdMob.

## المفتاح
`release.keystore` وكلمة سره في `signing.env`. احفظهما في مكانين خاصين بك ولا ترسلهما لأحد. بدونهما لا تستطيع رفع تحديث إلا بعد طلب مفتاح جديد من Google.
