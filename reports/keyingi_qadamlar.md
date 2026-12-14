# Keyingi qadamlar (Demo 0.8 dan keyin, 2026-12-05)

> **Holat (2026-12-07).** Bajarilganlar `OYIN_REJASI.md` oxiridagi bo‘limlarda: optimizatsiya (54 → ~45 ms, llvmpipe), 100% qog‘oz interfeys, qo‘lyozma shrift, daftar menyu, yirtilgan parcha bildirishnomalar, sozlamalardagi qog‘oz tugmalar, slayderlar va UI masshtabi, ruchka ikonkalari (20 buyum, kill feed belgilari, jeton), CS uslubidagi do‘kon (o‘ngda 3D personaj, ikki bosqichli raqamli xarid). Hamma testlar o‘tadi.
>
> **Ochiq ishlar:**
> - Foydalanuvchi qarori kerak: "Zichlash" himoya strategiyasi, Markaz rejimini otishma hal qilishi (o‘rta yo‘lakka pana yoki qisqaroq raund), buklashni pullik qilish va boshqa eski takliflar (pastda).
> - ~~Yengil rejimdagi zinapoya qirralar~~: 2026-12-14 da F7 tugmasi bilan MSAA yoqish/o‘chirish qo‘shildi (`OYIN_REJASI.md`, "3-bosqich").
> - ~~Onlayn himoya~~: 2026-12-14 da server harakat, o‘q, otish tezligi va so‘rovlar sonini tekshiradi (`OYIN_REJASI.md`, "4-bosqich"). Qolganlar:
>   - devor orqasini ko‘rish (snapshotlarni ko‘rinish bo‘yicha kesish);
>   - aimbot;
>   - haqiqiy IP bo‘yicha ulanish chegarasi: nginx `limit_conn`, server o‘zgarishi, alohida rozilik kerak.
> - 6-bosqich (2026-12-14): `.exe` ikonkasi va versiyasi, `release.sh` versiya tekshiruvi, o‘chirish dasturidagi `.old`, saytdagi imzosiz o‘rnatish ko‘rsatmasi.
>   - Ochiq: foydalanuvchining Windows 11 dagi sinovi (`reports/windows_sinov.md`).
>   - Ochiq: raqamli imzo. Qaror: hozircha yo‘q, sertifikat pullik.
> - Do‘kon: personajni sichqoncha bilan aylantirish, qurolni ko‘zdan kechirish animatsiyasi.
> - Web versiya: shablonlarni o‘rnatish, shriftlarni o‘yinga qo‘shish, sinov (`OYIN_REJASI.md`, "Web versiya").
> - Foydalanuvchi playtesti haqiqiy GPU da hali o‘tkazilmagan. Bot tarmog‘i uchun tungi o‘qitish rejada.
> - Ikonka yoki atlas PNG o‘zgarsa, `godot --headless --path . --import` ni ishga tushirish shart (aks holda eski tekstura qoladi).


> **Demo 0.9 holati (2026-12-05):** quyidagi 1–4 takliflar bajarildi. Tafsilotlar `OYIN_REJASI.md` ning Demo 0.9 bo‘limida.
> - 1: ustun bonusi +1 jeton.
> - 2: markazda farqqa qarab ochko.
> - 3: yadro qaytmaydi, C4 kabi joyida qoladi. Botlar uni olishga boradi yoki pistirmada kutadi.
> - 4: bahs qoidasi o‘rniga muhr kaliti qo‘shildi: qo‘lda 8 s, kalit bilan 4 s, narxi 3 jeton. Avval 10 s va 5 s qilingan edi, balans uchun qisqartirildi.
>
> "Markazda utility" texnik masalasi ham yopildi.

Demo 0.8 tugadi: rejadagi hammasi bajarildi va testlar o'tyapti. Tafsilotlar `OYIN_REJASI.md` ning Demo 0.8 bo'limida va `reports/playtest_2026-12-05.md` da.

## Dizayn takliflari (foydalanuvchi qarori kutilmoqda)

Bular qayta playtestdagi Haiku agentlarning takliflari. Hali hech biri amalga oshirilmagan.

