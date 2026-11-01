# فجوات توافق Production — 1 نوفمبر 2026

تحديث أمني لاحق: فجوة live-read اتقفلت محليًا في ef83a85d بملف أمامي جديد
20261101133717؛ 23/23 PostgreSQL و4/4 عقد Dashboard نجحوا. [التفاصيل](LIVE_BOOKINGS_ACTIVE_ACTOR_20261101.md).
الإصلاح مش مطبق مستضافًا؛ وصف P1 المفتوح أدناه تاريخي قبل الإصلاح المحلي.

تحديث متابعة الباك إند: [خطة التنفيذ الأمامية وشروط الاسترجاع](BACKEND_FORWARD_RELEASE_PLAN_20261101.md)
هي الأولوية الحالية بدل استئناف UI. فحص المصدر أكد 99 إضافة ونسختين مكررتين؛
الفحص الآلي لا يثبت تطبيقًا مستضافًا. اتحدد كمان نقص active-actor في مسار
owner داخل get_live_bookings_with_items النهائي؛ P1 مفتوح، مش إصلاح SQL منشور.

**النتيجة: Production مش مثبت إنه متوافق أو جاهز.** ده تقرير مقارنة مصدر
وأدلة محفوظة، مش إذن دخول أو تنفيذ تحديث. لا Production ولا Hosted Staging اتفتحوا.

## معنى التصنيف وحدود baseline

- **VERIFIED:** Git/ملف/بصمة/metadata مقروءة، أو نتيجة اختبار محددة بمصدرها.
  نجاح اختبار صناعي يثبت بيئته فقط، مش schema مستضاف.
- **REPORTED:** تأكيد المالك أو تقرير تاريخي عن بيئة مش متاحة للفحص الحالي.
- **INFERRED:** استنتاج واضح من المصدر/الاعتماديات، مش مشاهدة مباشرة.
- **UNKNOWN:** مفيش دليل حالي كافي؛ ما يتحولش افتراض لحقيقة.

| baseline | الدليل والتصنيف | اللي ما نعرفوش |
| --- | --- | --- |
| Mobile dev | VERIFIED remote 50cc1ce2829704a4fc96c4fb41709e029229f434؛ المحلي 4fcd4142 عند بداية المهمة مختلف توثيق فقط | ده مش إصدار Production مثبت |
| Mobile main | VERIFIED ref 34e0366ee1e7e5158e41db1ace715efc7b30c1e9، ancestor لـdev | المستخدمين مثبتين أنهي APK/نسخة؟ UNKNOWN؛ عدم الرفع لـPlay سابقًا REPORTED من المالك |
| Dashboard dev | VERIFIED local/remote 11d0c740341c6aad529e2b9ddb5da86be4f70d8e؛ CI SUCCESS | القبول المتصل مش مكتمل |
| Dashboard main | VERIFIED ref 7573b62b8dce7a556059dba09ab2d964b81562d2، ancestor لـdev | main مش دليل وحده إنه نفس الـbundle الحي |
| Vercel Preview | VERIFIED GitHub deployment 7465718043، Preview/success/production=false، SHA=11d0c740 | ما اتفتحش التطبيق؛ المصدر يقف قبل Supabase مع غياب الإعداد |
| Vercel Production | VERIFIED آخر record موسوم Production هو 6206651654، SHA fd46373158f41cef21b7e380045868c3b8afae59 بتاريخ 1 سبتمبر؛ flag=false وref=SHA | الـalias والـSHA الحي الحالي UNKNOWN؛ ما ننسبش main الحالي أو هذا السجل القديم للزوار بلا تحقق |
| ربط البيئات/المتغيرات | REPORTED بفحص المالك وصورة إعدادات: main Production، dev Preview، متغيرات المشروع الظاهرة Production-only | التقرير ما بيكشفش القيم أو يختبر backend مستضاف |
| قاعدة Production | REPORTED بتاريخ 31 أكتوبر: snapshot catalog match 3607/3607، ledger حتى 20261020133056، audit/refund storage غير موجودين | التعريفات/ledger/الأدوار الفعلية الحالية UNKNOWN؛ ممنوع إعادة الفحص دون إذن |

المراجع التاريخية: [الدمج](PRODUCTION_INTEGRATION_20261031.md)،
[الاسترداد/النسخ الاحتياطي](BACKUP_RECOVERY_INVENTORY_20261031.md)،
[التسليم الحالي](../ANTIGRAVITY_FINAL_CODEX_HANDOFF.md).
ما ننقلش زعم الـ11 migrations اليدوية في Staging كأنه متحقق منه، وما ننشئش
MIGRATION_LEDGER_RECONCILIATION.md أو ننفذ repair على أساسه.

