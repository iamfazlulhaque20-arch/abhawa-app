# আবহাওয়া (ABHAWA)

**আবহাওয়া (ABHAWA)** একটি সম্পূর্ণ বাংলা ভাষার নেটিভ Flutter (Android) আবহাওয়া, বায়ুমান (AQI), রাডার, ভূমিকম্প, নামাজের সময়সূচি, ক্বিবলা কম্পাস এবং স্বয়ংক্রিয় এসএমএস ও ব্যাকগ্রাউন্ড দুর্যোগ সতর্কতা অ্যাপ।

## প্রধান বৈশিষ্ট্যসমূহ

1. **সম্পূর্ণ বাংলাদেশের লোকেশন (৮ বিভাগ, ৬৪ জেলা, ৪৯৭ উপজেলা):**
   - `assets/data/bd_locations.json` ফাইলে বাংলাদেশের সকল জেলা ও উপজেলার বাংলা/ইংরেজি নাম ও স্থানাঙ্ক সংযুক্ত।
   - OpenStreetMap Nominatim API-এর মাধ্যমে GPS রিভার্স জিওকোডিং এবং অনলাইন এলাকা/ইউনিয়ন সার্চ।
   - `shared_preferences`-এ ব্যবহারকারীর নির্বাচিত লোকেশন স্থায়ীভাবে সংরক্ষণ ও অফলাইন ক্যাশিং।

2. **৪টি মূল ট্যাব:**
   - **লাইভ ওয়েদার:** Open-Meteo Forecast ও Air Quality API, ২৪ ঘণ্টার পূর্বাভাস, ৭ দিনের পূর্বাভাস, সূর্যোদয়/সূর্যাস্ত এবং ঘূর্ণিঝড়/বজ্রপাত/তাপপ্রবাহ/শৈত্যপ্রবাহের স্বয়ংক্রিয় সতর্কতা ব্যানার।
   - **ম্যাপ ও রাডার:** `flutter_map` (OpenStreetMap), জুম-অ্যাডাপ্টিভ ৬৪ জেলা পিন, RainViewer লাইভ বৃষ্টি রাডার অ্যানিমেশন, এবং USGS ভূমিকম্প মার্কার।
   - **নামাজ ও ক্বিবলা:** Aladhan API (হানাফি/করাচি), ৫ ওয়াক্ত + সেহরি/ইফতার, লাইভ কাউন্টডাউন, অফলাইন লোকাল এলার্ম ও ক্বিবলা কম্পাস।
   - **এলার্ট রেজিস্ট্রেশন:** Supabase RPC (`upsert_subscriber`, `unsubscribe_by_phone`)-এর মাধ্যমে নিরাপদ এসএমএস এলার্ট সাবস্ক্রিপশন।

3. **ব্যাকগ্রাউন্ড পুশ/লোকাল নোটিফিকেশন:**
   - `workmanager` + `flutter_local_notifications` ব্যবহার করে প্রতি ৩০ মিনিট পর পর স্বয়ংক্রিয়ভাবে বৃষ্টি, বজ্রপাত, তাপমাত্রা, ভূমিকম্প ও ঘূর্ণিঝড় যাচাই।

## সেটআপ নির্দেশিকা

### ১. Supabase ডাটাবেস সেটআপ
1. [Supabase](https://supabase.com)-এ একটি নতুন প্রজেক্ট তৈরি করুন।
2. SQL Editor-এ গিয়ে `supabase_schema.sql` ফাইলটি রান করুন।
3. Project Settings -> API থেকে `SUPABASE_URL`, `SUPABASE_ANON_KEY`, এবং `SUPABASE_SERVICE_KEY` সংগ্রহ করুন।

### ২. SMSGate সেটআপ (Python Backend-এর জন্য)
1. একটি Android ফোনে `SMSGate` (`capcom6/android-sms-gateway`) অ্যাপ ইনস্টল করে Cloud Server মোডে লগইন করুন।
2. সেখান থেকে `SMS_GATEWAY_USER` এবং `SMS_GATEWAY_PASSWORD` সংগ্রহ করুন।

### ৩. GitHub Secrets যোগ করা
আপনার GitHub রিপোজিটরির **Settings -> Secrets and variables -> Actions**-এ নিচের ৫টি Secret যোগ করুন:
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_KEY`
- `SMS_GATEWAY_URL` (ঐচ্ছিক, ডিফল্ট: `https://api.sms-gate.app/3rdparty/v1/message`)
- `SMS_GATEWAY_USER`
- `SMS_GATEWAY_PASSWORD`

### ৪. APK বিল্ড ও এসএমএস এলার্ট চালানো
- `main` ব্রাঞ্চে পুশ করলে `.github/workflows/build_apk.yml` স্বয়ংক্রিয়ভাবে রিলিজ APK বিল্ড করে Artifact হিসেবে আপলোড করবে।
- `.github/workflows/run_alerts.yml` প্রতিদিন সকাল ৭টা ও সন্ধ্যা ৭টায় (BDT) আবহাওয়া এলার্ট এবং প্রতি ১৫ মিনিটে ভূমিকম্প/ঘূর্ণিঝড় এলার্ট পাঠাবে।
