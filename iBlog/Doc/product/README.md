# iBlog — mahsulot hujjati

> Holat: qoralama v0.1 · 2026-10-06 · Egasi: [Product owner]
> Kim uchun: product, dizayn, backend/frontend, marketing jamoasi.
> Raqamlar (maqsadlar) taxminiy. Birinchi 4 hafta ma’lumotidan keyin qayta ko‘rib chiqiladi.

## 1. Maqsad

**Muammo.** O‘zbek tilidagi sifatli, uzun matnlar (texnik, kasbiy, shaxsiy tajriba) Telegram kanallarida tarqalib ketadi. U yerda ularni qidirib bo‘lmaydi, Google’da indekslanmaydi, muallif o‘z auditoriyasiga egalik qilmaydi va o‘qishga qulay sharoit yo‘q. Medium va Substack o‘zbek auditoriyasiga moslashtirilmagan: interfeys tili yo‘q, to‘lov usullari ishlamaydi, ma’lumotlar O‘zbekistondan tashqarida saqlanadi.

**Yechim.** iBlog — o‘zbek, rus va ingliz tillarida uzun matn yozish va o‘qish platformasi. Toza muharrir, chiroyli o‘qish rejimi, obuna va email xabarnomalar, qidiruv tizimlarida yaxshi ko‘rinish (SEO), Telegram’da ulashilganda chiroyli link preview.

**Vizyon (3 yil).** O‘zbekistonda “uzun o‘qish” deganda birinchi esga keladigan joy. Mualliflar shu yerda o‘z auditoriyasini quradi va keyinchalik daromad oladi.

**Biz nima EMASmiz:** ijtimoiy tarmoq (qisqa postlar, lenta uchun kurash) emasmiz va yangiliklar agregatori ham emasmiz.

## 2. Personalar

| Persona | Kim | Asosiy ehtiyoj | Hozir nima qiladi | Bizdan nima kerak |
|---|---|---|---|---|
| **Aziza — mutaxassis-muallif** | 27 yosh, Toshkentdagi DevOps/IT mutaxassisi, Telegram kanalida 1–3 ming obunachi | Tajribasini chuqur yozish, nom chiqarish, ish takliflari olish | Telegram post (4096 belgi limiti), ba’zan Medium (inglizcha) | Kod bloki va rasmli muharrir, Google’da topilish, obunachilarga email |
| **Jasur — o‘quvchi-o‘rganuvchi** | 21 yosh, talaba yoki junior dasturchi, asosan telefondan o‘qiydi | O‘z tilida sifatli o‘quv materiali | Telegram, YouTube, ruscha Habr | Tez ochiladigan mobil sahifa, o‘qish rejimi, saqlab qo‘yish, tavsiyalar |
| **Dilnoza — tahririyat / jamoa** | Kichik media, IT kompaniya yoki o‘quv markazi | Jamoa blogi, brend nomidan nashr | Tilda/WordPress sayti, ko‘p qo‘l mehnati | Publication (bir nechta muallif), moderatsiya, statistika |
| **Admin / moderator** | Platforma jamoasi | Spam va qonunbuzar kontentni tez tozalash | — | Shikoyatlar navbati, ban, audit log, analitika paneli |

**Asosiy persona — Aziza.** Muallif kelmasa, o‘quvchi ham kelmaydi. MVP qarorlari avvalo muallif tajribasi bo‘yicha qabul qilinadi.

## 3. MVP doirasi

### Kiritilgan (v1.0 ishga tushirish)

| Soha | Funksiya | Holat |
|---|---|---|
| Hisob | Ro‘yxatdan o‘tish, email tasdiqlash, parol tiklash, 2FA, sessiyalar, hisobni o‘chirish | ✅ tayyor |
| Spamga qarshi | Rate limit, honeypot, Cloudflare Turnstile CAPTCHA | ✅ tayyor (prod’da Turnstile kalitlarini qo‘yish kerak) |
| Yozish | Markdown muharrir, muqova rasmi, teglar, qoralama, rejalashtirish, tahrir tarixi | ✅ tayyor |
| O‘qish | Lenta (For you / Following / Latest), maqola sahifasi, o‘qish sozlamalari, mavzular (theme) | ✅ tayyor |
| Ijtimoiy | Clap, izoh, highlight, bookmark, ro‘yxatlar, obuna, bildirishnomalar | ✅ tayyor |
| Til | Interfeys: o‘zbek / rus / ingliz | 🟡 qisman: navigatsiya, kirish, footer, huquqiy sahifalar tarjima qilingan; boshqa sahifalar hali inglizcha |
| Huquqiy | Maxfiylik siyosati, Foydalanish shartlari, cookie roziligi | 🟡 namuna matn, yurist ko‘rigi kerak |
| SEO | Sitemap, RSS, robots.txt, bot’lar uchun server-side meta (OG, JSON-LD), canonical | ✅ tayyor |
| Analitika | DAU/WAU/MAU, o‘qish vaqti, ro‘yxatdan o‘tish voronkasi, D1/D7/D30 retention | ✅ tayyor (admin panel → Dashboard) |
| Moderatsiya | Shikoyat, ban, admin panel, audit | ✅ tayyor |