1. **Ustun egasiga bonus.** Ustunni ushlab turgan jamoa qo'shimcha token oladi yoki markazdagi ochkosi tezroq yig'iladi. Hozir ustun faqat panel kaliti, shuning uchun ahamiyati kam.
2. **Markazda bahs.** Zonada ikkala jamoa bo'lsa, ochko yig'ilishi to'xtaydi. Bir variant: ochko tezligi zonadagi odamlar farqiga bog'liq bo'ladi.
3. **Tushgan yadro qaytishi.** Tushgan yadro 15 s dan keyin bazaga qaytadi. Uning joyida taymer va doira ko'rinadi.
4. **Muhrlash bahsli bo'lsin.** Ikki variant:
   - muhrlash uchun ikki himoyachi kerak bo'ladi;
   - yaqinda tirik hujumchi bo'lsa muhrlash to'xtaydi.

Boshqa g'oyalar:
- buklashni pullik qilish (token yoki utility evaziga);
- ustun egallangandan keyin raqib N soniya buklay olmaydigan oyna;
- markaz yo'lini kalitlaydigan uchinchi ustun.

## Demo 0.9 dan keyin ochiq masalalar (2026-12-05)

- **Foydalanuvchi playtesti kutilmoqda.** Demo 0.9 ning 4 bosqichi ham bajarildi va hamma testlar o‘tyapti. Hali foydalanuvchi fikri olinmagan. Playtestdan oldin o‘yinni qayta ishga tushirish kerak.
- **Suv yadrosi balansi (asosiy muammo).** Bot o‘yinlarida hujum ~65% raund yutyapti. Hamma o‘lchovlar `bot_arena --matches=10 --mode=core --level=2` bilan, har biri ~105 raund:

  | Holat | Hujum yutgani |
  |---|---|
  | Demo 0.8 | 59% (119 raund) |
  | Demo 0.9, muhrlash 10 s / 5 s | 66% (71/107) |
  | Muhrlash 8 s / 4 s, har himoyachi bot kalit oladi | 65% (69/106) |
  | + Demo 0.8 tarqalishi (`--legacy=spread`) | 65% (66/102) |
  | + Demo 0.8 tutuni (`--legacy=smoke`) | 69% (73/106) |
  | Qo‘riqlashsiz (`--legacy=guard`) | 64% (72/113) |
  | Granata itarmaydi (`--legacy=push`) | 55% (61/110) |
  | Ikkalasi ham yo‘q (`--legacy=guard,push`) | 58% (57/99) |
  | **Itarish 9 → 4 (`GRENADE_ACTOR_PUSH`), 20 match** | **58% (134/231)** |

  Demak muhrlash vaqti, harakatdagi tarqalish va hajmli tutun asosiy sabab emas. Bundan oldingi 55% natija atigi 44 raunddan olingan edi, uni tasodif deb hisoblash kerak.