## Backend والعقود: الفرق، الخطر والتحقق اللازم

| المجال | dev الحالي والدليل | baseline Production | الاعتماد/الخطر والتحقق المطلوب قبل الإطلاق |
| --- | --- | --- | --- |
| تاريخ migrations | VERIFIED: 99 ملف SQL مضاف في Git بين Mobile main وdev | UNKNOWN أيهم مطبق فعلًا؛ المصدر مختلف عن تاريخ DB | **مش 99 migration ناقصة ولا قائمة تطبيق.** قارن ledger والـeffective definitions بعد recovery/إذن؛ ممنوع replay شامل |
| تعارض أرقام الإصدارات | VERIFIED: 20260927000010 مشترك بين real_booking_holds/referral_claim_contract؛ 20261021120000 مشترك بين extension_approval_is_not_collection/live_session_read_contract | UNKNOWN تأثيرها على ledger الحالي | CLI replay غير مضمون؛ مراجعة version-to-definition وتاريخ النشر أولًا؛ لا إعادة تسمية أو repair لتاريخ مطبق بشكل أعمى |
| baseline المحلي | VERIFIED manifest: app-only checkpoint SHA f072564f9ad289e353ff86855c0c5f16981bf4d4151604e9787161b0664fd11d + 13 deltas | REPORTED schema-only 25 أكتوبر؛ مش data backup ولا managed Auth clone | ترتيب محلي ناجح فقط، مش خطة Production تنفيذية. Auth/Storage/roles/extensions/cron واختلاف managed versions محتاجين تحقق |
| atomic cash/discount | VERIFIED checkout_booking_cash_atomic(booking,shift,amount_minor,operation,discount_amount,discount_percentage,reason)؛ canonical receipt وrequest fingerprint | current effective body UNKNOWN؛ Dashboard main source VERIFIED يستخدم apply_booking_discount ثم complete_booking_payment | السيرفر لازم يملك التغيير كله ذريًا، NULL=authoritative remainder، cents صريحة للجزئي، amount/percentage متبادلين. اختبر السعر/خصم/collection failure/idempotency والورديات قبل العميل |
| deposit ومختلط | VERIFIED verify_booking_deposit_transfer(booking,shift,operation,evidence,funds_holder)، private.booking_money_movements، partial/mixed aggregates | UNKNOWN؛ REPORTED القديم يعامل بعض التحويلات كتحصيل كامل قبل اللعب | owner deposit policy، تحقق قبض حقيقي، lounge/platform custody وصلاحية verifier؛ لا اعتماد screenshot كقبض. اختبر deposit ثم cash remainder وإلغاء قبل اللعب |
| owner/manager permissions | VERIFIED migration 20261025151217، owner-controlled overrides، حماية DML وصلاحيات موظفين | REPORTED snapshot سابق سمح بطرق تجاوز؛ الحالة الحالية UNKNOWN | راجع grants وRLS وsecurity-definer search_path وكل من RPC/direct DML؛ active/revoked user وbranch scope، ثم حدّث controls/cache |
| audit والـrefund logger | VERIFIED forward 20261031111003 ينشئ storage/ACL ويصحح 3 callers إلى log_audit_event ذي 9 معاملات | REPORTED audit_events/event_catalog/refund requests غائبين في 31 أكتوبر؛ الحالة الحالية UNKNOWN | لا shim بسبعة معاملات. اختبر append-only audit وقراءته والactor/lounge. لا تتيح refund calls بين تطبيق الأساس وتصحيح المتصلين |
| refunds الفعلية | VERIFIED initiate_booking_refund، execute_booking_refund، get_booking_refund_summary؛ reversals سالبة مرتبطة بالأصل؛ قفل booking قبل request | UNKNOWN وجود العقود؛ نسخة العميل القديم لا توفر التنفيذ الجديد | policy snapshot/manual review، cash own open shift، evidence، عدم تجاوز المتحصّل، payout locks؛ الطلب/الإلغاء ليس رجوع فلوس. UI gate يفضل OFF حتى القبول |
| payouts/commissions/shifts | VERIFIED refund-aware payout migration، custody reconciliation، paid-payout immutability وcandidate locking | UNKNOWN التعريفات والتاريخ المالي | اختبر توزيع العمولة والجزئي/الكامل، refunds مقابل payout بالتزامن، shift close/revocation، وإعادة المحاولة. لا تعديل تاريخ تسويات مدفوعة أو استنتاج طريقة قبض تاريخية |
| booking/session | VERIFIED start/complete/Open Time snapshots، partial status، extension approval لا يساوي collection | UNKNOWN توقيت/تعريف كل RPC/trigger في Production | قائمة holds/quote/create/start/complete/extension/cancel/grants والoverloads. end/session completion ما يعلمش paid؛ الوقت من start/end الرسميين |
| legacy overloads | VERIFIED عميل Dashboard يرسل p_action_by إلى reject_manual_booking | UNKNOWN catalog overloads؛ تحذير تاريخي غير كافٍ لإثبات الحال | لازم تطابق named params/defaults/exposed PostgREST signatures؛ لا DROP/CREATE يخلق overload غامض |
| Storage | VERIFIED local guarded initializer: private payment-proofs، 5MiB، JPEG/PNG/WebP/PDF، customer path + pending/unpaid writes وauthorized reads | UNKNOWN buckets/policies/files الفعلية؛ سياسات SQL القديمة قد تتراكم | initializer محلي فقط ويشترط بيئة صناعية فارغة؛ **مش hosted migration**. لازم delta مراجع يحافظ على الملفات ويقفل public/cross-booking access، وفحص signed URLs/TTL |
| Edge/Auth | VERIFIED canonical source في Mobile؛ Dashboard copies legacy؛ Node 87 وDeno 7 التاريخية مستويات مختلفة | UNKNOWN النسخ المنشورة وJWT/settings/secrets/catalog | نشر واحد من المصدر canonical بعد الإذن؛ تطابق Auth profile/roles/RPCs، JWT/revocation، staff creation/failure recovery. مفيش service-role في Flutter |
| خدمات خارجية/native | VERIFIED local internal network وnotification suppression؛ Bridge/device control يفضل simulated | UNKNOWN إعدادات FCM/geocoding/devices الحية | لا تفعيل egress أو مفاتيح/أجهزة حقيقية كاختبار جانبي؛ gates منفصلة للنشر/الأجهزة |

