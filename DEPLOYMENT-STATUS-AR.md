# حالة Forma Studio

- استضافة Cloudflare Pages المجانية منشورة على https://forma-studio-iyad.pages.dev/
- مشروع Supabase موجود، وجداول المساحات وحدود الصور وحماية الوصول مهيأة.
- تم تعيين حساب المالك بعد تأكيده.
- عنوان العودة في Supabase يشير إلى رابط GitHub للتجربة إلى أن يتم اعتماد رابط Cloudflare الجديد.
- الدخول بالبريد مهيأ في الواجهة. Google وApple وMicrosoft يحتاجون إعداد بيانات التطبيقات لدى مزوديهم.
- الأداء الحقيقي غير مفعل. يلزم قبول حساب البائع وإعداد Paddle ونشر دوال الفوترة وإجراء اختبارات قبل البيع.

## تحديث الاستضافة

مشروع Cloudflare الحالي يستخدم الرفع المباشر. شغّل `node scripts/build-site.cjs` من جذر المستودع، ثم ارفع محتويات `dist` إلى نشر جديد للمشروع نفسه. لا ترفع أسرار Paddle أو Supabase أو كلمات السر. اتصال GitHub التلقائي يحتاج مشروع Pages مربوطاً بـGit منذ إنشائه وموافقة على صلاحية الوصول للمستودع.

## الانتقال من رابط التجربة

بعد الموافقة، اضبط Site URL وRedirect URLs في Supabase على `https://forma-studio-iyad.pages.dev/`. استخدم أصل الرابط `https://forma-studio-iyad.pages.dev` في إعداد `FORMA_SITE_ORIGIN` عند تجهيز Paddle، واضبط رابط الدفع الافتراضي على `https://forma-studio-iyad.pages.dev/checkout.html`.
