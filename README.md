# منصة إدارة مستودع Fast Buildings

ملف التوثيق الرئيسي للمشروع (يصلح كبرومبت تسليم لأي مساعد ذكاء اصطناعي). مفيش فيه أي باسورد أو مفتاح سري.

## 1) المطلوب منك (المساعد)

أنت بتكمل شغل على مشروع Flutter جاهز. اقرأ الملفات الموجودة قبل أي تعديل، ما تعيدش كتابة حاجة شغالة، وما تغيرش قواعد الأمان بدون ما توضح السبب. التعليقات والواجهة بالعربي المصري، والتطبيق RTL. لو في حاجة مش متأكد منها قولها بدل ما تخمن.

## 2) فكرة المشروع

منصة لإدارة مخزن شركة مقاولات (Fast Buildings، منذ 1983). تشتغل على Flutter Web وAndroid. التقنيات: Flutter، Firebase Auth وFirestore، Riverpod (state)، go_router (التنقل)، وضع فاتح وغامق. الأدوار:

- admin (مدير): صلاحية كاملة: الأصناف، الحسابات، التقارير، كل الحركات.

- technician (فني): بيشوف أصناف وحركات مهنته بس. canAdd يضيف كمية، canRemove يسحب كمية. مفيش تعديل أو حذف أصناف.

قواعد ثابتة: كل تغيير في الكمية = معاملة Firestore (Transaction) واحدة بتعدل الصنف وتكتب حركة في السجل. السجل (movements) ما بيتعدلش ولا بيتمسح. حذف الصنف soft delete (active=false). الصلاحيات متفرضة في Firestore Rules مش في الواجهة بس.

## 3) بنية الملفات ومسؤولية كل ملف

- pubspec.yaml : الحزم: riverpod, go_router, firebase_core/auth/firestore, fl_chart (رسوم), image_picker + image (ضغط الصور), excel + pdf + file_saver (التصدير). ملحوظة: firebase_storage متضافة بس مش مستخدمة حاليًا. الخط Cairo والشعار في assets.

- lib/main.dart : نقطة البداية: تشغيل Firebase ثم التطبيق (RTL، الثيم، الراوتر). لو Firebase مش متضبط بيعرض شاشة تنبيه.

- lib/firebase_options.dart : إعدادات Firebase (web مضبوط على المشروع warehouse-contractor، android لسه placeholder). بيتولد بـ flutterfire configure.

- lib/core/constants.dart : اسم التطبيق، المهن (kTrades)، أسماء الـ collections، الأدوار.

- lib/core/firebase_setup.dart : initFirebase، وضع الـ emulator (--dart-define=USE_EMULATOR=true)، وتطبيق Firebase تاني (secondary) لإنشاء حسابات الفنيين من غير ما المدير يتسجل خروج.

- lib/core/router/app_router.dart : المسارات (login, setup, home, inventory, inventory/new, inventory/:id, inventory/:id/edit, movements, reports, accounts) وحراسة الصلاحيات (الفني ما يدخلش reports/accounts).

- lib/core/theme/app_theme.dart, theme_mode_provider.dart : الثيمات الفاتح والغامق وتبديلهم.

- lib/core/widgets/app_shell.dart : الإطار الرئيسي: الشريط العلوي (الشعار + اسم المستخدم + الوضع الغامق + خروج) والقائمة الجانبية/السفلية حسب الدور.

- lib/core/widgets/common.dart, states.dart : عناصر مشتركة (شارات الحالة، بطاقات، حوارات التأكيد) وحالات التحميل/الخطأ/الفراغ.

- lib/core/utils/username.dart, format.dart : تحويل اسم المستخدم لإيميل داخلي name@company.local والتحقق منه؛ تنسيق التواريخ والأرقام.

- lib/core/export/export_service.dart : تصدير Excel وPDF (PDF بخط Cairo عشان العربي).

- lib/features/auth/domain/ (app_user.dart, auth_repository.dart) : نموذج المستخدم (role, trades, canAdd, canRemove, active) وواجهة الـ repository.

- lib/features/auth/data/firebase_auth_repository.dart : تسجيل الدخول (يجيب الإيميل من collection usernames)، إنشاء المدير الأول، "تذكرني" (LOCAL/SESSION persistence على الويب)، رسائل الخطأ بالعربي.

- lib/features/auth/data/demo_auth_repository.dart : وضع تجريبي من غير Firebase (--dart-define=DEMO=true) للمعاينة بس.