- **Natija (2026-12-05).** Tushgan yadroni qo‘riqlash sabab emas: u o‘chirilganda ham hujum 64% yutdi. Granata itarishi o‘chirilganda hujum 55% ga tushdi, ya’ni Demo 0.8 darajasiga (59%) qaytdi. Demak asosiy sabab granata itarishi edi. Bu natija keyingi 20 matchlik o‘lchov bilan tasdiqlandi.
- **Tuzatildi.** Foydalanuvchi itarishni kuchsizlantirishni tanladi. Endi granata odamni 4 kuch bilan itaradi (`GRENADE_ACTOR_PUSH`), qutilarni esa avvalgidek 9 bilan (`GRENADE_PUSH`). 20 match (231 raund) davomida hujum 58% yutdi, bu Demo 0.8 darajasi (59%). Qolgan farqni asosan xaritalar yaratadi. `bot_arena --offset=N` uzun seriyani parallel qismlarga bo‘lib o‘tkazish imkonini beradi.
- **Mustaqil tuzatishlar (2026-12-05, playtestsiz).**
  - **Buklash xatolari (2026-12-14 yangilandi).** Asosiy sabab ko‘prik qiyaligi ostidagi yo‘l nuqtasi, yiqilgan bot buyrug‘i va uzoq topshiriqlar edi (`OYIN_REJASI.md`, "2-bosqich"). Timeout 7–15% dan 1.1% ga tushdi. Eski yozuv: Hammasi `timeout` edi: buklashga ketayotgan botni INVESTIGATE, TRADE va SEEK harakatlari yo‘ldan olib ketardi. Endi bunday bot faqat o‘sha tomonga qaraydi (`bot_brain.plan_action`). Xatolar 23/57 dan 7/149 ga tushdi. `bot_arena` hisobotida endi `fold_fail_reasons` bor.
  - **Tushgan yadro olinmasdi.** Yadroga eng yaqin yo‘l nuqtasi undan 2 m uzoqda bo‘lishi mumkin, olish masofasi esa 1.3 m. Natijada bot yadro yonida turib qolardi (masalan, o‘yinchi bazada yiqilganda). Endi bot oxirgi metrlarni yadroning o‘ziga yuradi (`actor.core_pickup_goal`). Buni `core_mode_smoke` tekshiradi.
  - **`bot_smoke` beqarorligi.** Seriya 6 raund o‘rniga 10 raund o‘ynaladi, chunki 6 raundda ba’zan bitta ham o‘rnatish bo‘lmasdi. Seed bilan ham o‘yin determinik emas (fizika va vaqt), shuning uchun seed qo‘shilmadi.
  - **Interfeys** (`tools/ui_tour.gd` skrinshotlari bilan topildi):
    - do‘kon kartasidagi uzun tavsif so‘z o‘rtasida kesilardi, endi "…" bilan tugaydi;
    - yuqori paneldagi L1/L3 yozuvlari holat qatoriga tegardi, endi ular doira ichida;
    - o‘lgan o‘yinchiga o‘z HP si ("000") va slotlari ko‘rinib turardi, endi kuzatish paytida ular yashiriladi;
    - kuzatish kamerasi endi o‘ng yelka ortida turadi va devorga kirmaydi, panel esa pastga tushdi;
    - maqsad belgisi crosshair ustiga tushganda xiralashadi va masofa yozuvi yashiriladi.
  - **Tuzatishlardan keyingi `bot_arena`** (daraja 2):

    | Rejim | Raundlar | Natija | O‘rtacha raund | Buklash (xato) |
    |---|---|---|---|---|
    | Suv yadrosi, 21 match | 227 | hujum 131 (58%) | 54.6 s | 149 (7) |
    | Markaz, 10 match | 81 | Yalpiz 38 / Marjon 42, 1 durrang | 34.9 s | 64 (0) |

  - **Qolganlar.**
    - 7 ta buklash xatosining 6 tasi `timeout`, bittasi raqib nazoratidagi panel.
  - **Yadro tasodifiy hujumchiga beriladi** (foydalanuvchi qarori). Oldin hujumda yadro har doim o‘yinchiga berilardi. Endi u hujumchi jamoaning tasodifiy a’zosiga, o‘yinchiga ham, botga ham beriladi. Jamoadoshlar panelda yadro kimdaligini ko‘radi ("YADRO: SKOTCH"), himoyachilar esa faqat "YADRO HUJUMCHIDA" yozuvini ko‘radi.
- **`--legacy` kaliti.** `game.legacy` lug‘ati faqat bot_arena tajribalari uchun: `spread` va `smoke` 0.9 fizikasini 0.8 ga qaytaradi, `guard` tushgan yadroni qo‘riqlashni, `push` granata itarishini o‘chiradi. Oddiy o‘yinga ta’sir qilmaydi.

## Neyron tarmoqlar (2026-12-05)

- **Strategiya tarmog‘i** (`data/bot_weights.json`, jamoa raund strategiyasini tanlaydi).
  - Yangi parallel o‘qitish (`tools/train_parallel.py`) bilan 25 daqiqa, 5 avlod o‘qitildi.
  - O‘qitishda ishlatilmagan 24 xaritada natija: yangi tarmoq 45.5%, eski tarmoq 45.1% (±4%). Yaxshilanish yo‘q, shuning uchun eski og‘irliklar qoldi.
  - Strategiya tanlovi raund natijasiga kam ta’sir qiladi.