### مجموعة الاعتماديات المحلية المراجعة — للتتبع فقط

tooling/dev-stack/manifest.json يثبت الترتيب المحلي:
20261011065428 → 20261016211005 → 20261021120000_extension_approval →
20261025000001 → 20261025101139 → 20261025151217 → 20261025170000 →
20261025225255 → 20261025225913 → 20261026100000 → 20261027150000 →
20261027180000 → 20261031111003.

بعضها قد يكون موجودًا في DB تاريخيًا رغم اختلاف main؛ **مش أمر نشر**.
الأسماء والبصمات والـ99 source-only additions والتعارضات في الدليل المنقح المصاحب.
الـrefund/payout/audit يجب يتراجعوا كـchange set كامل قبل فتح الاستدعاءات، مش
تفعيل حالة وسيطة مكسورة. اختبر recovery/preimages والعميل القديم قبل أي cutover.

## Mobile وDashboard

| المجال | الفرق المتحقق منه/الاستنتاج | مخاطر وتحقق باقي |
| --- | --- | --- |
| هوية Mobile | VERIFIED source applicationId=com.playspot.client؛ .local suffix اختياري للقبول المحلي فقط | نسخة .local ما تكونش منتج نهائي؛ لا store upload في الإذن الحالي |
| signed artifact | VERIFIED الملف HOLD موجود 80,985,102 bytes وSHA 3F5CB7A488D4B203C11FB640C9B9C9650DAB6687505C58D4C8CE5511EFE10151 | المصدر الموثق 0d5becf9، الإصدار 1.0.0+1 والتوقيع السابق REPORTED بأدلته؛ ما اتعملش توقيع/validate/install جديد هنا |
| release source drift | VERIFIED بين source الـAAB وdev: ملف runtime واحد local_acceptance.dart، وباقي lib/android/dependency trees المقارنة متطابقة | INFERRED إن opt-in المحلي المقفول لا يغير release behavior؛ ده مش تحقق binary حديث أو توافق backend. اختَر RC محدد وأعد artifact/signature/device checks قبل الإطلاق المصرح |
| مفاتيح التوقيع | REPORTED upload key وbackup محميين خارج Git، شهادة SHA256 موثقة في تقرير 31 أكتوبر | لم تُقرأ كلمات مرور/مفاتيح أو تُعدّل. off-device recovery وPlay App Signing gates منفصلة؛ ملف التوقيع مش database backup |
| customer contracts | VERIFIED Mobile يطلب quote/hold/create/receipt/timeline/session RPCs ويعرض partial/partially_paid/refunded/mixed | cached/deployed clients UNKNOWN. افحص signatures/response fields، ownership/receipt binding، الإلغاء لا يثبت refund؛ Timeline/audit له اعتماد backend |
| Dashboard checkout | VERIFIED main source split legacy collection مقابل dev atomic/deposit/refund workflows | اختبارات canonical بعد partial receipt ترفض legacy complete_booking_payment؛ لا تدّعي backward compatibility كاملة. لازم خطة للـcached tabs/min versions والتحول المتزامن |
| تشغيل Dashboard | VERIFIED dev empty String.fromEnvironment defaults وguard قبل Supabase.initialize؛ REPORTED Vercel command بلا dart-defines | البناء الأخضر/Preview ليس login acceptance. اختيار isolated Preview backend وpublic defines يحتاج مراجعة/إذن؛ لا fallback Production أو تغيير global build يضر Production |
| approved UI | VERIFIED المصدر يحافظ على equipment cards والوقت native، RTL/shared components؛ CI/widget أدلة مستقلة | الحقيقي من المتصفح BLOCKED بالـkernel error؛ اختبر التركيز/الحالات/التوقيت/التحصيل مع نفس السيرفر |