- lib/features/auth/presentation/ : login_page (دخول + تذكرني)، setup_admin_page (إنشاء المدير الأول)، auth_shell (كارت الشعار والتصميم A)، auth_providers.

- lib/features/inventory/domain/models.dart : Item, Movement (in/out/adjust), ItemImage.

- lib/features/inventory/data/inventory_repository.dart : القلب: watchItems/watchMovements (الفني بيتفلتر بمهنته)، applyMovement (Transaction: يعدل الكمية ويكتب الحركة)، saveItem، softDelete، ضغط الصور وتخزينها base64 في Firestore.

- lib/features/inventory/presentation/ : inventory_page (شبكة/قائمة، بحث، فلاتر)، item_detail_page (تفاصيل + نموذج سحب/إضافة + سجل الصنف)، item_form_page (إضافة/تعديل + صور)، inventory_providers.

- lib/features/dashboard/presentation/dashboard_page.dart : أرقام اللوحة، تنبيهات النفاد، أكتر الأصناف سحبًا، رسم السحب الشهري.

- lib/features/movements/presentation/movements_page.dart : سجل الحركات مع فلاتر وتصدير Excel/PDF.

- lib/features/reports/presentation/reports_page.dart : تقارير حسب الفترة/المهنة/المشروع مع تصدير.

- lib/features/accounts/ : accounts_repository (إنشاء/تعديل/تعطيل فني، تغيير كلمة السر) وaccounts_page (للمدير فقط).

- firestore.rules : قواعد الأمان (تفصيلها في القسم 5).

- firestore.indexes.json : فهرس مركب: movements (trade تصاعدي + ts تنازلي) لاستعلام الفني.

- firebase.json : إعدادات النشر والـ emulators (auth 9099, firestore 8181). ملحوظة: فيه إشارة لـ storage.rules.

- rules_test/rules.test.js, package.json : 88 اختبار لقواعد Firestore على الـ emulator.

- test/auth_flow_test.dart, username_test.dart : اختبارات Flutter (5 اختبارات).

- web/ (index.html, manifest.json, favicon.png, icons/) : صفحة الويب، الأيقونات (من لوجو Fast Buildings).

- android/app/src/main/ (AndroidManifest.xml, res/mipmap-*) : اسم التطبيق وأيقونات Android.

- assets/fonts/Cairo.ttf, assets/images/logo.png : الخط العربي والشعار.

- README.md : الملف ده.

## 4) نموذج البيانات في Firestore

config/app                 {adminCreated:true,...}   (تتكتب مرة واحدة، تحدد إن المدير الأول اتعمل)
usernames/{name}           {uid, authEmail}          (بحث اسم المستخدم قبل الدخول)
users/{uid}                {name, username, role:'admin'|'technician', trades:[...], canAdd, canRemove, active}
items/{id}                 {name, trade, unit, qty:int, minQty:int, location, images:[ids], thumb, active, updatedAt, lastMovementId}
items/{id}/images/{imgId}  {data: base64}            (الصور هنا لأن Storage محتاج خطة Blaze)
movements/{id}             {itemId,itemName,trade,type:'in'|'out'|'adjust',qty,before,after,project,note,byUid,byName,ts}

المهن: electrical, plumbing, carpentry, painting, hvac, welding, tiling, general.

## 5) إعداد Firebase (المشروع الحقيقي: warehouse-contractor)

- Auth: Email/Password مفعّل. المستخدمين بيدخلوا باسم مستخدم بيتحول داخليًا لـ username@company.local.

- Firestore: القواعد الجديدة منشورة على المشروع (بتاريخ 1 ديسمبر 9:07 م بتوقيت السعودية)، والفهرس المركب اتعمل (كان في حالة Building وقت الإنشاء، اتأكد من اكتماله في الـ console).

- Storage: مش مستخدم (محتاج Blaze). لا تفعّل Blaze بدون قرار صريح من صاحب المشروع.

- المشروع كان فاضي (مفيش مستخدمين ولا بيانات) وقت آخر فحص، وشاشة "إنشاء المدير الأول" متاحة.

- Android غير مسجل في Firebase (ملف firebase_options.dart فيه placeholder لـ android). التسجيل يتم بـ flutterfire configure.

