# البنية السحابية لتطبيق عيار الذهب (Supabase Backend)

يحتوي هذا المجلد على كامل البنية الخلفية المحددة في وثيقة الـ SRS (الإصدار 1.0):

## 1. هيكل الملفات
- `migrations/20261203000001_initial_schema.sql`:
  - الجداول: `merchants`, `batches`, `customers`, `transactions`, `payment_splits`, `market_rates`, `otp_verifications`.
  - جميع الأوزان والمبالغ من نوع `NUMERIC` لمنع أخطاء التقريب العشري (SRS 10.2).
  - دوال وتريغرز تلقائية: إنشاء ملف التاجر عند التسجيل (`handle_new_user`) وإعادة حساب الوزن الإجمالي والعيار المتوسط الموزون وتكلفة الدفعة تلقائياً (`recalculate_batch_stats`).
  - عمود محسوب تلقائياً `base_22k_mru` في `market_rates` بناءً على `xau_usd` و `usd_to_mru`.
- `migrations/20261203000002_rls_and_storage.sql`:
  - تفعيل Row-Level Security (RLS) على كافة الجداول لعزل بيانات كل تاجر (`auth.uid() = merchant_id`) مع التحقق من ملكية الدفعات والعملاء والمعاملات المرتبطة.
  - إنشاء حاوية تخزين خاصة `receipts` (بحد أقصى 5MB للملف) مع سياسات عزل بالمجلد `<auth.uid()>/...`.
- `migrations/20261203000003_cron_schedule.sql`:
  - جدولة `pg_cron` كل 5 دقائق لتحديث أسعار الذهب والصرف (FR-IN-01)، وتنظيف رموز الـ OTP المنتهية كل ساعة.
- `functions/`:
  - `fetch-market-rates`: جلب `XAU/USD` من GoldAPI.io و `USD/MRU` من ExchangeRate-API وحفظها في `market_rates`.
  - `send-otp`: توليد رمز OTP من 6 أرقام بصلاحية 3 دقائق مع Rate Limiting وإرساله عبر Brevo (Email أو SMS).
  - `verify-otp`: التحقق من رمز OTP مع حد أقصى 3 محاولات ومقارنة آمنة زمنياً.
  - `send-debt-notice`: إرسال إشعار رصيد دين لعميل عبر Brevo بعد التحقق من JWT وملكية التاجر.

## 2. التشغيل المحلي (Local Development)
```bash
# 1. نسخ ملف المتغيرات البيئية وتعبئة المفاتيح
cp supabase/.env.example supabase/.env

# 2. تشغيل بيئة Supabase المحلية وتطبيق الـ Migrations
supabase start
supabase db reset

# 3. تشغيل دوال Edge Functions محلياً
supabase functions serve --env-file supabase/.env
```

## 3. النشر على Supabase Cloud (Production)
```bash
# ربط المشروع السحابي
supabase link --project-ref <YOUR_PROJECT_REF>

# رفع ملفات الترحيل (الجداول + RLS + Storage + Cron)
supabase db push

# ضبط المفاتيح السرية على السيرفر (تبقى مخفية تماماً عن تطبيق Flutter)
supabase secrets set \
  GOLDAPI_KEY="..." \
  EXCHANGERATE_API_KEY="..." \
  BREVO_API_KEY="..." \
  BREVO_SENDER_EMAIL="no-reply@ayargold.mr" \
  BREVO_SENDER_NAME="عيار الذهب - Ayar Gold" \
  BREVO_SMS_SENDER="AyarGold" \
  OTP_PEPPER="$(openssl rand -hex 32)" \
  CRON_SECRET="$(openssl rand -hex 32)"

# نشر دوال Edge Functions
supabase functions deploy fetch-market-rates
supabase functions deploy send-otp
supabase functions deploy verify-otp
supabase functions deploy send-debt-notice
```

### تفعيل الجدولة التلقائية في الإنتاج (Vault)
من SQL Editor داخل لوحة تحكم Supabase، نفّذ مرة واحدة:
```sql
SELECT vault.create_secret('https://<YOUR_PROJECT_REF>.supabase.co', 'project_url');
SELECT vault.create_secret('<SAME_CRON_SECRET_VALUE>', 'cron_secret');
```
