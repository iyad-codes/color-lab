# نشر Forma على Cloudflare Pages

المستودع يبقى على GitHub. استضافة التطبيق التجاري تكون على خدمة تسمح بهذا الاستخدام. GitHub Pages غير مناسب لاستضافة خدمة SaaS تجارية. لا تفعّل الأداء قبل اختبار الحسابات والاشتراك.

## إعداد الاستضافة

1. افتح [Cloudflare](https://dash.cloudflare.com/) وأنشئ حساباً إن لم يكن لديك حساب. راجع شروط الخدمة قبل الموافقة.
2. من **Workers & Pages** أنشئ مشروع Pages واختر **Import an existing Git repository**. اربط مستودع `iyad-codes/color-lab` فقط.
3. اجعل Production branch هو `forma-portfolio`، وBuild command هو `node scripts/build-site.cjs`، وBuild output directory هو `dist`. اترك Root directory فارغاً.
4. انشر واحفظ رابط `pages.dev` الذي يظهر لك. لا يلزم شراء نطاق للتجربة. الملف الناتج لا يتضمن ملفات إعداد الخادم أو وثائقه.

## ربط الخدمات

1. في Supabase اضبط Site URL وRedirect URLs على رابط Cloudflare الجديد، وفعّل موفري الدخول المطلوبين. نفّذ ملفي SQL حسب `BILLING-AR.md`.
2. اضبط عنوان Supabase والمفتاح القابل للنشر في `site-config.js`. بعد النشر التلقائي أعد اختبار تسجيل الدخول بصفحة Cloudflare.
3. في Paddle غيّر Default payment link إلى رابط Cloudflare مع `/checkout.html`، واضبط `FORMA_SITE_ORIGIN` في Supabase على أصل الرابط الجديد، دون شرطة مائلة في النهاية. راجع بقية خطوات `BILLING-AR.md` واختبر في sandbox أولاً.
4. لا تطفئ رابط GitHub Pages القديم قبل التأكد من عمل الرابط الجديد. يمكن الاحتفاظ بالمستودع على GitHub لإدارة الكود.

## التكلفة

يمكن بدء التجربة بالخطط المجانية المتاحة. راقب حدود Cloudflare وSupabase، خصوصاً مساحة قاعدة البيانات. الصور في هذه النسخة تحفظ في قاعدة بيانات Supabase، وحد 100 MiB لكل حساب لا يعني أن الخطة المجانية تكفي لكل الحسابات. ترقية Supabase إلى Pro تبدأ من 25 دولاراً شهرياً وقد توجد رسوم استخدام إضافية. Paddle يقتطع رسوم المعاملات عند تفعيل البيع. راجع الأسعار والشروط قبل اختيار خطة مدفوعة.

- [إعداد Pages مع GitHub](https://developers.cloudflare.com/pages/configuration/git-integration/github-integration/)
- [أسعار Supabase](https://supabase.com/pricing)
- [شروط GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)