- **Harakat tarmog‘i** (1-bosqich: "botlar tarmoq bilan o‘ylaydi").
  - `scripts/action_net.gd` jangdagi qarorni tanlaydi. Harakatlar: follow, engage, retreat, reload, trade, investigate, throw, seek.
  - Kirish: 17 ta belgi (HP, o‘q, dushman ko‘rinadimi va masofa, xotira, o‘lim yoki ovoz, jamoadoshlar, ma’lum dushmanlar, ehtiyotkorlik, tomon, qolgan vaqt) va hozirgi harakat.
  - Vaziyatga to‘g‘ri kelmaydigan harakatlar yopiladi. O‘rnatish va muhrlash qattiq qoida bo‘lib qoladi.
  - Nishon olish, yo‘l topish va qiyinlik profillari qo‘lda qoladi.
  - **Taqlid:** `bot_arena --record` bilan 106 ming qaror yig‘ildi. `tools/train_actions.py` aniqligi 99.75% (o‘qitishda ishlatilmagan qarorlarda). O‘yinda qoidalar bilan bir xil o‘ynaydi: 61% va 59% ± 6%.
  - **Self-play:** 25 daqiqa, 6 avlod. O‘qitishda ishlatilmagan 24 xaritada: o‘qitilgan tarmoq 46.2%, taqlid qilgan 48.6% (±4%). Yaxshilanish yo‘q.
  - `data/action_weights.json` da taqlid qilgan tarmoq saqlandi. O‘yin uni hali yuklamaydi, faqat `bot_arena --action=...` ishlatadi.
- **Nega o‘sish yo‘q.** Har nomzod atigi ~24 raund o‘ynaydi, natijaning statistik xatosi ~±0.2 raund. Og‘irliklarning kichik o‘zgarishi beradigan farq esa bundan ancha kichik. Signalni ko‘rish uchun har nomzodga 100+ raund kerak.
- **Keyingi qadam.** Tungi o‘qitish, masalan 8 soat:
  ```
  python3 tools/train_parallel.py --target=action --start=data/action_weights.json --sigma=0.05 --minutes=480 --per-generation=16 --out=/abs/dir
  ```
  Bunda har nomzod bir avlodda 16 match (~96 raund) o‘ynaydi va bitta avlod ~20 daqiqa oladi. Undan keyin o‘qitishda ishlatilmagan xaritalarda solishtirish:
  ```
  python3 tools/train_parallel.py --target=action --validate=... --against=data/action_weights.json --matches=24
  ```
  O‘qitilgan tarmoq aniq yaxshi chiqsa, o‘yinda yoqiladi.

## Ochiq texnik masalalar (Demo 0.8 dan)

- **Markaz tempi** (2026-12-12). Wipe ulushi 89% edi. Markaz rejimiga raundiga bitta qayta tug‘ilish (10 s) qo‘shilgach, u 27% ga tushdi (`OYIN_REJASI.md`, "Markaz rejimi tempi"). Keyin standart 60 s / 26 ochko bo‘ldi va "sekin markaz" qoidasi qo‘shildi (`LONELY_RATE` 0.25). Natija: wipe 7%, o‘rtacha raund 59 s, raqibsiz yutish ~10. Ochiq savol: raundlarning ~80% i vaqt tugaganda hal bo‘ladi, buni haqiqiy o‘yinda his qilib ko‘rish kerak.
- ~~**Markazda utility.**~~ Demo 0.9 da yopildi: botlar endi markazda ham utility otadi (51 ta).
- **Suv yadrosi balansi.** Hujum 59% raund yutyapti (119 raund, daraja 2). Yadro 64 marta o'rnatildi, 15 marta yorildi, 16 marta muhrlandi.
- ~~**Buklash xatolari.**~~ 2026-12-05 da tuzatildi (yuqoriga qarang).
- **Yerdagi qurollar.** Bir katakda 5–9 ta qurol to'planib qoladi. Limit qo'yish yoki ularni yo'qotib yuborish ko'rib chiqilishi mumkin.
- **Qayta playtest.** Ko'prik xatosi tuzatilgandan keyin agentlar bilan qayta playtest o'tkazilmadi. Ustunlar va buklash faqat `bot_arena` da tekshirildi.

## Playtest qanday o'tkaziladi (eslatma)

1. **Harness'ni ishga tushirish:**
   ```
   godot --headless --path . --fixed-fps 60 --script res://tools/llm_arena.gd -- --mode=<capture|core> --seed=N --rounds=4 --step=6 --half=2 --dir=/abs/dir --timeout=600
   ```
   Panel va ko'prikli seed'lar: 63107 (3 yo'lak, 2 ta panel, 2 ta ko'prik), 91337 (2 yo'lak, 2 ta ko'prik).
2. **Agentlarni yuborish.** Har bir agent `tools/llm_turn.sh <dir> <team:slot> '<json>'` orqali o'ynaydi. Prompt shabloni oldingi sessiyada scratchpad'da edi va endi yo'q. Uni `reports/playtest_2026-12-05.md` dagi "Sharoit" bo'limiga qarab qayta yozish kerak.