### Kiritilmagan (keyinroq)

- Mobil ilova (React Native / Flutter hozir skelet holatida). MVP’da mobil web ishlatiladi.
- Pullik obuna, paywall, donat.
- Google / Telegram orqali kirish (OAuth).
- Push bildirishnomalar.
- Microservice arxitekturasi. Monolit yetarli.

## 4. Muvaffaqiyat metrikalari

**North Star:** *haftalik “sifatli o‘qishlar” soni*, ya’ni maqolada ≥ 30 soniya faol o‘qish (`read_time` hodisasi). Bu ko‘rsatkich muallif uchun ham (o‘qilyapman), o‘quvchi uchun ham (foyda oldim) qiymatni aks ettiradi.

| Metrika | Qayerdan | 3 oylik maqsad |
|---|---|---|
| WAU | Admin → Dashboard → Product analytics | 2 000 |
| DAU/MAU (stickiness) | Dashboard | ≥ 15% |
| O‘rtacha o‘qish vaqti | Dashboard | ≥ 90 s |
| Voronka: tashrif → ro‘yxatdan o‘tish | Dashboard | ≥ 2% |
| Voronka: ro‘yxatdan o‘tgan → birinchi hikoya | Dashboard | ≥ 15% |
| Yangi foydalanuvchi D7 retention | Dashboard | ≥ 20% |
| Haftalik faol mualliflar (≥ 1 nashr) | SQL / keyin dashboard | 50 |
| Spam ulushi (shikoyat qilingan / jami post) | Admin → Reports | < 2% |

**Cheklov.** Anonim tashriflar faqat cookie’ga rozi bo‘lganlar bo‘yicha hisoblanadi, shuning uchun DAU va voronkaning tepasi kam ko‘rsatiladi. Ro‘yxatdan o‘tish va nashr serverda hisoblanadi, ular to‘liq.

## 5. Roadmap

| Davr | Maqsad | Ishlar |
|---|---|---|
| **0-bosqich: ishga tushirishga tayyorlik** (2 hafta) | Xavfsiz, qonuniy launch | Prod compose (secret’lar, yopiq portlar, TLS), real SMTP, backup, Turnstile kalitlari, yurist ko‘rigi, shaxsiy ma’lumotlar bazasini davlat reyestrida ro‘yxatdan o‘tkazish, serverlarni O‘zbekistonda joylash, qolgan sahifalarni tarjima qilish |
| **1-bosqich: yopiq beta** (4 hafta) | 30–50 muallif, birinchi kontent | Mualliflarni qo‘lda taklif qilish (IT jamoalar), haftalik intervyu, analitika ko‘rib chiqish, onboarding (qiziqishlarni tanlash, kimga obuna bo‘lish) |
| **2-bosqich: ochiq launch** (Q1) | O‘sish | Telegram’dan import, Telegram/Google login, “haftaning eng yaxshilari” email digest, mualliflar uchun kengaytirilgan statistika |
| **3-bosqich: daromad** (Q2) | Mualliflar daromadi | Pullik obuna (Payme/Click), donat, paywall; publication’lar uchun brending |
| **4-bosqich: mobil** (Q3) | Retention | Mobil ilova (o‘qish + push), oflayn o‘qish |

## 6. Ishga tushirish oldidan nazorat ro‘yxati

- [ ] Yurist Maxfiylik siyosati va Foydalanish shartlarini ko‘rib chiqdi, `[...]` joylar to‘ldirildi (`Frontend/Client/react/src/app/pages/legal/content.ts`)
- [ ] Shaxsiy ma’lumotlar bazasi davlat reyestrida ro‘yxatdan o‘tkazildi, serverlar O‘zbekistonda joylashgan
- [ ] `TURNSTILE_SITE_KEY` / `TURNSTILE_SECRET` prod’da o‘rnatildi
- [ ] Real SMTP (`SMTP_ADDR`, `MAIL_FROM`), SPF/DKIM/DMARC sozlandi
- [ ] `SITE_URL` haqiqiy domen, TLS bor, `TRUST_PROXY` to‘g‘ri sozlangan
- [ ] Google Search Console va Yandex Webmaster’ga sitemap yuborildi
- [ ] Telegram’da maqola havolasini ulashib, preview tekshirildi
- [ ] Backup va tiklash sinab ko‘rildi
- [ ] Qolgan sahifalar uz/ru tiliga tarjima qilindi

## 7. Ochiq savollar

1. Huquqiy shakl: kim operator (MChJ / YaTT)? Bunga to‘lov tizimlariga ulanish bog‘liq.
2. Standart interfeys tili: hozir brauzer tiliga qarab tanlanadi, aniqlanmasa o‘zbekcha. To‘g‘rimi?
3. Moderatsiya siyosati: kim moderator va javob berish SLA’si qancha (masalan, shikoyatga 24 soat)?
4. Kontent tili: o‘zbek lotin va kirill yozuvini ajratamizmi?