## اللي نقدر نثبته من غير دخول Production

اتثبتت refs/ancestry، فروق المصدر، التعارضات في أسماء migrations، تطابق
RPC payloads مع source contracts، تطابق config العميلين مع البيئة المحلية،
بصمة artifact المحفوظ، وصحة core stack وHTTP/CSP للنسخ المحلية.
CI السابق المحدد بالمصدر اتعاد استخدامه بدل إعادة full suites.

ما نقدرش نثبت الـeffective Production schema/functions/grants/RLS/ledger أو
محتوى Storage وEdge versions أو binary المستخدمين المثبت أو alias الحي الحالي.
ما حصلش browser/Android UI acceptance جديد، أو schema export جديد أو hosted read.

## ترتيب آمن مستقبلي — خطة فقط

1. **الآن:** اكمِل قائمة القبول [المحلية](LOCAL_UI_ACCEPTANCE_20261101.md) يدويًا أو
   بعد إصلاح computer-use. خلّي refund gate محلي مؤقت فقط. Edge الحالي متوقف
   ومحاولة تشغيله اتمنعت آليًا؛ لا تلتف على المنع.
2. **Recovery قبل Production:** لازم backup بيانات كاملة وحديثة، سلامة قابلة
   للقراءة، restore معزول ناجح وتغطية Auth/roles/DB وStorage objects منفصلة.
   الـschema-only/Git والـarchive المقطوع مش بديل. مفيش backup متحقق قابل للاسترجاع حاليًا.
3. بعد إذن مالك جديد ومحدد، اجمع read-only effective catalog/ledger/overloads/
   grants/RLS/Storage/Edge والعميل/Deployment SHA الحقيقي. الإذن الحالي لا يسمح بده.
4. طابقها مع RC مثبت. راجع الـ99 source additions والتعارضات؛ حدّد missing
   deltas فعلًا وpreimages/recovery، من غير migration repair أو replay أعمى.
5. جرّب المجموعة المطلوبة فقط على baseline مطابق، مع jobs/egress الخارجي مقفول.
   تشمل custody/atomic checkout/permissions/movements/policy/refund+payout+audit
   حسب الاعتماد الفعلي؛ لا تعطّل clients قديمة أو تفتح refund قبل اكتمال العقد.
6. أثبت deposit/mixed/discount/cancellation/refunds/shift/payout/concurrency وRLS،
   ثم رحلة الواجهتين الحقيقية، rollback/recovery وسيناريو cached legacy cashier.
7. حضّر تأثير دقيق/ترتيب backend ثم clients ثم gates ومراقبة reconciliation؛
   اطلب موافقة الإنتاج المحددة قبل أي تنفيذ. لا تغيّر main أو تنشر تلقائيًا.
8. بعد تحقق الباك إند والإذن: إصدار Dashboard عبر main/process الصحيح،
   Mobile signed RC بالهوية الأصلية، وفحص الأجهزة. Google Play له إذن مستقل.

بعد وجود movements جديدة، الرجوع لعميل legacy مش rollback مضمون: partial/mixed
والحمايات الجديدة ممكن تمنعه من التحصيل. لازم recovery/roll-forward يحافظ على
الحركات وpaid settlements؛ لا حذف لدفاتر append-only أو استنتاج طرق قبض تاريخية
علشان نسخة قديمة تشتغل. خطة minimum client/version/cached-tabs لازم تتختبر.

**Release blockers:** backup/recovery غير متحقق؛ current hosted inspection غير
مصرّح؛ effective schema/ledger مجهولين؛ قبول الواجهتين غير مكتمل؛ refund gate
مقفول؛ Production deployment/client baselines غير مثبتين بالكامل. مفيش ادعاء
جاهزية Production، ومفيش migration أو إصلاح ledger أو push/deploy اتنفّذ هنا.
