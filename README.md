# Forma Studio

لإعداد الاشتراك الشهري ومساحة الصور، اتبع [دليل تفعيل الأداء](BILLING-AR.md) بعد إعداد Supabase.

المعرض العام للقراءة فقط. بعد إعداد Supabase، يستطيع كل مستخدم تسجيل الدخول إلى مساحة خاصة مستقلة وتغيير الواجهة والألوان وإضافة الصور. يستطيع مالك الموقع وحده نشر نسخة من مساحته إلى المعرض العام.

## تفعيل الحسابات

تسجيل الدخول والتخزين السحابي يحتاجان مشروع Supabase خاصاً بك. ملفات الموقع وقاعدة البيانات جاهزة للإعداد، لكن الحسابات لا تعمل قبل إكمال الخطوات التالية.

1. أنشئ مشروعاً في [Supabase](https://supabase.com/dashboard). من **SQL Editor** شغّل محتوى `supabase-setup.sql` بحساب إدارة المشروع.
2. في **Authentication → URL Configuration** ضع عنوان الموقع `https://iyad-codes.github.io/color-lab/` في **Site URL** وأضفه إلى **Redirect URLs**.
3. فعّل Google وApple وAzure (Microsoft) في **Authentication → Providers**. أنشئ تطبيق OAuth لدى كل مزود وضع عنوان Supabase الظاهر في لوحة الإعداد كعنوان إعادة التوجيه. أدخل أسرار المزودين في لوحة Supabase فقط.
4. ضع **Project URL** و**Publishable key** من إعدادات المشروع في `site-config.js`، ثم ارفع الملف إلى فرع `forma-portfolio`. المفتاح القابل للنشر مخصص للمتصفح. لا تضع مفتاح `secret` أو `service_role` أو أسرار OAuth في GitHub.
5. سجّل الدخول بحسابك. من **Authentication → Users** انسخ UUID الخاص بحسابك. في **SQL Editor** نفّذ الأمر التالي بعد استبدال UUID بالقيمة الصحيحة.

   ```sql
   insert into forma_private.site_owner (id, user_id)
   values (true, 'YOUR-OWNER-UUID')
   on conflict (id) do update set user_id = excluded.user_id;
   ```

6. افتح **مساحتي** مجدداً. يمكنك نسخ المعرض العام إلى مساحتك أو تعديلها ثم اختيار **نشر نسخة للزوار**. النشر يجعل الصور والأوصاف والألوان الموجودة في النسخة المنشورة عامة.

## الحماية

قواعد PostgreSQL في `supabase-setup.sql` تسمح للمستخدم بقراءة وتعديل صف مساحته وحده. لا يستطيع الزائر أو مستخدم آخر قراءة المساحة الخاصة عبر واجهة البيانات. النشر يتحقق من UUID المالك داخل قاعدة البيانات. يحتفظ مدير مشروع Supabase بصلاحيات إدارة قاعدة البيانات.

لا تضع معلومات خاصة في النسخة العامة. اختبر بحسابين مختلفين قبل الاعتماد على الموقع لحفظ أعمال مهمة. يحتاج تسجيل الدخول الفعلي إلى إعداد المزودين وإكمال اختبار OAuth على المشروع.

## إعداد المزودين

- [Google](https://supabase.com/docs/guides/auth/social-sign-in/auth-google)
- [Apple](https://supabase.com/docs/guides/auth/social-sign-in/auth-apple) يحتاج إعداد Apple للخدمات الخاصة بالويب، وقد يلزم تجديد سر Apple دورياً.
- [Microsoft](https://supabase.com/docs/guides/auth/social-sign-in/auth-azure)
- [قواعد الوصول إلى البيانات](https://supabase.com/docs/guides/database/postgres/row-level-security)

## حقوق الصورة

[Water ripples by Olena Goldman on Pexels](https://www.pexels.com/photo/photo-of-water-ripples-933701/) · [Pexels license](https://www.pexels.com/license/).

Supabase JavaScript SDK is distributed under the MIT license in `SUPABASE-LICENSE.txt`.