- ملاحظة أمنية مهمة: إنشاء المدير الأول محمي بالقاعدة (مرة واحدة فقط، لما config/app مش موجود)، لكن أي حد تقنيًا يقدر يعمل حساب Auth قبلك ويحاول يسجل نفسه مديرًا. اعمل حساب المدير الأول فورًا بعد النشر، وبعدها القاعدة بتقفل. للتأكد: راجع التفاصيل في firestore.rules (config/app وusers وusernames).

- قيد معروف بدون Cloud Functions: الحذف بيمسح الملف الشخصي بس (الحساب بيتعطل)، وتغيير كلمة السر بينشئ حساب Auth جديد وينقل الملف. سجلات Auth القديمة تتمسح يدويًا من الـ console.

### ملخص القواعد (firestore.rules)

- أي حاجة غير مذكورة ممنوعة.

- admin: كل شيء، لكن تغيير الكمية لازم يتم مع حركة في نفس الكتابة (existsAfter/getAfter).

- technician: قراءة الأصناف والحركات لمهنته بس. تعديل الصنف مسموح في qty, updatedAt, lastMovementId فقط ومع حركة مطابقة، وcanAdd/canRemove بتحدد in/out.

- movements: create فقط، بحقول محددة، وحسابات before/after مضبوطة، ts == request.time، والمشروع إجباري عند السحب. لا update ولا delete.

- items: لا delete نهائيًا.

## 6) طريقة التشغيل

flutter pub get
flutter run -d chrome                       # على Firebase الحقيقي
flutter run -d chrome --dart-define=DEMO=true --dart-define=DEMO_FIRST_RUN=true   # معاينة من غير Firebase
# بالـ emulator المحلي:
firebase emulators:start --only auth,firestore
flutter run -d chrome --dart-define=USE_EMULATOR=true
# اختبارات:
flutter test
cd rules_test && npm i && npm test              # يشغل الـ emulator ويجري 88 اختبار
# نشر القواعد والفهرس بعد أي تعديل:
firebase deploy --only firestore:rules,firestore:indexes

أول تشغيل على المشروع الحقيقي: هتظهر شاشة "إنشاء المدير الأول". بعدها شاشة الدخول (فيها خيار "تذكرني" على الويب).

## 7) اللي اتجرب واللي لسه

اتجرب فعلاً:

- 88/88 اختبار لقواعد Firestore على الـ emulator (الأدوار، المهن، canAdd/canRemove، السجل غير القابل للتعديل، soft delete).

- 5/5 اختبارات Flutter. بناء الويب ناجح.

- على المشروع الحقيقي: المرحلة 1 (المدير الأول، الدخول، الخروج) اتجربت ثم اتمسحت بيانات الاختبار.

- على الـ emulator بمتصفح حقيقي وبيانات تجريبية: لقطات للوحة، المخزون، التفاصيل، النموذج، الحركات، التقارير، الحسابات، واجهة الفني، الوضع الغامق، الموبايل، وتسجيل الدخول مع "تذكرني" (متعلّم يفضل داخل في تاب جديد، مش متعلّم يرجع للدخول).

لسه ما اتجربش:

- سيناريو كامل على المشروع الحقيقي: إضافة صنف، سحب، إنشاء فني، دخول الفني، تصدير. (أتمتة الكتابة في حقول Flutter ما نجحتش، فيُجرَّب يدويًا.)

- فتح ملفات Excel وPDF المتولدة والتأكد من العربي فيها.

- Android على جهاز أو emulator (غير مسجل في Firebase، وAndroid بيحتفظ بالجلسة دايمًا بدون خيار تذكرني).

- نافذة "حفظ الباسورد" في كروم.

- اكتمال بناء الفهرس المركب في الـ console، وأداء الاستعلامات مع بيانات كتير.

## 8) أول خطواتك المقترحة

- شغّل flutter pub get وflutter analyze وflutter test وتأكد إنها نضيفة.

- شغّل على Chrome، اعمل المدير الأول، أضف صنف بسحب وإضافة، وجرّب تصدير Excel وPDF، وأي خطأ يتصلح.

- أنشئ فني (مهنة + صلاحيات) وادخل بيه وتأكد إنه بيشوف أصناف مهنته بس.

- لو في خطأ "failed-precondition / index" في الحركات، اتأكد من الفهرس.

- بعد كده: تسجيل Android في Firebase، ونشر الويب (Firebase Hosting على Spark متاح)، وقرار Blaze لو احتاج Storage أو Cloud Functions.
