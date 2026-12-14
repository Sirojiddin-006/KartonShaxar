# Karton shahardagi 5v5 FPS o‘yini

Karton va qog‘ozdan qurilgan shaharda ikki besh kishilik jamoa o‘ynaydi. Har o‘yin uchun shahar qayta yig‘iladi. Birinchi maqsad — turli xaritalarda ham yo‘l topish, jamoa bilan harakatlanish va raqib bilan uchrashish qiziq bo‘ladimi, shuni o‘ynab ko‘rish.

## Mahalliy demo

Godot’da `project.godot` faylini oching va F5 bilan loyihani ishga tushiring. Demoda siz va to‘rtta bot beshta raqib botga qarshi markazni egallaysiz. Sariq karton panel yonida E bosilsa, panel bukilib yo‘l ochadi yoki tiklanib pana bo‘ladi. Panelni ko‘tarish uchun joy bo‘sh bo‘lishi kerak. N boshqa seed bilan arenani qayta yig‘adi.

Demo 0.2 uchta ko‘cha sxemasini yig‘adi. Seed sxemani va bino balandliklarini tanlaydi. F5 bilan o‘yin ishga tushganda joriy sxema nomi menyuda ko‘rinadi.

## Demo 0.2

Chorraha, Ilon yo‘l va Hovlilarda markazga eltuvchi ko‘chalar turlicha ulanadi. Har bir jamoa tomonda bitta buklama panel bor. Panelni tushirsangiz qisqa yo‘l ochiladi, tiklasangiz shu yo‘l yopilib pana hosil bo‘ladi. Panelning ikkala holatida ham markazga aylanma yo‘llar qoladi. Botlar panel holati o‘zgarganda marshrutni qayta hisoblaydi.

Uchala sxemada ham bir xil seed bir xil ko‘cha tartibini tiklashi, ikkala jamoa markazga yetib borishi va panel ochilganda botlar marshrutni qayta hisoblashi tekshirildi. Karton qirralari va buklama chizig‘i bor panel Blender’da yasalgan. Manba `assets/source/fold_panel.blend` faylida, Godot ishlatadigan model `assets/fold_panel.glb` faylida.

## Demo 0.3 ustaxonasi

Baza hududida **B** bilan ustaxonani ochasiz. Har raund boshida 13 jeton va bepul Oddiy impuls pistoleti beriladi. Ustaxonada **6–9** bilan toifalar, **1–5** bilan toifadagi jihozlar tanlanadi. Yangi raund budjetni va jihozlarni tiklaydi.

## Demo 0.4 ko‘prik va taktik xarita

Qanotdagi rampaga chiqing va **E** bilan karton panelni tushiring. Panel ikki baland yo‘lak orasiga ko‘prik bo‘lib tushadi. Tik turganda u pana vazifasini bajaradi. Ko‘prik ustida o‘yinchi turganda pol olib tashlanmaydi. Har jamoadan bittadan bot ko‘prik ochiq bo‘lsa, undan aylanma hujum uchun foydalanadi.

**M** jonli taktik xaritani ko‘rsatadi yoki yashiradi. Unda baza, markaz, buklama panellar, ko‘prik holati va jamoadoshlar ko‘rinadi. **X** bilan uchta sxemadan birini tanlang. **R** xaritalar menyusida, pauzada yoki raund oxirida joriy seed bilan yangi raund boshlaydi.

## Demo 0.5 harakat va otish

**Ctrl** yoki **C** ni ushlab, engashib yuring. Xaritalarda engashib o‘tiladigan past yo‘laklar bor. Ular taktik xaritada och ko‘k nuqta bilan belgilangan. Yo‘lak ichi past bo‘lsa, tugmani qo‘yib yuborganingizda ham qahramon tashqariga chiqquncha engashib qoladi.

Bazada **B**, keyin **8** va **1** bilan 5 jetonga Karton karabin oling. Avtomatik otishda tepki yig‘iladi. Engashish va o‘ng tugmani bosib nishonga olish tepkini ham, o‘qning tarqalishini ham kamaytiradi. Karabin 20 o‘qlik magazin va 60 ta zaxira o‘q bilan beriladi. Raund davomida **R** qayta o‘qlaydi.

## Demo 0.6 qisqa raundlar va qurollar

Mahalliy 5v5 o‘yini beshta raund yutgan jamoa bilan tugaydi. Raund 70 soniya davom etadi. Markazdan 30 ochko yig‘ish bilan raund oldinroq tugaydi. Qarshi jamoani to‘liq safdan chiqarish raundni darhol tugatmaydi: tirik qolganlarga ko‘pi bilan 12 soniya beriladi va ular markaz ochkosida o‘zib ketishi kerak (Demo 0.10 dan). Vaqt tugaganda markaz ochkolari, hisob teng bo‘lsa tirik qolganlar soni g‘olibni belgilaydi. Ikkalasi ham teng bo‘lsa durang. O‘yinchi raund davomida safdan chiqsa, jamoadoshlarini kuzatadi. **Enter** keyingi raundni ayni xaritada boshlaydi.

Ustaxonada beshta pistolet, beshta SMG va shotgun hamda beshta rifle va sniper bor. Yangi xarid shu turdagi oldingi qurolni almashtiradi. Raundda **1** katta qurolni, **2** pistoletni, **3** pichoqni tanlaydi. **Q** ikki o‘qotar qurolni almashtiradi yoki pichoqdan oxirgi o‘qotar qurolga qaytaradi. **R** zaxiradan magazinga o‘q o‘tkazadi. Shotgun bir urinishda bir nechta impuls chiqaradi. Sniperlarda nishonga olganda tasvir yaqinlashadi.

Uloqtiriladigan jihozlardan granata yaqin atrofdagi raqiblarga zarar yetkazadi. Smoke o‘yinchi va botlarning ko‘rish yo‘lini to‘sadi. Flash unga qarab turganlarni qisqa muddatga chalg‘itadi. Har turdan raundiga bittadan xarid qilish mumkin. **4** bilan olingan jihozlar orasidan tanlang va otish tugmasi bilan uloqtiring. Uloqtirgach, oxirgi o‘qotar qurol avtomatik qaytadi.

Taktik xarita o‘yinchi tomonga qarab buriladi. Chapga yoki o‘ngga yurish unda ham o‘sha tomonga siljish bo‘lib ko‘rinadi.

**F2** Easy, Normal, Hard va Extreme darajalarini almashtiradi. Yuqori darajalarda botlar tezroq sezadi va javob beradi, aniqroq otadi hamda yaralansa pana izlaydi. Botlar ko‘rish yo‘nalishi, ko‘rinadigan raqib, oxirgi ko‘rgan joyi va mavjud yo‘llar orqali qaror qiladi. Shu yengil tizimning natijasini keyinchalik kichik neyron model bilan solishtirish mumkin.

**F1** yoki pauza menyusidagi **Sozlamalar** oynasidan asosiy va qo‘shimcha tugmalarni belgilash mumkin. Q tugmasini saqlab qolish uchun **Qurol almashtirish** amalining qo‘shimcha tugmasiga sichqonchaning yon tugmasini bosing. **Grafika** bo‘limida 3D aniqlik, qirralarni silliqlash, soya, karton teksturasi, tuman, FPS chegarasi, VSync va ekran rejimi sozlanadi. Sozlamalar avtomatik saqlanadi. **F3** Yengil va To‘liq profilni almashtiradi. Yengil profil standart. Unda real vaqt soyalari o‘chiq, 3D tasvir pasaytirilgan aniqlikda chiziladi, interfeys esa o‘z aniqligida qoladi. Statik geometriya mayda hududlar bo‘yicha guruhlangan va Godot kamera tashqarisidagi hududlarni chizmaydi. To‘liq profil devor orqasidagi obyektlar uchun qo‘shimcha yashirish hisobini ham yoqadi. Yengil profilda sahna kichikligi uchun bu hisobni o‘chirish sinovda RAM sarfini kamaytirdi.

960×540 o‘lchamdagi bir xil kamera sinovida, Mesa llvmpipe dasturiy rendereri bilan, Yengil profil o‘rtacha kadr vaqtini 99 ms dan 30 ms gacha tushirdi. Chizish chaqiruvlarining medianasi 1 315 dan 194 taga, o‘yin jarayonining maksimal RAM sarfi 365 MiB dan 332 MiB gacha kamaydi. Bu natijalar ushbu test mashinasiniki. 2–3 GB operativ xotirali noutbuk alohida qurilmada sinovdan o‘tkaziladi.

## Demo 0.7 suv qurollari, katta shahar va "Suv yadrosi"

**Suv tomchilari.** Qurollar endi impuls emas, suv tomchisi otadi. Tomchi uchadi, pastga egiladi va masofa uzaygan sari kuchsizlanadi. Har qurolning **bosimi**, **tezligi**, **kuchi** va tomchi o‘lchami bor. Ular ustaxona kartochkasida ko‘rinadi. Bosim tomchining teshib o‘tish zaxirasi: tomchi qog‘oz raqibni teshib, orqadagi ikkinchi raqibga ham tegishi mumkin. Buklama panellar, ko‘prik va karton qutilar kabi oddiy to‘siqlarni bosimi yetsa teshadi, yetmasa shu yerda sachraydi. Bino devorlari hech qachon teshilmaydi. Pistolet panelda to‘xtaydi, sniper esa panelni ham, ikki raqibni ham teshadi. Kuch tekkan raqibni biroz turtib yuboradi. Qatlam R-30, Sarhad R-24, Nishon L-10 va Ufq L-5 qurollarida optik nishon bor. O‘ng tugma bilan nishonga olinganda ekranda doira va retikl paydo bo‘ladi.

**Uloqtirish.** Granata, smoke, flash yoki sachratgichni tanlab, chap tugmani **bosib turing**. Ekranda uchish yo‘li va tushish nuqtasi ko‘rinadi, tugma qo‘yib yuborilganda jihoz yuqoridan kuchli otiladi. O‘ng tugmani bosib tursangiz, jihoz pastdan yengil tashlanadi. Ikkalasini birga bossangiz, o‘rtacha kuch bilan otiladi.

**Rangli sachratgich.** Decoy endi faqat ovoz chiqarmaydi. U 6 soniya davomida tasodifiy qurol ovozi bilan atrofga rangli tomchilar sochadi. Tomchilar devorda, polda va raqibda rangli dog‘ qoldiradi, lekin zarar bermaydi. Botlar bu ovozni haqiqiy otishma deb eshitadi.

**Katta shahar.** Xarita 90×126 m, 6 metrli kataklardan iborat. Seed 2 yoki 3 ta alohida yo‘lakni tasodifiy egri yo‘l bilan chizadi. Yo‘laklar seedga qarab turli joylarda tor ko‘cha, buklama panelli darvoza, engashib o‘tiladigan tunnel yoki ko‘prik bilan ulanadi. Ko‘chalarda teshiladigan karton qutilar turadi. Generator har bazadan maqsadgacha kamida ikki mustaqil yo‘l borligini, ikki jamoaning yo‘li teng uzunlikda ekanini va spawn nuqtalari bir-birini ko‘rmasligini tekshiradi. Shartlar bajarilmasa, boshqa urinish qilinadi. 1000 seed sinovida barcha xaritalar yaroqli va bir-biridan farqli chiqdi. Taktik xarita o‘yinchi atrofini ko‘rsatadi.

**"Suv yadrosi" rejimi.** Menyuda **F4** bilan Markaz va Suv yadrosi rejimlari almashtiriladi. Suv yadrosida hujumchilardan biri yadroni olib yuradi. U safdan chiqsa yadro yerga tushadi va hujumchilardan biri uni olishi mumkin. Himoyachilarning A va B saytlaridan birida **E** ni 3 soniya bosib tursangiz, yadro o‘rnatiladi. O‘rnatilgan yadro 40 soniya davomida oqadi. Oqayotgan suv atrofdagi karton to‘siqlarni namlab, ularni osonroq teshiladigan qiladi. Vaqtning yarmi qolganda yaqindagi buklama panellar cho‘kadi. Taymer tugasa, yadro yoriladi va hujumchilar yutadi. Himoyachilar yadroni **E** ni 7 soniya bosib turib muhrlaydi. Muhrlash boshida yadro ustiga karton qopqoq yopiladi. Bu taymerga bir marta 8 soniya qo‘shadi. O‘rnatilgan yadroning signali vaqt kamaygan sari tezlashadi. Raund 1:45 davom etadi. 6 raunddan keyin tomonlar almashadi, 7 raund yutgan jamoa g‘olib bo‘ladi. Jetonlar raunddan raundga o‘tadi: g‘alaba uchun 9, mag‘lubiyat uchun 6 jeton qo‘shiladi, eng ko‘pi 30 ta. Ikkinchi yarim yana 13 jetondan boshlanadi.

**Botlar.** Bot AI uch qatlamdan iborat:
- **Jamoa sardori** raund boshida strategiya tanlaydi. Hujumda u tez kirish, bo‘linib kirish, sekin nazorat yoki soxta hujumni tanlaydi. Himoyada esa 2-1-2, bir saytni zichlash, oldinga razvedka yoki chuqur himoyani tanlaydi. Sardor botlarga rol (entry, support, lurker, anchor, rotator), yo‘lak, kutish vaqti va smoke/flash rejasini beradi. Jetonlarga qarab har bir botga qurol va jihoz sotib oladi. Raund davomida u vaziyatga moslashadi: raqib boshqa saytda ko‘rinsa erta kiradi, himoyada rotatsiya qiladi, yadro o‘rnatilganda retake qiladi.
- **Sezgi** qatlami ko‘rish va eshitish ma'lumotini yig‘adi. Botlar otishma, yurish va yugurish qadamlari, panel buklanishi, decoy va yadro signalini eshitadi. Ko‘rilgan raqib joyi jamoaga 0.6 soniya kechikish bilan xabar qilinadi. Jamoadosh qayerda safdan chiqqani ham eslab qolinadi. Engashib yoki nishonga olib yursangiz, qadamingiz eshitilmaydi.
- **Har bir bot** harakatlarini ball bilan baholaydi: jang, chekinish, pana ortida qayta o‘qlash, jamoadoshni qasos olish (trade), ovozni tekshirish, jihoz uloqtirish va oxirgi ko‘rgan joyni qidirish. Botlar ham o‘yinchi ko‘radigan traektoriya hisobi bilan uloqtiradi. Nishon xatosi har otishda tasodifiy emas: raqib birinchi ko‘ringanda katta bo‘ladi va kuzatgan sari kamayadi. Botlar burilish tezligi bilan cheklangan. Kuchli botlar otishdan oldin to‘xtaydi va otishlar orasida yonga siljiydi. Avtomatik quroldan uzoqqa qisqa seriyalar bilan otadi.
- **Kichik neyron tarmoq** (16 → 20 → 4) sardorning strategiya ballariga qo‘shimcha qo‘shadi. Tarmoq og‘irliklari `data/bot_weights.json` faylida. Bu fayl bo‘lmasa, botlar faqat qoidalar bilan o‘ynaydi. Tarmoq `tools/train_bots.gd` bilan o‘z-o‘ziga qarshi o‘ynab (CEM usulida) o‘qitiladi. `tools/bot_arena.gd` tarmoqli va tarmoqsiz jamoalarni bir-biriga qarshi o‘ynatadi.

**Ovozlar.** Barcha ovozlar o‘yin boshlanganda protsedural yaratiladi. Ular orasida qurol turiga qarab suv otilishi, sachrash, karton teshilishi, nasosli qayta o‘qlash, qadamlar, panel, jihozlar, yadro signali hamda g‘alaba va mag‘lubiyat ovozlari bor. Boshqalarning otishi va qadami masofa hamda yo‘nalish bilan eshitiladi.

**Qurol modellari** Blender’da `tools/blender/build_weapons.py` generatori bilan qayta yasalgan. Har bir modelda suv rezervuari, nasos, manometr va nasadka bor. Manbalar `assets/source/weapons/` papkasida, GLB fayllar `assets/weapons/` papkasida.

## Demo 0.8 xaritadagi ustunlik, qurol tashlash va yangi do‘kon

Bu versiya 2026-12-05 dagi playtest natijalariga tayanadi (`reports/playtest_2026-12-05.md`). Unda Haiku agentlar ikkala rejimni bir-biriga qarshi o‘ynadi va 11 raundda bitta ham panel yoki ko‘prik buklanmadi.

**Yo‘lak ustunlari.** Har bir yon yo‘lakning o‘rta qatorida oltin halqali ustun turadi. 3 yo‘lakli xaritada ustunlar L1 va L3 da bo‘ladi, chunki o‘rta yo‘lak markazga chiqadi. 2 yo‘lakli xaritada ustun ikkala yo‘lakda bo‘ladi. Ustunlar har doim simmetrik juft bo‘lib turadi. Halqa ichida 3 soniya yolg‘iz turgan jamoa ustunni egallaydi va bayroq uning rangiga kiradi. Halqada ikkala jamoa bo‘lsa, egallash to‘xtaydi. Ustun raqib uni qaytarib olguncha yoki raund tugaguncha shu jamoada qoladi. Ikkala rejimda ham ishlaydi.

**Panel kaliti.** Har bir buklama panel va ko‘prik eng yaqin ustunga bog‘langan. Ustunni raqib egallagan bo‘lsa, siz uning panel va ko‘priklarini buklay olmaysiz. Ekranda "Qulf · L1 ustuni raqibda" yozuvi chiqadi. Neytral yoki o‘zingizniki bo‘lgan ustunning panellarini istalgan jamoa buklay oladi. Yadro oqib panellarni cho‘ktirishi qulfga bog‘liq emas. Yuqori paneldagi taymer yonida ustunlar ko‘rinadi: rangi egasini, yoyi egallash jarayonini bildiradi. Taktik xaritada ham ustunlar egasining rangida ko‘rinadi.

**Botlar va xaritadagi ustunlik.** Har jamoada bitta bot (lurker yoki oxirgi bot) raund boshida eng yaqin ustunni oladi. Raqib ustunni egallasa, lurker yoki rotator uni qaytarib olishga boradi. Har 3 soniyada jamoa sardori har bir panel va ko‘prikni baholaydi:
- Ochish jamoadoshlarning hozirgi yo‘lini jami 12 m dan ko‘proq qisqartirsa, eng yaqin yordamchi bot borib ochadi.
- Ochiq panel raqibga yo‘l qisqartirib bersa, uni yopadi.

Yo‘llar botlarning hozirgi joyidan o‘lchanadi, chunki baza har bir yo‘lakka chiqadi va panellar faqat jamoa tarqalgandan keyin ahamiyat kasb etadi.

**Markaz tempi.** `bot_arena` o‘lchovida o‘rtacha raund 34 s chiqdi, playtestda esa 20 ochko 23–31 s da yig‘ilardi. Shuning uchun raund maqsadi 30 ochkoga, raund vaqti 70 soniyaga oshirildi.

**Bot tuzatishlari.**
- **Yopiq ko‘prik.** Sayt katagi ko‘prik katagi ustidan chizilgan xaritalarda yo‘l grafi yopiq ko‘prik ostidan o‘tishga ruxsat berardi va botlar ko‘prik devoriga tirab qotib qolardi. Endi ko‘prik va panel o‘tishlari katak turidan qat'i nazar to‘siladi.
- **Ushlab turish.** "Ushlab tur" buyrug‘idagi bot endi joyidan 10 m dan uzoqqa qidirish yoki qasos olish uchun ketmaydi.
- **O‘lgan raqib.** Safdan chiqqan raqib jamoaning "ma'lum raqiblar" ro‘yxatidan darhol o‘chadi. Avval u 9 soniya qolardi.
- **Uloqtirish masofasi.** Granata va smoke real fizikada taxminan 13.5 m ga, sachratgich 12 m ga yetadi. Botlar endi undan uzoqqa otishga urinmaydi va nishonga yaqinlashguncha kutadi.
- **Guruh bo‘lib kirish.** Entry va support botlar tor joyga kirishdan oldin oxirgi oraliq nuqtada ikki jamoadoshni ko‘pi bilan 5 soniya kutadi.
- **Markazda moslashish.** Markazni raqib ushlab tursa va bizdan hech kim zonada bo‘lmasa, kutish rejasi bekor qilinadi va jamoa markazga chiqadi.
- **Ko‘prik va yo‘l qayta hisobi.** Ko‘prik holati o‘zgarmagan bo‘lsa, botlar endi yo‘lni behuda qayta hisoblamaydi.

**Qurolni ko‘zdan kechirish, tashlash va olish.**
- **F** qurolni yonboshlatib ko‘rsatadi. Otish, qayta o‘qlash yoki almashtirish buni to‘xtatadi.
- **G** qo‘ldagi qurolni oldinga otib tashlaydi. Pichoqni va bepul pistoletni tashlab bo‘lmaydi.
- **E** yerdagi qurolni oladi. Shu slotdagi eski qurol yerga tushadi. Qurol o‘z magazini va zaxirasi bilan birga yotadi.

Safdan chiqqan o‘yinchi va botlarning asosiy quroli yerga tushadi. Katta quroli yo‘q bot yaqindagi qurolni olib ketadi. Yerdagi qurollar har raund boshida tozalanadi. E tugmasining tartibi: yadro, keyin qurol, keyin panel.

**Bitta oynali do‘kon.** **B** do‘koni endi CS uslubida bitta oyna. To‘rt ustun (pistoletlar, SMG va shotgun, rifle va sniper, uloqtiriladigan) va 19 buyumning hammasi birdaniga ko‘rinadi. Sichqoncha kartochka ustiga borganda pastda to‘liq statistika chiqadi. 6–9 tugmalari ustunni, 1–5 tugmalari buyumni tanlaydi.

**Suv yadrosi qoidalari** CS2 uslubida tasdiqlandi:
- Yadro o‘rnatilmasdan oldin wipe qilgan jamoa yutadi.
- O‘rnatilgandan keyin hujumchilarning hammasi safdan chiqsa ham raund davom etadi. Himoyachilar yadroni muhrlashi kerak, aks holda u yoriladi va hujumchilar yutadi.
- O‘rnatilgan yadro taymer tugaganda ham raundni davom ettiradi.

Muhrlash paytida "1.5 s ushlang → qopqoq +8 s (bir marta), 7 s → muhr" maslahati chiqadi. Yerga tushgan yadro yonida esa "Yadroni olish uchun ustidan yuring" yozuvi ko‘rinadi.

**Playtest vositalari.** `tools/llm_arena.gd` tashqi agentlarga (masalan LLM subagentlarga) tanlangan botlarni yuqori darajadagi buyruqlar bilan boshqarishga imkon beradi. Yurish, nishon olish va otish bot kodida qoladi. O‘yin har N soniyada pauza qiladi. Agentlar `tools/llm_turn.sh` orqali matnli vaziyatni o‘qiydi va JSON buyruq beradi. Hodisalar `events.jsonl` ga yoziladi. `tools/bot_arena.gd` endi panel buklash, ustun egallash va tomonlar bo‘yicha g‘alabalarni ham hisoblaydi.

## Demo 0.9 interfeys, bahsli markaz, tovush va fizika

Bu versiya to‘rt bosqichda qilindi. Demo versiyalar uchun mexanika va UX naqshlari CS2 dan olindi, lekin ko‘rinish, nomlar va tovushlar o‘zimizniki. MVP da interfeys butunlay yangilanadi, shuning uchun ma'lumot `game.gd` da, chizish esa `hud.gd` va `hud_panels.gd` da turadi.

**1. Statistika va interfeys.**
- **Bosh menyu:** O‘ynash, Rejim, Xarita tanlash, Botlar, Grafika, Sozlamalar, Chiqish. Sichqoncha yoki W/S va Enter bilan ishlaydi. Yonida boshqaruv kartasi turadi.
- **Pauza (Esc):** Davom etish, Sozlamalar, Xarita tanlash, Yangi xarita, Bosh menyuga, Chiqish. Yonida hisob jadvali ko‘rinadi.
- **Tab hisob jadvali:** har o‘yinchi uchun o‘ldirish, o‘lim, yordam, zarar, MVP va jeton. Raqib jetonlari yashirin.
- **Yordam:** raqibga kamida 40 zarar bergan, lekin uni boshqa jamoadosh yiqitgan o‘yinchi yordam oladi.
- **Kill feed** o‘ng yuqorida turadi: kim, qaysi qurol bilan, kimni yiqitgani, boshga tekkani va yordamchi.
- **Raund yakuni:** g‘olib, g‘alaba sababi, raund MVP si, keyingi raund jetonlari va seriya. MVP g‘olib jamoaning eng ko‘p o‘ldirgan o‘yinchisi. Teng bo‘lsa eng ko‘p zarar bergani olinadi. Suv yadrosida yadroni o‘rnatgan yoki muhrlagan o‘yinchi MVP bo‘ladi.
- **Kuzatish:** o‘lgandan keyin kamera jamoadoshning ortidan kuzatadi. Sichqoncha 1 yoki Space bilan keyingisiga o‘tiladi. Pastda uning ismi, HP si va quroli chiqadi.
- **Zarar yo‘nalishi** crosshair atrofida qizil yoy bilan ko‘rsatiladi.
- **Hit marker:** tanaga tekkanda krem, boshga sariq, yiqitganda marjon rangda va kattaroq.
- **Sozlamalar → Nishon:** chiziq uzunligi, oralig‘i, qalinligi, rangi, markaz nuqtasi, hoshiya va dinamik yoki statik rejim.
- Botlarning o‘z ismlari bor, o‘yinchi "Siz" deb ko‘rsatiladi.

**2. Qoidalar va botlar.**
- **Markazda bahs.** Zonada odami ko‘p jamoa ochko oladi. Tezlik: `(1 + 0.36·(n−1)) · (n−m)/n` (2026-12-06 dan 0.2). Masalan, 3 ga 1 da ochko raqibsiz 3 kishining 2/3 tezligida yig‘iladi. Teng bo‘lsa hech kim ochko olmaydi. Yuqori panelda "BAHS 3:1" yoziladi.
- **Ustun bonusi.** Raund oxirida ushlab turilgan har ustun uchun jamoaning har a'zosi keyingi raundda +1 jeton oladi. Raund yakuni ekranida "ustun bonusi +N" ko‘rinadi.
- **Tushgan yadro.** Yadro tushgan joyida qoladi va uni faqat hujumchi oladi. Hujumchilar uning joyini doim ko‘radi. Himoyachilar faqat biror himoyachi uni 26 m ichida to‘siqsiz ko‘rganda ko‘radi. Bu belgi ekranda va minixaritada chiqadi. Eng yaqin hujumchi bot yadroni olishga boradi, 14 m ichidagilar uni qoplaydi. Yadroni ko‘rgan himoyachilar ikkita botni uning yoniga pistirmaga qo‘yadi.
- **Muhr kaliti.** Qo‘lda muhrlash 8 s, kalit bilan 4 s davom etadi (avval 10 s va 5 s edi, balans uchun qisqartirildi). Kalit faqat Suv yadrosi rejimida, faqat himoyachiga 3 jetonga sotiladi (do‘konda yoki **K** tugmasi). O‘lganda kalit yerga tushadi va jamoadosh uni E bilan oladi. Jetoni yetsa har bir himoyachi bot kalit oladi.
- **Markazda utility.** Support botlar markazning raqib tomoniga smoke otadi. Entry botlar raqib markazda ekanini bilganda flash va granata otadi.

**3. Tovush.**
- **Buslar:** `Qurol`, `SFX`, `UI` va Master. Master da limiter turadi.
- **Ovoz sozlamalari:** Sozlamalar → Ovoz tabida har bus uchun alohida balandlik bor.
- **Balandlik:** endi har tovush o‘z balandligiga ega. Oldin hammasi bir xil maksimumgacha ko‘tarilardi. Cho‘qqilar tanh bilan yumshoq kesiladi.
- **Otish tovushlari:** shitirlash 7 kHz dan ~3.5 kHz ga tushirildi.
- **Flash:** 2.6 kHz chiyillash olib tashlandi. Endi past "puf" eshitiladi, ko‘r bo‘lgan o‘yinchi esa bir lahza dunyoni bo‘g‘iq eshitadi.
- **Beep** yumshoq 760 Hz bo‘ldi.
- **Smoke** qisqa va past chastotali bo‘ldi.
- **Granata:** blip'lar va qirqilish olib tashlandi.
- **Takrorlanadigan tovushlar:** drobovik o‘qlari bitta "hit" tovushini beradi, chunki `hit` va `splash` uchun oraliq 90 ms qilindi. Qadam tovushi qurol tovushini bosib ketmaydi. Sachratgichning soxta otishlari sekinroq va jimroq bo‘ldi.
- **Tinglash vositasi:** `tools/sfx_preview.gd` hamma tovushlarni WAV qilib yozadi.

**4. Fizika.**
- **Hajmli tutun.** Tutun 0.75 m lik katakchalarga bo‘linadi va devor, qoplama va yopiq panellar orqali o‘tmasdan eshik va yo‘laklarga oqib kiradi. Radiusi 5.6 m, balandligi 3 m. Ko‘rish chizig‘i 2 ta zich katakchadan o‘tsa, ko‘rinmaydi.
- **O‘q teshigi.** Tutun orasidan o‘tgan har tomchi o‘z yo‘lida ~0.5 m radiusli tunnel ochadi. Tunnel 1 s ochiq turadi va 0.3 s ichida qayta to‘ladi. Botlar ham teshikdan ko‘radi.
- **Granata.** Granata odamlarni markazdan itaradi, tutunni 3.6 m radiusda 1.5 s ga tozalaydi va karton qutilarni uloqtiradi.
- **Harakatdagi aniqlik.** Tarqalish tezlikka qarab o‘sadi: yugurganda ~3 baravar, sprintda ~4 baravar, havoda kamida 4 baravar. To‘xtash tugmasi qo‘yib yuborilganda yoki qarama-qarshi tomonga bosilganda o‘yinchi tezroq to‘xtaydi (counter-strafe). Dinamik crosshair shu tarqalishni ko‘rsatadi. Botlar uchun ham xuddi shu qoida ishlaydi.
- **Bo‘sh qutilar.** Har xaritada 5 juft simmetrik karton quti bor. Odamlar ularni yurib turtib yuboradi, tomchi va granata ularni uloqtiradi. Har raund boshida qutilar joyiga qaytadi. Ular botlar yo‘liga to‘sqinlik qilmaydi.

**Playtestdan oldingi tuzatishlar.**
- **Granata** odamni avvalgidan kuchsizroq itaradi (yuqoridagi balans o‘lchoviga qarang).
- **Buklash.** Panel yoki ko‘prikni buklashga ketayotgan bot endi ovoz yoki o‘lim joyiga burilib ketmaydi. Buklash xatolari ~40% dan ~5% ga tushdi.
- **Tushgan yadro.** Hujumchi bot yadroning o‘ziga yuradi. Oldin u yaqindagi yo‘l nuqtasida to‘xtab, yadroni ololmay qolishi mumkin edi.
- **Do‘kon:** uzun tavsiflar "…" bilan qisqartiriladi.
- **Yuqori panel:** ustun belgilari (L1, L3) doira ichiga ko‘chirildi.
- **Kuzatish:** o‘lgan o‘yinchining o‘z HP si va qurollari yashiriladi. Kamera jamoadoshning o‘ng yelkasi ortida turadi va devorga kirmaydi.
- **Maqsad belgisi** crosshair ustiga tushganda xiralashadi.
- **Yadroni kim oladi.** Raund boshida yadro hujumchi jamoaning tasodifiy a’zosiga beriladi, o‘yinchiga har doim emas. Jamoadoshlar yuqori panelda uning ismini ko‘radi.

**O‘lchovlar** (`bot_arena`, daraja 2):
- **Markaz:** botlar endi utility otadi: 51 ta otish (oldin 0). O‘rtacha raund 34.7 s.
- **Suv yadrosi:** 107 raundda hujumchilar 71 marta yutdi (66%; Demo 0.8 da 59% edi). 48 ta yadro o‘rnatilgan, 7 tasi muhrlangan, 21 tasi yorilgan. Avval sabab qo‘lda muhrlashning 10 s ga cho‘zilgani deb o‘ylandi. Shundan keyin muhrlash vaqti qo‘lda 8 s ga, kalit bilan 4 s ga qisqartirildi va har bir himoyachi bot kalit oladigan bo‘ldi. Natija: 106 raundda hujumchilar 69 marta yutdi (65%). 49 ta yadrodan 9 tasi muhrlangan, 18 tasi yorilgan. Muhrlash asosiy sabab emas ekan. A/B tekshiruv (`bot_arena --legacy=...`, har biri ~105 raund): Demo 0.8 tarqalishi bilan hujum 65% (66/102), Demo 0.8 tutuni bilan 69% (73/106) yutdi. Demak bular ham sabab emas. Oldingi 55% natija 44 raundlik kichik namunadagi tasodif bo‘lishi mumkin. Keyin yana ikki gumon tekshirildi. Tushgan yadroni qo‘riqlash o‘chirilganda hujum 64% (72/113) yutdi, ya’ni bu sabab emas. Granata itarishi o‘chirilganda hujum 55% (61/110) yutdi, ikkalasi o‘chirilganda 58% (57/99). Demak asosiy sabab granata itarishi edi. Endi granata odamlarni yarimdan kamroq kuch bilan itaradi (9 o‘rniga 4), qutilarni esa avvalgidek uloqtiradi. Shundan keyin 231 raundda hujum 58% yutdi, ya’ni Demo 0.8 darajasiga qaytdi.

## Playtest tuzatishlari (2026-12-06)

Injiq o‘yinchi subagentlar playtesti (to‘liq hisobot: `reports/playtest_2026-12-06.md`).
- **Muhrlash xatosi.** Himoyachi botlar o‘rnatilgan yadroni deyarli hech qachon muhrlamasdi: ular yadrodan ~3 m uzoqdagi yo‘l nuqtasida turardi, ikki himoyachi esa bir-birining muhrlash progressini nolga tushirardi. Endi 6 m ichidagi himoyachi yadroning o‘ziga yuradi va boshlangan muhrlashni boshqasi tortib ololmaydi. Natija: `bot_arena --mode=core` da hujum 49% yutadi (105 raund, 30 muhrlash). Demo 0.9 dagi 58–65% ning katta qismi shu xato edi.
- **Markaz.** Raqib markazda ochko yig‘ayotganda botlar jamoadoshni kutmasdan chiqadi.
- **Interfeys.** Yadro yozuvlari bitta fonli blokda, xabarlar yuqori panel ostida. Kuzatishda kim yiqitgani va minixarita jamoadosh bilan aylanadi. Sichqoncha sezgirligi, optikada sezgirlik va Y inversiyasi sozlamalari qo‘shildi. Do‘konda yetmaydigan narx marjon rangda. Inglizcha nomlar o‘zbekchaga o‘girildi.
- **Ko‘rinish.** Birinchi shaxs qo‘llari endi qurolning haqiqiy tutqichi va old qismida (`view_rig.GRIP`/`FORE`), pichoq va granata qo‘lda. Teksturalar mipmap bilan import qilinadi (FULL dagi moiré yo‘qoldi).

**Markaz qoidalari (playtestdan keyin).**
- **Wipe raundni tugatmaydi.** Bir jamoa to‘liq yiqilsa, tirik qolganlarga ko‘pi bilan `SWEEP_TIME` = 12 s qoladi. Ochkoda o‘zib ketishsa, raund darhol tugaydi. O‘zib keta olmasa, yiqilgan jamoa ochkodagi ustunligi bilan yutadi. Hisob teng qolsa, tiriklar yutadi. Ikkala jamoa ham yiqilsa, ochko hal qiladi. Botlar bu vaqtda hammasi markazga yuradi (`team_brain.sweep_centre`). Yuqori panelda "YALPIZ SO‘NGGI HUJUMDA" yoziladi.
- **Sekinroq yig‘ish.** `CAPTURE_CROWD` 0.36 dan 0.2 ga tushirildi. Raqibsiz 4 kishi endi 1.6 ochko/s oladi, ya’ni 30 ochkoga 19 s ketadi (oldin 2.08 ochko/s va 14 s edi).
- **Jeton tafsiloti.** Raund yakuni ekranida keyingi raund jetoni qayerdan kelgani yoziladi, masalan "19 jeton (13 qoldi + 6 mag‘lubiyat)" yoki "14 jeton (13 boshlang‘ich + 1 ustun)".
- **O‘lchov** (`bot_arena --mode=capture`, daraja 2). Oldin 31 raunddan 30 tasi wipe bilan tugagan, o‘rtacha raund ~33 s edi. Endi 122 raund: 107 tasida wipe qilgan jamoa markazga kirib yutdi, **11 tasida yiqitgan jamoa ochkoda o‘zib keta olmay yutqazdi**, 4 tasi wipesiz ochko bilan hal bo‘ldi (3 tasida markaz to‘liq egallandi). O‘rtacha raund 37.9 s. Wipe hamon ko‘p raundni hal qiladi, lekin endi oldinda turgan jamoa ustunligini yo‘qotmaydi.
- `game.round_elapsed` raund davomida o‘tgan vaqtni beradi. `bot_arena` va `llm_arena` endi shuni ishlatadi, chunki `round_remaining` sakrashi mumkin.

## Birinchi o‘ynaladigan prototip

1. Godot’da oddiy geometrik shakllardan ikki jamoa bazasi, markaziy maydon va yon yo‘llari bor bitta kichik arena quramiz. O‘yinchiga yurish, kamera, nishonga olish, otish, zararni hisoblash va qayta paydo bo‘lish kifoya.
2. Birinchi rejim sifatida markaziy nuqtani egallashni sinaymiz. Raund boshlanadi, ikki jamoa nuqta uchun kurashadi, natija chiqadi va keyingi raund boshlanadi. Dastlab bitta kompyuterda, keyin ikki klient bilan tekshiramiz. Oxirida o‘nta o‘yinchi joyi va qayta ulanishni sinaymiz.
3. Ishlagan arenani ko‘cha, chorraha, hovli, bino va to‘siq modullariga ajratamiz. Godot ularni yig‘adi. Blender’da har bir modulning ulanish joyini va o‘lchamini bir xil tutamiz.
4. Blender’da bitta ko‘cha bo‘lagi va bitta qahramon siluetini karton uslubida ishlaymiz. Buklangan qirralar, kartonning kesilgan qatlamlari va bosma belgilar uslubni beradi. Jamoalar rang bilan birga siluet yoki belgi orqali ham ajraladi. Modellarni Godot’ga GLB orqali olib kiramiz.

## Shahar qanday yig‘iladi

**Seed → ko‘chalar grafigi → modullar → tekshiruv → o‘yin.**

- Server 64 bitli seed va generator versiyasini tanlaydi. Generator bir xil seed va versiyadan bir xil joylashuvni chiqarishi uchun katak koordinatalari va modul ID’laridan foydalanadi. Server tasdiqlagan joylashuvni klientlarga yuboradi.
- Avval bazalarni va markaziy nuqtani joylashtiramiz. Ularning orasiga markaziy yo‘l va kamida ikkita yon yo‘l chizamiz. Keyin ulanishlari mos keladigan modullarni seed bo‘yicha tanlaymiz. Yo‘llarning o‘ynashga ta’sir qiladigan xususiyatlarini alohida o‘zgartiramiz, jumladan burilishlar, panalar va chorrahalar.
- Xarita grafigida har bir bazadan maqsadga kamida ikki mustaqil yo‘l borligini tekshiramiz. Har jamoaga beshta xavfsiz boshlanish joyi kerak. Boshlang‘ich muvozanat mezoni sifatida ikki jamoaning markazgacha eng qisqa yurish vaqti ko‘pi bilan 10 foizga farq qilsin. Spawn nuqtalari o‘zaro bevosita ko‘rinmasin. Keyin haqiqiy to‘qnashuv geometriyasi va odamlar bilan o‘yin orqali bu mezonlarni qayta tekshiramiz.
- Yaroqsiz variant uchun urinishlar sonini cheklaymiz. Vaqt yoki urinishlar chegarasiga yetganda oldindan tekshirilgan xaritani yuklaymiz. Generatsiya va sahnani yuklash vaqtini alohida o‘lchaymiz.

64 bitli seed ko‘p variantni indekslaydi. Masalan, 16 ta mustaqil hududning har birida o‘yinga ta’sir qiladigan to‘rtta mos variant bo‘lsa, nazariy hisobda 4¹⁶ ≈ 4,29 milliard kombinatsiya chiqadi. Ulanish qoidalari, muvozanat talablari va takrorlar bu sonni kamaytirishi mumkin. Turli xaritalarni hisoblash uchun ko‘cha grafigi, o‘ynaladigan modullar va muhim obyektlardan xarita imzosini chiqaramiz. Rang o‘zgarishi kabi bezak farqlari hisobga kirmaydi. Prototipda mingta seed’ni avtomatik tekshirib, yaroqli, takroriy va zaxira xaritaga tushgan variantlar ulushini yozamiz.

## Ish tartibi

Har bosqichda kichik, o‘ynaladigan natija chiqaramiz. Avval o‘ynaymiz, muammoni yozamiz va keyingi tajribani shundan tanlaymiz. Harakat, xarita va raund qoidalarini alohida o‘zgartira olish prototipni tez qayta sinashga yordam beradi.

Ishlash tezligini boshidan o‘lchaymiz. Birinchi nishonlar sifatida mahalliy kompyuterda generatsiyaning 95 foiz holatda 1 soniyadan kam bo‘lishini, sahnaning yuklanishi 3 soniyadan kam bo‘lishini va o‘yin 60 FPS atrofida ishlashini sinaymiz. Bu qiymatlarni birinchi o‘lchovdan keyin aniqlashtiramiz. Optimallashtirishni o‘lchovda sekin chiqqan qismlardan boshlaymiz.

Birinchi amaliy ish — Godot’da ikki bazali sinov arenasini qurish va o‘yinchi u bo‘ylab harakatlana olishini tekshirish. Rejim, qahramon rollari va shaharning aniq ko‘rinishi o‘yin sinovlari davomida shakllanadi.

## Optimizatsiya, grafika va kamchiliklar (2026-12-06)

**O‘lchov usuli.** `tools/perf_probe.gd` endi botlarni muzlatadi, shuning uchun har bir yurgizish bir xil sahnani chizadi. Har yurgizish orasidagi farq ±0.5 ms. Qo‘shimcha kalitlar: `--hide=` (sahna qismlarini yashirish), `--video=` (alohida sozlamalar), `--scale=`, `--bots`. Natijada protsessor va render vaqti, obyektlar, primitivlar va chizish chaqiruvlarining o‘rtachasi chiqadi. `tools/scene_census.gd` chizish chaqiruvlari qayerdan kelayotganini sanaydi.

**Topilgan narsalar (Mesa llvmpipe, 960×540, LOW).**
- O‘yin mantig‘i arzon: bitta fizika qadami ~1.4 ms.
- Kadrning ~12 ms i oynaning asosiy narxi. HUD taxminan 4 ms oladi.
- Qolgani piksellar va geometriya.
- Tile o‘lchamini 7 m dan 10.5 yoki 14 m ga kattalashtirish yordam bermadi.

**Natija: LOW 54 ms → 42.6 ms (−21%), chizish chaqiruvlari 534 → 272 (−49%), RAM o‘zgarmadi.**
- **Okklyuziya LOW da yoqildi.** Bu eng katta yutuq: 54 → 43 ms. Sinovda RAM ko‘paymadi (eng ko‘pi 566 → 559 MiB). Eski saqlangan sozlamalar `PROFILE_VERSION` orqali yangi qiymatga o‘tadi.
- **Bot tanasi bitta skinlangan mesh.** Oldin har bir bot 11 ta suyak-meshdan iborat edi, endi bitta draw call. Animatsiya o‘zgarmadi: pivot tugunlari harakatlanadi, `sync_skeleton` ularni Skeleton3D ga ko‘chiradi. `anim_tour` skrinshotlari eskisi bilan bir xil chiqdi.
- **Botlar va yerdagi qurollar uchun yengil model.** 9–10 surface bitta surface'ga birlashtirildi (`weapon_model.build(index, lite)`, `cardboard_merged.gdshader`). Birinchi shaxsdagi qurol to‘liq detalli qoladi.
- **Karton shaderi.** Proyeksiya o‘qi, UV, qirra o‘qlari va "yerdami" belgisi endi vertex bosqichida hisoblanadi. Tejalgan vaqt yangi detallarga ketdi: devor tagida kontakt soya, tepasida quyoshda rangi o‘chgan tus, statik qutilarda ±5% rang farqi (takrorlanish sezilmaydi). Kadr vaqti o‘zgarmadi (42.6 ms).
- **FULL ortiqcha yorqinligi tuzatildi.** Sabab: soya yoqilganda compatibility renderer quyoshni ikki marta qo‘shadi. Endi soyada quyosh energiyasi ×0.5 (`SHADOW_SUN_SCALE`). Tonemap sinab ko‘rildi, lekin yordam bermadi.
- **FULL narxi** llvmpipe da asosan MSAA (356 → 121 ms) va soyalardan (→ 204 ms) keladi. Haqiqiy GPU da ular arzon, shuning uchun preset o‘zgartirilmadi.

**Kamchiliklar.**
- **ADS.** Nishonga olganda mushka endi crosshair ostida turadi. Balandlik qurol modelining yuqori nuqtasidan yoki `ScopeAnchor` dan olinadi, oldin hamma qurolga bitta raqam ishlatilardi. `screenshot.gd --aim` endi haqiqiy "aim" tugmasini ushlab turadi va `06_aim.png` ni yozadi.
- **Devor yozuvlari** endi deraza, konditsioner, eshik va quvur ustiga tushmaydi (`window_rect`, `taken`).
- **Yerdagi qurollar.** 3.5 m radiusda ko‘pi bilan 4 ta qurol qoladi, eskilari olib tashlanadi. Muhr kaliti hech qachon olib tashlanmaydi.
- **Seriyani tasodifan yo‘qotish.** Pauza va raund yakuni menyusida "Bosh menyuga", "Yangi xarita" va "Chiqish" ikki marta bosishni so‘raydi. Xarita tanlashda ham xaritani ikki marta tanlash kerak.
- **Ochiq qoldi:** LOW dagi zinapoya qirralar. FXAA compatibility rendererda yo‘q. O‘zimiz yozgan FXAA har kadrga to‘liq ekranli o‘tish qo‘shadi, bu esa "og‘irlik qo‘shmaslik" shartiga zid.

## Keyingi reja: 100% qog‘oz interfeys (foydalanuvchi talabi, 2026-12-06)

O‘yin to‘liq qog‘ozdan yasalgandek ko‘rinishi kerak: faqat dunyo emas, ekrandagi hamma narsa ham.
- **Yozuvli yuzalar.** Menyu, HUD panellari, do‘kon kartalari, hisob jadvali, raund yakuni, xabarlar va ekranda o‘yin ustida paydo bo‘ladigan boshqa barcha yozuvli yuzalar turli qog‘oz bo‘laklaridan yasalgan bo‘ladi: yirtilgan chetli varaq, karton parchasi, skotch bilan yopishtirilgan yorliq, chiptaga o‘xshash qog‘oz, millimetrli qog‘oz.
- **Sozlamalar daftarda ochiladi.** Sahifalari (Boshqaruv, Grafika, Nishon, Ovoz) daftar varaqlari yoki zakladkalar bo‘ladi.
- **Yuqori panel o‘zgaradi.** Hisob va taymer qog‘oz parchalarida turadi. O‘yinchilar yopishtiriladigan qog‘ozlarda (stikerlarda) ko‘rinadi va ularda o‘yinchining profil rasmi bo‘ladi. Yiqilgan o‘yinchining stikeri g‘ijimlanadi yoki xiralashadi.
- **Texnik shart.** Qog‘oz ko‘rinishi kadr vaqtini oshirmasligi kerak. Qog‘oz shakllari oldindan tayyorlangan bitta atlas teksturadan (9-slice) chiziladi va har kadrda qayta hisoblanmaydi. Hamma yangi matnlar o‘zbekcha bo‘ladi.

### Bajarildi (2026-12-06)

- **Atlas.** `tools/textures/build_ui_paper.py` bitta 1024×1024 `assets/ui/paper_atlas.png` yasaydi: oq varaq, karton, daftar varag‘i (spiral, chiziqlar, qizil hoshiya), yorliq, yirtilgan tasma, chipta, stiker, g‘ijim izlari, skotch, zakladka, muhr, qog‘oz tugma. `scripts/paper.gd` ularni 9-slice qilib chizadi (`Paper.panel`, `tape`, `stamp`, `crumple`) va qog‘ozdagi siyoh ranglarini beradi.
- **HUD.** Qog‘oz zaxirasi va o‘q soni yorliqda, slotlar oq varaqda (tanlangan qator marker bilan), yozuvlar, takliflar va masofa belgisi yirtilgan tasmada, xabarlar skotchli tasmada, taktik xarita skotch bilan yopishtirilgan varaqda.
- **Yuqori panel.** Taymer va raund chiptada, g‘alabalar karton parchalarida. Har jamoaning 5 o‘yinchisi profil rasmli stikerda, jamoadoshlarda HP chizig‘i bor. Yiqilgan o‘yinchining stikeri kulrang, g‘ijimlangan va qizil X bilan belgilangan. O‘yinchining o‘z stikeri skotch bilan yopishtirilgan. Maqsad satri yirtilgan tasmada, ustunlar muhr ko‘rinishida, kill feed tasmalarda yuqori panel ostida.
- **Profil rasmlari.** `scripts/avatar.gd` har bot uchun ismidan karton bosh portretini yasaydi (bir marta, bitta umumiy tekstura varag‘iga). O‘yinchi o‘z rasmini `user://avatar.png` ga qo‘ysa, shu rasm ishlatiladi.
- **Menyular.** Bosh menyu oq varaqda, qog‘oz tugmalar bilan (tanlangani sariq, tasdiq kutayotgani marjon rang). Boshqaruv kartasi kartonda, tugma nomlari yorliqlarda. Xarita tanlash kartonda, xaritalar skotchli varaqlarda. Ustaxona kartonda: zakladka ustunlar, yorliq kartalar, jeton sariq stikerda, tafsilot yirtilgan tasmada, ishlatilgan buyum g‘ijimlangan. Hisob jadvali chiziqli varaqda avatarlar bilan, raund yakuni varaqda g‘olib muhri bilan, kuzatish paneli yorliqda.
- **Sozlamalar daftarda.** Spiral daftar varag‘i (chiziqlar takrorlanadi), sahifalar zakladkalar, tugmalar va ro‘yxatlar qog‘oz kartalar.
- **Narx (llvmpipe, 960×540, Yengil).** HUD 102 → 142 ta 2D chizish chaqiruvi, kadr 42.5 → 44.2 ms. Haqiqiy GPU da 40 ta qo‘shimcha 2D chaqiruv sezilmaydi. Stikerlar qog‘oz, rasm va yozuv bo‘yicha uch o‘tishda chiziladi, avatarlar bitta teksturada.
- ~~**Ochiq qoldi.** Grafika profilini almashtirish tugmalari, ovoz slayderlari va UI masshtabi sozlamasi.~~ 2026-12-07 da yopildi (pastga qarang).

### Qo‘lda yozilgan qog‘oz (2026-12-07)

- **Qo‘lyozma.** Qog‘ozdagi hamma yozuvlar endi qo‘lda yozilgan: Patrick Hand shrifti (OFL, `assets/fonts/`). Unda yo‘q belgilar (→, ★) DejaVu dan olinadi. Raqamlar, taymer va tugma nomlari mashinkada yozilgandek qoladi.
- **Bosh menyu daftar varag‘ida.** Spiral daftar, bandlar chiziqlar ustiga yozilgan, tanlangan band marker bilan bo‘yalgan va chetida qizil strelka. Tasdiq kutayotgan band marjon rangda. Sarlavha qizil ruchka bilan chizilgan. Pauza, raund yakuni va seriya yakuni ham shu varaqda. Boshqaruv kartasidagi maqsad matni kartonga yopishtirilgan sariq stikerda.
- **Kichik bildirishnomalar yirtilgan parchalarda.** Uch xil parcha bor: oq varaq, chiziqli daftar (ko‘k chiziq, qizil hoshiya) va gazeta qog‘ozi. Parcha turi va ozgina qiyshiqligi matndan olinadi, shuning uchun xabar kadrdan kadrga sakramaydi. Skotchli xabarlarda skotch parcha bilan birga buriladi. Kill feed ham shu parchalarda, o‘yinchi qatnashgan qator sariq.
- **Sozlamalar.** Grafika profili ikkita qog‘oz tugma (Yengil / To‘liq). Biror sozlama alohida o‘zgartirilsa, ikkalasi ham bosilmagan bo‘ladi va "maxsus" yoziladi. Ovoz balandligi yirtilgan qog‘oz tasmali slayder bilan o‘rnatiladi: to‘lgan qismi marker rangida, tutqichi knopka. Yangi "Interfeys o‘lchami" sozlamasi (85–115%) faqat 2D qismni kattalashtiradi, 3D o‘zgarmaydi. Daftar har qanday masshtabda ekranga sig‘adi.
- **Narx.** Kadr 44.2 → 44.6 ms (llvmpipe, Yengil), bu o‘lchov xatosi ichida. Yangi bo‘laklar o‘sha bitta atlasda. Daftar varag‘ining takrorlanadigan chizishi (`Paper.panel_tiled`) faqat menyuda ishlaydi.
- `tools/ui_tour.gd` endi sozlamalar sahifalarini va 115% masshtabdagi menyuni ham suratga oladi.
- **Ochiq qoldi.** Yengil rejimdagi zinapoya qirralar (yuqoriga qarang).

## Keyingi reja: ruchka ikonkalari, CS uslubidagi do‘kon va ikonkali o‘lim xabari (foydalanuvchi talabi, 2026-12-07)

- **Qurol ikonkalari.** Har bir qurol, jihoz va pichoq uchun ruchkada chizilgan uslubdagi ikonka. Qurol nomlari HUD va do‘konda kichikroq yoziladi, asosiy belgi ikonka bo‘ladi.
- **Do‘kon.** Tartib CS2 sotib olish menyusidan olinadi: chapda turkum ustunlari, kartada katta ikonka, kichik nom va narx. O‘ng tomonda personaj tanlangan (yoki sichqoncha ustidagi) qurolni ushlab turadi.
- **O‘lim xabari.** Faqat o‘yinchi nomlari yoziladi. Qurol, yordam, boshga tegish, panadan o‘tish, tutun orqali, ko‘r bo‘lib otish, havoda otish, optikasiz otish va o‘zi yiqilish o‘ziga xos ikonkalar bilan ko‘rsatiladi.

### Bajarildi (2026-12-07)

- **Ikonkalar qanday yasaladi.** `tools/render_weapon_icons.gd` har bir GLB modelni yon tomondan ikki marta render qiladi: sirt normali va chuqurlik (`tools/icons/renders/`). `tools/textures/build_weapon_icons.py` ulardan ruchka chizmasini yasaydi: tashqi kontur, sirt burilishlaridagi ichki chiziqlar, soyadagi qiya shtrix va ozgina qo‘l titrashi. Natija bitta `assets/ui/weapon_icons.png` atlasida, ikki to‘plamda: ingichka (do‘kon kartalari) va qalin konturli, shtrix bilan to‘ldirilgan (kill feed va HUD slotlari, kichik o‘lchamda ham o‘qiladi). Siyoh oq, HUD uni ko‘k ruchka rangiga bo‘yaydi. `scripts/weapon_icons.gd` ularni chizadi.
- **HUD slotlari.** Har qatorda tugma raqami, kichik nom va qurolning ikonkasi. Uloqtiriladiganlar yonma-yon kichik ikonkalar, qo‘ldagisi ko‘k.
- **Do‘kon.** Ustaxona endi ekranga moslashadi (eng kattasi 1220×620). Kartalarda katta ikonka, pastda kichik nom, yuqorida tugma va narx. O‘ngda varaqqa skotch bilan yopishtirilgan "surat": o‘yinchi jamoasi rangidagi karton personaj qurolni ushlab sekin aylanadi (`scripts/shop_preview.gd`, alohida 3D dunyo). Ostida nomi, narxi va qo‘lda chizilgan ustunlar: zarar, tezlik, magazin. Personaj faqat do‘kon ochiq paytda chiziladi, raundda hech narsa sarflamaydi.
- **O‘lim xabari.** Tartib: otuvchi, (+ yordamchi), ko‘r / havoda / optikasiz, qurol ikonkasi, tutun / pana / bosh, yiqilgan. Otuvchisiz o‘lim karton bosh (X ko‘zlar) belgisi bilan chiqadi. Yangi ma'lumotlar `record_kill` da yoziladi: tomchi panadan o‘tganmi (`actor.last_pierced`), otuvchi va nishon orasida tutun bormidi, otuvchi chaqnashdan ko‘r edimi, havodamidi, o‘yinchi optikali qurolni optikasiz otdimi.
- **Narx.** Kadr 44.6 → 45.0 ms (llvmpipe, Yengil). Bu o‘lchov xatosi chegarasida va qo‘shimcha chizish chaqiruvi bitta. Ikonkalar bitta teksturada, kill feed qog‘oz, ikonka va yozuv bo‘yicha uch o‘tishda chiziladi.
- **Jeton ikonkasi.** Do‘kondagi hamma narxlar raqam va ruchkada chizilgan jeton (ichida suv tomchisi bor tanga) bilan yoziladi: kartalar, o‘ngdagi panel, hamyon stikeri, muhr kaliti tugmasi. Narx yetmasa qizil.
- **Do‘kon kartasi (foydalanuvchi so‘rovi bilan).** Yuqori o‘ngda qator raqami (1–5, granata va boshqa jihozlar ham). Turkum raqami (1–4) faqat ustun sarlavhasida. Pastki chapda kichik nom, pastki o‘ngda narx (raqam + jeton). Ikkalasi ham yorliqning bosma chizig‘idan yuqorida. Ikonka o‘rtada.
- **CS kabi ikki bosqichli xarid.** Do‘konda 1–4 tugmasi turkumni tanlaydi (ustun sariq bo‘ladi, sarlavha "N-turkum tanlandi: endi qator raqamini bosing" deydi). Keyingi 1–5 tugmasi o‘sha turkumdagi qatorni sotib oladi va tanlov tozalanadi (`game.workshop_pick`, `press_workshop_number`). Turkum sarlavhasini bosish ham turkumni tanlaydi. Eski 6–9 tugmalari zaxira sifatida qoldi.
- **Ochiq qoldi.** Personajni sichqoncha bilan aylantirish. Do‘konda qurolni ko‘zdan kechirish animatsiyasi.

## Web versiya (holat, 2026-12-07)

Texnik jihatdan mumkin, lekin hali sinalmagan. Godot 4 web eksporti faqat `gl_compatibility` renderer bilan ishlaydi, bu loyiha esa shu rendererda. Build serverda web eksport shablonlari o‘rnatilmagan (~1 GB, Godot rasmiy saytidan).

Eksportdan oldin qilinadigan ishlar:
- **Shriftlar.** Brauzerda tizim shriftlari yo‘q. `hud.mono_font` va `Paper.hand_font` zaxira shrifti (`SystemFont`, DejaVu) web da ishlamaydi. Mono shrift va zaxira shrift (→, ★ belgilari uchun) fayllarini `assets/fonts/` ga qo‘shish kerak.
- **Sichqoncha va ovoz** brauzerda faqat o‘yinchi bir marta bosgandan keyin ishlaydi. "O‘ynash" tugmasi bu shartni bajaradi.
- **Ovozlar** ishga tushganda sintez qilinadi (`sfx.gd`), brauzerda yuklanish bir necha soniya uzayishi mumkin.
- **Eksport.** Oqimlarsiz (single-thread) eksport oddiy hostingda (itch.io, GitHub Pages) COOP/COEP sarlavhalarisiz ishlaydi. Saqlangan sozlamalar `user://` orqali IndexedDB ga yoziladi.
- **Profil rasmi.** `user://avatar.png` ni web da fayl qilib qo‘yib bo‘lmaydi, o‘yin ichida rasm yuklash tugmasi kerak.
- **Tezlik.** Haqiqiy GPU da Yengil sozlama bilan yetarli bo‘lishi kerak. Brauzerda o‘lchash kerak.

Foydalanuvchi qarori (2026-12-07): web versiya qilinmaydi. O‘rniga server orqali onlayn o‘yin va o‘rnatish fayllari tarqatiladigan sayt qilindi (pastda). Keyinroq shu kuni qaror o‘zgardi: web versiya 0.15 da qilindi (pastdagi "Demo 0.15" bo‘limi).

## Demo 0.11 onlayn o‘yin, sayt va server (foydalanuvchi talabi, 2026-12-07)

**Talab.** Windows, Linux va macOS o‘yinchilari o‘yinni oson o‘rnatib, Singapur serveri orqali birga o‘ynashi kerak. O‘rnatish fayllari, o‘yin haqidagi ma’lumot va yangilanishlar qog‘oz uslubidagi saytda bo‘ladi. Server endi faqat o‘yinga xizmat qiladi. Tashqi kirish (Cloudflare subdomen va tunnel) keyinroq sozlanadi.

**Tarmoq (`scripts/net.gd`).** Bitta avtoritar server butun o‘yinni hisoblaydi: botlar, tomchilar, zarar, raundlar. Aloqa WebSocket orqali, shuning uchun u Cloudflare tunnel va nginx orqali oddiy HTTPS trafik bo‘lib o‘tadi. Serverda doim 10 o‘rin bor. O‘yinchi kirsa, odamlar kam jamoadagi bot o‘rnini oladi (raund davomida botning tanasi, quroli va jetonlari bilan), chiqsa o‘rin yana botga qaytadi. Klient faqat o‘z harakati va nishonini yuboradi (soniyasiga 30 marta), otish, uloqtirish, xarid, qurol tashlash va E so‘rov bo‘lib boradi. Qolgan hamma narsa serverdan keladi: snapshotlar soniyasiga 20 marta, panel/ko‘prik/ustun/yadro holati 4 marta, hisob jadvali 1 marta, o‘ldirish va tegish xabarlari darhol. Boshqa o‘yinchilar eng yangi snapshotdan 0,12 s orqada silliq chiziladi. Klientda tomchilar faqat chiziladi, zararni server beradi. Raund tugagach server 7 s (seriya tugagach 12 s) kutadi va o‘zi davom etadi. Hech kim qolmasa simulyatsiya to‘xtaydi. Esc onlaynda o‘yinni to‘xtatmaydi. Server boshqa `Net.PROTOCOL` li klientni "yangi versiyani yuklab oling" deb qaytaradi.

**O‘yinda.** Bosh menyuda "Onlayn o‘ynash". Sozlamalarda yangi "Onlayn" sahifasi: ism va server manzili (bo‘sh bo‘lsa `data/online.json` dagi rasmiy server). O‘yin ishga tushganda saytdagi `version.json` ni tekshiradi, yangi versiya bo‘lsa menyuda "Yangi versiya · yuklab olish" qatori chiqadi. `-- --join=manzil` to‘g‘ridan-to‘g‘ri ulanadi.

**Server.** `karton-server` systemd xizmati eksport qilingan Linux build’ni `--headless -- --server` bilan ishga tushiradi (faqat 127.0.0.1:7777). nginx `127.0.0.1:8090` da saytni, `/downloads/` ni va `/ws` (o‘yin) ni beradi. Cloudflare tunnel shu portga ulanadi. Server har 5 s da `status.json` yozadi, sayt undan "Onlayn · N/10 o‘yinchi" ni ko‘rsatadi. O‘chirilgan xizmatlar: ai-voice, ollama, docker (odysseus konteynerlari), rpcbind, certbot, udisks2, nginx’dagi ai.zerocod.uz va default saytlar (`/etc/nginx/disabled-sites-backup/`). SSH, Tailscale, zerotop-agent va Oracle agentlari qoldirildi.

**Sayt (`site/`).** O‘yindagi qog‘oz atlasidan kesilgan bo‘laklar (`tools/site/build_site_assets.py`), Patrick Hand shrifti, o‘yindan rasmlar. Bo‘limlar: o‘yin haqida, rasmlar, yuklab olish (tizim avtomatik aniqlanadi), onlayn qoidalar, yangiliklar, boshqaruv, savollar.

**Reliz.** `tools/release.sh --deploy`: uchala build, Windows o‘rnatuvchisi (NSIS, administratorsiz, o‘zbekcha), portativ zip, Linux tar.gz (`install.sh` bilan), macOS universal zip (ad-hoc imzo), SHA-256 li `version.json`, saytni joylash va serverni qayta ishga tushirish. Yangi versiyada `game.VERSION`, `project.godot` dagi `config/version` va `tools/installer/release.json` ni yangilang. Tarmoq xabarlari o‘zgarsa `Net.PROTOCOL` ni oshiring.

**Ochiq qoldi.** Cloudflare subdomen va tunnel (keyin `data/online.json` ga `site` va `server` yoziladi va qayta reliz qilinadi). Windows va macOS imzosi yo‘q (SmartScreen va Gatekeeper ogohlantiradi). Lag kompensatsiyasi va anti-chit yo‘q: klient o‘z pozitsiyasini o‘zi aytadi. Bir serverda bitta o‘yin (10 o‘rin).

## Demo 0.12 qurolni saqlash va zirh (foydalanuvchi talabi, 2026-12-07)

**Talab.** Onlayn o‘yinda tirik qolgan o‘yinchining o‘tgan raundda olgan quroli keyingi raundda olib qo‘yilardi. Tirik qolgan o‘yinchining inventari saqlansin. Jilet va bosh himoyasi sotuvga chiqsin, ular uchun o‘yin muvozanatini buzmaydigan qoidalar bo‘lsin.

**Inventar.** Raund tugaganda tirik bo‘lgan har bir aktyor (o‘yinchi ham, bot ham, oflayn ham, onlayn ham) qurollarini, ishlatilmagan uloqtiriladigan jihozlarini, zirhini (qolgan birligi bilan) va muhr kalitini olib o‘tadi (`Workshop.carried`, `game.next_round`). O‘qlar to‘la bo‘ladi. Jeton odatdagidek hisoblanadi. Halok bo‘lganlar bepul pistolet bilan boshlaydi. "Yadro" rejimida tomon almashganda (`half_round`) hamma yangidan boshlaydi, xuddi jetonlar kabi.

**Zirh (`Workshop.buy_armor`, `Combat.absorbed`, `game.armor_damage`).**
- Karton jilet: 3 jeton, 50 birlik, tana va qo‘lga tekkan zararning 45% ini oladi.
- Karton dubulg‘a: 3 jeton, 30 birlik, boshga tekkan zararning 40% ini oladi.
- Oyoq hech qachon himoyalanmaydi.
- Zirh olgan zararicha birlik yo‘qotadi. Butun zirhni qayta sotib bo‘lmaydi, yeyilganini qayta sotib olish to‘liq tiklaydi.
- Zirh o‘lganda tushib qolmaydi.
- Qurolning `armor_pierce` qiymati zirh ulushini kamaytiradi: Ufq L-5 0,6, Nishon L-10 0,5, Og‘ir impuls 0,3, Tasma P-6 0,2.
- Granata va pichoqni jilet ham kamaytiradi.

**Muvozanat.**
- Narxlar 13 jetonlik boshlang‘ich byudjetga mo‘ljallangan: miltiq (5–6) + jilet + dubulg‘a uloqtiriladigan jihozlarga deyarli pul qoldirmaydi, ya’ni zirh jihozlar bilan raqobatlashadi.
- Dubulg‘a miltiqning bitta bosh o‘qidan saqlaydi (masalan, 105 → 75), keyin deyarli tugaydi.
- Snayperlar bosh o‘qda dubulg‘a bilan ham o‘ldiradi (Nishon 125 → 100, Ufq 145 → 122).
- Botlar quroldan keyin jilet oladi (birligi yarmidan kam bo‘lsa), dubulg‘ani esa kamida 2 jeton qolsagina oladi.
- Quroli saqlangan bot yangi qurol olmaydi.

**Boshqaruv va interfeys.**
- Ustaxonada J (jilet) va H (dubulg‘a) tugmalari pastki qatorda turadi, muhr kaliti ularning yonida.
- O‘yinda sog‘liq yonida JILET va BOSH chiziqlari ko‘rinadi.
- Onlaynda zirh snapshotda keladi (`ACTOR_FIELDS` 15), `Net.PROTOCOL` 2 ga oshirildi.

**Linux o‘rnatuvchi (foydalanuvchi talabi, 2026-12-07).** Linux uchun ham Windows’dagidek ikki marta bosiladigan o‘rnatuvchi so‘raldi. `.deb` paket tanlandi (`tools/installer/build_deb.sh`): Ubuntu, Mint, Debian, Pop!_OS va Zorin’da tizim o‘rnatuvchisida ochiladi. O‘yin `/opt/karton-shahar` ga tushadi, menyuga belgi va `karton-shahar` buyrug‘i qo‘shiladi, yangi `.deb` eskisini yangilaydi. AppImage tanlanmadi: yangi Ubuntu’da libfuse2 yo‘q, shuning uchun u ikki marta bosilganda ochilmaydi. Boshqa distributivlar uchun `install.sh` li tar.gz qoldi. O‘yindagi yangilanish havolasi o‘rnatish usuliga qarab `.deb` yoki arxivni beradi.

## O‘yin ichidan yangilanish (foydalanuvchi talabi, 2026-12-07)

**Talab.** Keyingi versiyalar yangilanishni o‘yinning o‘zidan o‘rnatsin, saytga kirib qayta yuklab olish shart bo‘lmasin.

**Qanday ishlaydi** (`scripts/updater.gd`, `game.updater`). O‘yin ochilganda saytdagi `version.json` ni o‘qiydi. Yangi versiya bo‘lsa, shu platformaning yangilanishini fonda `user://update` ga yuklaydi va hajmi bilan SHA-256 ni tekshiradi. Bosh menyudagi qator avval "Yangi versiya X · yuklanmoqda N%", keyin "Yangi versiya X · o‘rnatish" bo‘ladi. Bosilganda o‘yin yangi versiyani joyiga qo‘yib, o‘zini qayta ochadi.
- Windows (o‘rnatuvchi yoki portativ zip) va Linux `install.sh`/portativ: yangi binar zipdan chiqariladi. Ishlab turgan fayl `*.old` deb qayta nomlanadi (keyingi ochilishda o‘chiriladi), yangisi uning o‘rniga ko‘chiriladi. Windows’da "Ilovalar" ro‘yxatidagi versiya ham yangilanadi.
- Linux `.deb` (`/opt/karton-shahar`, root’niki): o‘yin yopiladi, `pkexec dpkg -i` parol so‘raydi, keyin o‘yin qayta ochiladi. Bekor qilinsa eski versiya ochiladi.
- macOS, yozib bo‘lmaydigan papka, muharrir yoki xato bo‘lsa (fayl buzilgan, yuklanmadi): qator avvalgidek sayt sahifasini ochadi.

**Reliz.** `tools/release.sh` endi faqat binar solingan `KartonShahar-X-linux-x86_64.zip` ni ham yasaydi. `version.json` ga `update` bo‘limi qo‘shildi: `windows` (portativ zip) va `linux` (yangi zip), hajmi va SHA-256 bilan. Sinash uchun: `-- --update-site=http://127.0.0.1:8765` boshqa `version.json` manbasini beradi.

**Muhim.** 0.12 va undan eskilarda bu tizim yo‘q: ular yangi versiyani bir marta saytdan o‘rnatishi kerak, undan keyingi yangilanishlar o‘yin ichidan keladi. Linux’da eski binardan yangisiga to‘liq yangilanish (yuklash, tekshirish, almashtirish, qayta ochish) eksport qilingan buildlarda sinab ko‘rildi. Windows yo‘li shu yerda sinalmagan.

## UML hujjati (foydalanuvchi talabi, 2026-12-07)

https://game.ziro.uz/uml da professional uslubdagi arxitektura sahifasi (`site/uml/index.html`). 17 ta diagramma bor: foydalanish holatlari, paketlar, ish vaqtidagi sahna daraxti, uchta sinf diagrammasi (yadro va dunyo, AI, interfeys va tarmoq), to‘rtta holat mashinasi (raund va seriya, Suv yadrosi, aktor, yangilagich), to‘rtta ketma-ketlik (otish va zarar, onlayn otish, raund almashuvi, yangilanish), ikkita faoliyat (xarita yaratish, bot qarori) va joylashtirish diagrammasi. Diagrammalar brauzerda Mermaid bilan chiziladi; kutubxona saytning o‘zida turadi. Har birini kattalashtirib ko‘rish va SVG qilib yuklab olish mumkin. Kod tuzilmasi o‘zgarsa, sahifa ham yangilanishi kerak. `release.sh --deploy` uni sayt bilan birga joylaydi.

**Sodda sxema (foydalanuvchi talabi, 2026-12-07).** https://game.ziro.uz/uml/simple (`site/uml/simple/index.html`): butun o‘yin bitta oddiy rasmda (o‘yinchi, o‘yin boshqaruvchisi, shahar, jamoalar, bot aqli, qurollar, raund aylanishi, server) va tagida 4 qadamlik qisqa tushuntirish. Batafsil UML `uml/` da o‘z holicha qoldi, ikkala sahifa bir-biriga havola beradi.

## Demo 0.14 zirh mexanikasi (foydalanuvchi talabi, 2026-12-07)

**Talab.** Yangi versiya chiqsin: jilet va bosh himoyasini (dubulg‘a) sotib olish imkoniyati va ular uchun mexanika ishlab chiqilsin.

**Reja.** Sotib olish va zarar ulushi 0.12 da bor edi (J/H, `Combat.absorbed`). 0.14 da zirh o‘yinda his qilinadigan bo‘lsin: ko‘rinsin, tegishi eshitilsin, sindirish belgisi bo‘lsin, jilet o‘q ostida barqarorlik bersin, ta’mirlash adolatli narxda bo‘lsin, botlar zirhni hisobga olsin.

**Bajarildi.**
- **Ko‘rinadigan zirh** (`actor_body.set_armor`). Botlar va onlayn o‘yinchilar jilet (ko‘krak plitasi, yon plitalar, lenta tasmalar) va dubulg‘a (lentali karton qalpoq, soyabon) kiyadi. Ular shu bitta skinlangan mesh ichidagi suyaklar: kiyilmaganda suyak kichraytiriladi, shuning uchun qo‘shimcha draw call yo‘q. Dubulg‘a birligi tirikligida 0 ga tushsa, boshdan uchib, yerga tushadi va 2 s da yo‘qoladi. Onlaynda boshqalarning zirhi snapshotdan keladi.
- **Tegish belgisi va tovush.** `HitKind.ARMOR`: zirh zararning bir qismini olgan, nishon esa tirik qolgan bo‘lsa, otgan o‘yinchi ko‘k belgi ko‘radi. Yozuv: "Tana · 21 · jilet −17", sinsa "Bosh · 75 · dubulg‘a sindi". Yangi tovushlar: `armor` (jiletga bo‘g‘iq zarba), `helmet` (qutiga taqillash). O‘yinchining HUD dagi zirh qatori zarba olganda qizarib o‘tadi.
- **Jilet barqarorligi** (`Actor.VEST_PUSH` 0,6). Jilet butun bo‘lsa, suv bosimining itarishi va nishon tebranishi (granata zarbasi ham) 40% ga kamayadi.
- **Ta’mirlash narxi** (`Workshop.armor_cost`). Yangi zirh to‘liq narxda. Yeyilganini tuzatish yetishmagan qismi narxida turadi (yuqoriga yaxlitlanadi, kamida 1 jeton). Masalan, 12/30 dubulg‘a 2 jeton, 40/50 jilet 1 jeton. Xabar: "… tuzatildi."
- **Botlar.** Botlar zirhni arzon tuzatadi. Ular dubulg‘asiz, lekin jiletli nishonning boshini ko‘proq (+15%), jiletsiz, lekin dubulg‘ali nishonning boshini kamroq (−10%) mo‘ljallaydi (`BotBrain.armor_head_bias`).
- **Interfeys.** Jilet va dubulg‘aning ruchka chizmalari (`WeaponIcons.draw_armor`) do‘kon tugmalarida, HUD dagi zirh panelida va hisob jadvalida (faqat o‘z jamoa uchun; yarmidan kam qolsa xira) chiziladi. Do‘kondagi figura sotib olingan zirhni kiyib turadi.
- `Net.PROTOCOL` 3 ga oshirildi (yangi tegish turi). Testlar: `gameplay_smoke.check_armor_mechanics`. `anim_tour` va `ui_tour` zirhli suratlarni ham oladi.

## Demo 0.15 brauzer versiyasi va ping (foydalanuvchi talabi, 2026-12-07)

**Talab.** game.ziro.uz/play sahifasida o‘yinni brauzerda o‘ynash mumkin bo‘lsin: kompyuterda ham, telefonda ham. Yangi versiyada ekran burchagida kichik ping ko‘rinib tursin.

**Reja.** Godot web eksporti (oqimlarsiz, COOP/COEP sarlavhalari shart emas), qog‘oz uslubidagi yuklanish sahifasi, telefon uchun sensorli boshqaruv, brauzerga xos tuzatishlar (sichqoncha qulfi, shriftlar, yangilanish), nginx’da `/play`, onlayn ping.

**Bajarildi.**
- **Web eksport.** `export_presets.cfg` da "Web" preset: `thread_support=false`, kompyuter (S3TC) va telefon (ETC2/ASTC) teksturalari birga. Godot 4.7.2 ning `web_nothreads_*` shablonlari build serverga o‘rnatildi (rasmiy 1,2 GB arxivdan faqat shu ikki fayl olindi). Build: `index.wasm` 39 MB (gzip ~10 MB) + `index.pck` 4,3 MB; birinchi ochilish ~15 MB, keyin brauzer keshidan.
- **Sahifa** (`tools/web/shell.html`). Qog‘oz kartochkada "O‘yin yuklanmoqda… X / Y MB", xato bo‘lsa o‘zbekcha izoh va yuklab olish havolasi. Telefonda birinchi teginishda to‘liq ekran va gorizontal qulf; vertikal holatda "Telefonni yotqizing" yozuvi.
- **Sensorli boshqaruv** (`scripts/touch_controls.gd`, `game.touch`). Chap 42% da suzuvchi joystik (oxirigacha oldinga surilsa yuguradi), o‘ng tomonda barmoq surib qarash. Qog‘oz doira tugmalar: O‘q (qurol chizmasi va o‘q soni bilan; bosib turib nishonni ham bura olasiz), Nishon, O‘qlash, Sakrash, Engash (yoqib-o‘chiriladi), Ishlat; yuqorida Do‘kon (bazada), Hisob, Menyu. Pastda qurol kartochkalari (katta qurol, pistolet, pichoq, granatalar). O‘lganda O‘q tugmasi "Keyingi" bo‘ladi. Tugmalar `InputEventAction` yuboradi, shuning uchun o‘yin ularni klaviatura tugmasidek o‘qiydi. Boshqaruv ekranda turganda teginish sichqoncha bosishiga aylantirilmaydi (aks holda har teginish "otish" bo‘lardi), menyu, do‘kon va sozlamalarda esa teginish odatdagidek bosish bo‘ladi. Telefonda HUD dagi slot ro‘yxati va ammo paneli yashiriladi, ko‘rsatmalar tugma nomini yozadi ("ISHLAT   Panelni ochish"). Boshqaruv birinchi teginishda yoqiladi va haqiqiy klaviatura tugmasi bosilganda o‘chadi (sensorli noutbuk). Telefonda birinchi ochilishda 3D aniqligi 50%.
- **Brauzerga moslash.** Ekran nisbati kengayadi (`CONTENT_SCALE_ASPECT_EXPAND`, qora chiziqlarsiz). "Chiqish" qatori yo‘q. Brauzerning o‘z Esc tugmasi sichqoncha qulfini bo‘shatsa, raund pauzaga o‘tadi (onlaynda menyu ochiladi). Qulf olinmagan bo‘lsa, "Sichqonchani ulash uchun ekranni bosing" yozuvi chiqadi. Yangilagich web da fayl yuklamaydi: yangi versiya chiqsa, menyuda "Yangi versiya X · sahifani yangilash" qatori bor. Brauzerda tizim shriftlari yo‘q, shuning uchun raqamlar va →, …, ★ belgilari uchun `assets/fonts/DejaVuSansMono.ttf` qo‘shildi (faqat web da ishlatiladi). Web Godot’ida occlusion culling yo‘q, shuning uchun u yerda o‘chirilgan.
- **Ping.** Klient har soniyada serverga `zc_ping` yuboradi, server darhol `zs_pong` qaytaradi. Natija silliqlanadi (`net.shown_ping()`). Onlaynda o‘ng yuqori burchakda kichik qog‘oz chiziqda "● 42 ms": yashil < 80, sariq < 160, qizil undan yuqori. Javob kelmay qolsa, raqam o‘sib boradi. `Net.PROTOCOL` 4 ga oshirildi: Godot RPC ro‘yxatining checksum’ini tekshiradi, yangi RPC eski klientlar bilan mos emas. RPC nomlari alifbo bo‘yicha oxirida turadi, shuning uchun eski klient baribir "Versiya mos emas… yangilang" xabarini oladi (sinab ko‘rildi). Test: `net_smoke.check_ping`.
- **Reliz va server.** `tools/release.sh` web buildni ham eksport qiladi, katta fayllarning `.gz` nusxasini yasaydi va `--deploy` da `/opt/karton/www/play/` ga joylaydi. nginx (`/etc/nginx/sites-available/karton`, nusxasi `tools/web/nginx-karton.conf`): `/play/` `gzip_static`, `Cache-Control: no-cache` (ETag bilan tekshiriladi, yangi reliz sahifa yangilanganda keladi). Saytda "Brauzerda o‘ynash" tugmasi va menyu havolasi, UML’da `TouchControls` va `/play`.
- **Sinov.** Chromium (headless, SwiftShader WebGL 2) da kompyuter (1366×680) va telefon (Pixel 8 emulyatsiyasi, 844×390, sensor) rejimlari: yuklanish, menyu, o‘yin boshlash, joystik bilan yurish, surib qarash, Menyu tugmasi, konsolda xato yo‘q.

**Bosh ekranga qo‘shish (foydalanuvchi talabi, 2026-12-07).** `/play` ilova kabi o‘rnatiladi: `tools/web/app/manifest.webmanifest` (to‘liq ekran, gorizontal, karton rangidagi fon) va 192/512 px belgilar (Android uchun "maskable" ham). `release.sh` ularni build yoniga ko‘chiradi, shell ularga havola beradi; iPhone uchun `apple-mobile-web-app-*` teglari bor. Bosh ekrandan ochilganda manzil satri bo‘lmaydi. Service worker yo‘q: o‘yin har ochilishda serverdan tekshiriladi, shuning uchun yangi reliz o‘zi keladi (internetsiz ochilmaydi). Chrome’ning `Page.getInstallabilityErrors` tekshiruvi manifestni xatosiz o‘qidi.

**Cheklovlar.** iPhone Safari to‘liq ekran API’sini bermaydi (manzil satri qoladi). Haqiqiy telefonlarda tezlik o‘lchanmagan: sekin bo‘lsa, Sozlamalar → Grafika’da 3D aniqligini pasaytirish kerak. Profil rasmini (`user://avatar.png`) web da fayldan qo‘yib bo‘lmaydi.

## Demo 0.16 hisob, giroskop, tugmalar va telefon tezligi (foydalanuvchi talabi, 2026-12-07)

**Talab.** Optimizatsiya qilish. Tugmalar joylashuvini o‘zgartirish. Telefonda ochilganda giroskop. Hisob ochish: hozircha login, parol va taxminan 1 oy saqlanadigan sessiya. Foydalanuvchining o‘zi uchun hisob yaratish.

**Bajarildi.**
- **Hisob** (`tools/auth/karton_auth.py`, systemd `karton-auth`, nginx `/api/` → 127.0.0.1:8091). Faqat Python standart kutubxonasi: SQLite (`/opt/karton/auth/accounts.db`), parollar scrypt xeshi bilan, sessiya tokenlari faqat SHA-256 sifatida saqlanadi. Sessiya oxirgi ishlatilgandan keyin 30 kun yashaydi. API: `register`, `login`, `session`, `logout`. Login 3–16 belgi, parol kamida 4 belgi. Bitta manzildan 10 daqiqada 10 ta xato kirish va soatiga 5 ta yangi hisob cheklovi bor. Login katta-kichik harfga sezgir emas. Hisob qo‘shish yoki parolni almashtirish: `sudo -u karton python3 /opt/karton/auth/karton_auth.py adduser NOM PAROL --db /opt/karton/auth/accounts.db`. Foydalanuvchining hisobi shu buyruq bilan yaratildi (parol bu yerga yozilmaydi).
- **O‘yinda** (`scripts/account.gd`, `game.account`). Bosh menyuda "Hisobga kirish" yoki "Hisob · nom" qatori Sozlamalar → Onlayn sahifasini ochadi. U yerda Login, Parol, "Kirish", "Ro‘yxatdan o‘tish", kirgandan keyin esa "Siz X sifatida kirgansiz · sessiya N kun" va "Hisobdan chiqish" bor. Token `user://account.cfg` da saqlanadi (brauzerda IndexedDB). O‘yin ochilganda sessiya tekshiriladi va uzaytiriladi. Onlaynda hisob nomi ishlatiladi: klient `zc_login(token)` yuboradi, server uni hisob xizmatidan tekshiradi (`--auth=URL`) va o‘yinchini hisob nomi bilan o‘tqazadi. Shu nomni yozgan mehmon "(mehmon)" bo‘lib qoladi. Mehmonlar avvalgidek kira oladi. `Net.PROTOCOL` 5. Test: `net_smoke.check_account` (vaqtinchalik bazali haqiqiy xizmat bilan).
- **Giroskop** (`tools/web/shell.html` → `window.kartonGyro`, `touch_controls.apply_gyro`, `actor.turn_view`). `devicemotion` aylanish tezliklari ekran burchagiga (`screen.orientation.angle`) qarab ekran o‘qlariga o‘tkaziladi. O‘yin har kadrda to‘plangan burchakni olib, ko‘rinishni buradi. Sozlamalar → Boshqaruv: "Giroskop (telefon)" O‘chiq / Doim (standart) / Faqat nishonda, sezgirlik 0.5–3×. Y o‘qi teskari sozlamasi giroskopga ham ta’sir qiladi. iPhone birinchi teginishda ruxsat so‘raydi.
- **Tugmalar.** Yangi standart joylashuv: o‘ng bosh barmoq uchun O‘q markazda, atrofida Nishon, O‘qlash, Ishlat, Sakrash, Engash. Chap tomonda joystik ustida ikkinchi O‘q tugmasi. "Tashlash" tugmasi bor, lekin standart holatda yashirin. "Tugmalarni joylashtirish" rejimi bosh menyuda va pauzada (faqat sensorli ekranda) ochiladi. Unda tugmani barmoq bilan surish, qurol kartochkalarini bir butun qilib surish mumkin. Asboblar: Kattaroq / Kichikroq (0,6–1,6×), Yashirish / Ko‘rsatish, Shaffoflik (4 daraja), Asl holiga, Tayyor. Joylashuv ekran ulushlarida saqlanadi (`preferences.touch_layout`, `[touch]` bo‘limi), shuning uchun boshqa ekran nisbatida ham joyida turadi.
- **Optimizatsiya.** O‘lchov (llvmpipe, Yengil, 960×540): botlar simulyatsiyasi atigi ~0,6 ms/kadr, asosiy narx chizilgan piksellar va HUD da. Telefon brauzeri o‘yinni `devicePixelRatio` (3) zichligida, ya’ni 2532×1170 chizar edi. Endi shell `window.devicePixelRatio` ni cheklaydi. Grafika → "Brauzer ekran aniqligi": Qurilma bo‘yicha / 1× / 1.5× / 2×. Telefonda standart 1.5×: canvas 1266×585, ya’ni 4 baravar kam piksel (Chromium’da tekshirildi). Shunga ko‘ra telefonda 3D aniqligi standart 75% ga qaytdi. Yangi "FPS ko‘rsatish" sozlamasi: FPS ping yonida turadi va telefonda standart yoqilgan. Telefon standartlari `Preferences.TOUCH_DEFAULTS` da, `TOUCH_PROFILE` versiyasi bilan.
- Bosh menyu 10 qatorgacha sig‘adi: qatorlar ko‘paysa, xarita nomi yozilgan qator joy beradi.

**Cheklovlar.** Giroskop yo‘nalishi W3C qoidasi bo‘yicha hisoblangan va Chromium’da sun’iy hodisalar bilan sinalgan. Haqiqiy telefonda teskari burilsa, aytilsin. Parolni tiklash (email) yo‘q: unutilgan parolni server administratori `adduser` bilan almashtiradi.

## Demo 0.17 FPS ko‘rsatkichi va Wi-Fi (lokal tarmoq) o‘yini (foydalanuvchi talabi, 2026-12-08)

**Talab.** O‘yin paytida FPS ni ko‘rib turish uchun sozlama. O‘yinni lokal tarmoqda server ko‘tarib, kam kechikish bilan o‘ynash. Iloji bo‘lsa, brauzer (web) orqali kirgan odam ham shu Wi-Fi’dagi o‘yinga juda past lag bilan kirsin.

**Bajarildi.**
- **FPS.** F6 tugmasi ko‘rsatkichni almashtiradi: O‘chiq → FPS → "FPS va kadr vaqti". Uchinchi holatda oxirgi ~2 soniyaning o‘rtacha kadr vaqti va eng sekin kadri ko‘rsatiladi: o‘rtacha FPS yashiradigan qotishlar shunda ko‘rinadi. Xuddi shu sozlama Grafika → "FPS ko‘rsatish (F6)" da ham bor. FPS chegarasi avvalgidek Grafika → "FPS chegarasi" da.
- **Wi-Fi server** (`scripts/lan.gd`, `game.lan`). "Onlayn o‘ynash" endi sahifa ochadi. Unda: Rasmiy server (internet), "Wi-Fi server ochish (shu kompyuter)", shu tarmoqda topilgan serverlar ("Wi-Fi · Ism · 2/10"), Orqaga.
  - Server ochish o‘yinning ikkinchi, oynasiz nusxasini `--server --lan` bilan ishga tushiradi va o‘zi 127.0.0.1 ga ulanadi. Rejim va bot darajasi bosh menyudagidek olinadi, bo‘sh o‘rinlarni botlar to‘ldiradi.
  - O‘yin har 2 soniyada "yurak urishi" faylini yangilaydi. Server u 12 soniya eskirsa o‘zi to‘xtaydi (o‘yin yopilsa yoki qulasa ham). "Wi-Fi serverni yopish" serverni darhol to‘xtatadi. Server ochiq paytda menyu pastida manzillar ko‘rinadi.
- **Topish.** LAN server har soniyada UDP 7779 portiga e’lon yuboradi (255.255.255.255 va har bir tarmoqning .255 manziliga). Kompyuterdagi o‘yinlar uni eshitib ro‘yxatga qo‘shadi. IP qo‘lda ham yozilishi mumkin (Sozlamalar → Onlayn → Server manzili: `192.168.1.5`). Port yozilmasa 7777 qo‘shiladi.
- **Past kechikish.** LAN server soniyasiga 60 ta snapshot yuboradi, internet serveri 20 ta. Klient o‘z holatini ham 60 marta yuboradi. Boshqa o‘yinchilar 170 ms o‘rniga ~60 ms orqada chiziladi (`interp_delay = 3.5 / rate`, s_match "rate"/"send" kalitlari orqali, protokol o‘zgarmadi). Barcha WebSocket ulanishlarida Nagle o‘chirilgan (`set_no_delay`).
- **Telefon / brauzer Wi-Fi’da** (`scripts/lan_web.gd`). HTTPS saytdagi sahifa LAN dagi `ws://` manzilga ulana olmaydi (mixed content). Shuning uchun LAN server brauzer versiyasini o‘zi `http://<kompyuter IP>:7780` da beradi. Sahifa `/play/?lan=7777` bilan ochiladi va o‘yin darhol shu serverga ulanadi.
  - Fayllar (~15 MB) server ochilganda saytning `/play/v/<versiya>/` papkasidan bir marta yuklab olinadi (`user://web/<versiya>/`). Keyin internet kerak emas. `release.sh --deploy` har versiyaning nusxasini `/play/v/` ga qo‘yadi.
  - Shell oddiy http’da "Secure Context" tekshiruvini o‘tkazib yuboradi, chunki threadsiz build unga muhtoj emas. Faqat giroskop ishlamaydi: brauzerlar sensorlarni faqat HTTPS’da beradi.
  - Oddiy http’da brauzer AudioWorklet bermaydi, Godot 4.7 esa uni tekshirmasdan yuklashga urinib, ishga tushmay qolardi. `tools/web/patch_engine.py` (release.sh eksportdan keyin chaqiradi) bu holda pozitsiya worklet’ini o‘tkazib yuboradi. Ovoz ScriptProcessor orqali chiqaveradi.
  - Telefon birinchi kadrlarda shader kompilyatsiya qiladi va 3 soniyalik WebSocket handshake vaqti yetmay qolardi. Endi vaqt 12 soniya, LAN sahifasidagi avtomatik ulanish esa 1 soniyadan keyin boshlanadi.
  - Chromium’da (Pixel 7 emulyatsiyasi) `http://10.0.0.89:7794/` dan ochib tekshirildi: sahifa yuklandi va o‘yin LAN serverga avtomatik kirdi ("Kirdi: … -> Yalpiz").
- Hisob: token faqat rasmiy serverga yuboriladi. LAN va boshqa serverlarga hisob nomi oddiy ism sifatida boradi.
- Test: `net_smoke.check_lan`: e’lon eshitiladi, HTTP sahifa beriladi, LAN tezliklari qo‘llanadi, o‘yin ichidan server ochish va yopish ishlaydi.

**Cheklovlar.** Windows birinchi marta server ochilganda tarmoq ruxsatini so‘raydi: "Ruxsat berish" (xususiy tarmoq) kerak. Ba’zi mehmon/ofis Wi-Fi’lari qurilmalarni bir-biridan ajratadi (AP isolation): u yerda LAN o‘yin ishlamaydi. Brauzerda server ochib bo‘lmaydi, server faqat kompyuterdagi o‘yindan ochiladi.

## Markaz rejimi tempi: 1-bosqich (foydalanuvchi talabi, 2026-12-12)

**Talab.** Markaz rejimida raundlarning ~85% i bir jamoaning to‘liq qirilishi (wipe) bilan tugaydi, zona deyarli rol o‘ynamaydi. Maqsad: wipe ulushi ≤70%. Har bir qadam avval reja, keyin tasdiq bilan qilinadi.

**Sinab ko‘rilganlar** (24 match, daraja 2, bir xil seed’lar, `tools/bot_arena.gd` tempo ko‘rsatkichlari):
- **A, markazga pana** (4 quti + 4 devor): wipe 88–90%. Foyda yo‘q, chunki o‘limlarning ~70% i maydongacha, yo‘llarda bo‘ladi. Kodi olib tashlandi; patch repodan tashqarida saqlangan.
- **B, qisqaroq raund** (50 s, 22 ochko, sweep 8 s): wipe 78%, lekin raqibsiz yutishlar ko‘paydi. Qaytarildi.
- **C, qayta tug‘ilish** (tanlandi):

| Variant | Raund | Wipe | O‘rtacha raund | Zona ochko yig‘adi | Raqibsiz yutish | Tomonlar |
|---|---|---|---|---|---|---|
| Respawn yo‘q (boshlang‘ich) | 177 | **89%** | 41.6 s | 10.0 s | 7 | 98–79 |
| Respawn 6 s | 181 | 39% | 64.7 s | 16.8 s | 14 | 81–98 |
| **Respawn 10 s** | 176 | **27%** | 66.4 s | 19.6 s | 17 | 86–89 |
| Respawn 14 s | 184 | 16% | 66.1 s | 20.0 s | 28 | 94–89 |
| Respawn 10 s + pana | 182 | 26% | 66.2 s | 18.7 s | 15 | 81–100 |

**Bajarildi (C).**
- Markaz rejimida har bir o‘yinchi va bot raundda **bitta qo‘shimcha jon** oladi: yiqilgandan 10 s keyin (`game.RESPAWN_DELAY`, `game.respawn_delay`) o‘z bazasida qaytadi. Ikkinchi marta yiqilsa, raund oxirigacha chiqib ketadi. Raund tugashiga 12 s dan kam qolganda yoki sweep boshlangan bo‘lsa, qaytish bo‘lmaydi.
- Asosiy qurol yiqilgan joyda qoladi. O‘yinchi pistolet, qolgan utility va zirh bilan qaytadi, raund o‘rtasida xarid yo‘q.
- **Wipe** endi "tirik ham, qaytishni kutayotgan ham yo‘q" degani; faqat shunda sweep boshlanadi.
- Ekran: o‘lgan o‘yinchida "Bazada qaytish: N s", keyin "Bu raundda boshqa jon yo‘q". Tab jadvalida "qaytadi N s".
- Onlayn: qaytishni server qiladi va inson o‘yinchiga joy (`s_place`) hamda jihoz (`s_loadout`) yuboradi. Klient o‘z o‘yinchisini `reset_at_base` bilan tiriltiradi. Protokol 6.
- Suv yadrosi rejimi o‘zgarmadi.
- `bot_arena --respawn=N` kechikishni o‘zgartiradi, `0` uni o‘chiradi. Natijada `tempo.respawns` soni ham chiqadi (10 s da raundiga ~8 ta).
- Test: `gameplay_smoke.check_capture_respawn`. Hamma testlar o‘tadi.

**Respawndan keyin qolgan muammolar.**
- Raundlar deyarli to‘liq 70 s davom etardi (66 s), 55% i vaqt tugaganda ochko bilan hal bo‘lardi.
- Raqibsiz yutishlar 7 dan 17 ga ko‘paydi.

**2-qadam: raund uzunligi, ochko maqsadi va "sekin markaz"** (respawn 10 s; 1- va 2-to‘plam: 24 tadan har xil xarita, `measure.sh` `BASE=24`).

| Variant | Wipe | O‘rtacha raund | Raqibsiz yutish | Tomonlar |
|---|---|---|---|---|
| 70 s / 30 | 23% | 66.1 s | 15 | 80–96 |
| 60 s / 26 | 9% | 57.7 s | 16 | 92–73 |
| 55 s / 24 | 5% | 52.2 s | 21 | 68–101 |
| 55 s / 20 | 1% | 51.5 s | 35 | 91–86 |
| 50 s / 20 | 4% | 47.4 s | 31 | 82–87 |
| 60 s / 26 + sekin 0.5 | 7% | 57.7 s | 24 | 78–103 |
| **60 s / 26 + sekin 0.25** | 7% | 58.6 s | **9** | 81–87 |
| 60 s / 26, 2-to‘plam | 7% | 57.8 s | 19 | 71–91 |
| **60 s / 26 + sekin 0.25, 2-to‘plam** | 9% | 59.0 s | **10** | 81–91 |
| Yangi standart, kalitsiz | 7% | 58.7 s | 11 | 83–107 |

Faqat raundni qisqartirish raqibsiz yutishlarni ko‘paytirardi: zonani birinchi egallagan jamoa raqib qaytguncha ochkoni yig‘ib olardi. Bir xil sozlamada ham tomonlar natijasi 86–89 dan 80–96 gacha tebranadi, ya‘ni bitta 24 matchlik o‘lchovda shovqin katta.

**Bajarildi (foydalanuvchi "Standart qil" dedi).**
- Markaz raundi 60 s (`ROUND_TIME`), g‘alaba uchun 26 ochko (`TARGET_SCORE`).
- **Sekin markaz** (`LONELY_RATE` 0.25, `game.lonely_factor`). Zona ochko yig‘ish tezligi raqibning tirik o‘yinchilari ulushiga bog‘liq: 5 tasi ham tirik bo‘lsa to‘liq tezlik, hammasi yiqilib qaytishni kutayotgan bo‘lsa chorak tezlik.
  - Raqiblarning ko‘pi (3 va undan ko‘pi) yiqilgan bo‘lsa, HUD markaz yozuviga "· SEKIN" qo‘shiladi.
- Onlayn: raund uzunligi, maqsad va sekinlik koeffitsienti `s_match` orqali serverdan keladi. Protokol 7.
- Sinov kalitlari: `bot_arena --round=N --target=N --lonely=X`.
- Test: `gameplay_smoke.check_lonely_scoring`.

**Ochiq savol.** Raundlarning ~80% i vaqt tugaganda ochko bilan hal bo‘ladi. Buni haqiqiy o‘yinda o‘ynab, his qilib ko‘rish kerak.

## 2-bosqich: botlarning panel va ko‘prikda qotib qolishi (foydalanuvchi talabi, 2026-12-14)

**Talab.** Buklash buyrug‘ini olgan botlar ko‘pincha 25 s ichida yetib bormay, `timeout` bilan qaytadi (oxirgi hisobot 7/149). Avval sababini o‘lchash, keyin tuzatish.

**O‘lchov** (`bot_arena` endi har bir timeout tafsilotini `FOLD FAIL` qatorida yozadi: masofa, balandlik, qolgan yo‘l, bot qaysi harakatda qancha turgan). 33 ta timeout uch guruhga bo‘lindi:
- **Ko‘prik ostida qotish, 20 ta.** Ko‘prik ikki qo‘shni katak chegarasida turadi, qiyaliklari esa katak markazidan o‘tib ketadi. Shuning uchun katakning yo‘l nuqtasi qiyalik ustiga tushadi (yerdan 1.5 m). Bot bu nuqtaga yon ko‘chadan kelsa, qiyalikning yon devoriga tiraladi. Yana ikkita kichik xato bor edi: `route_to_waypoint` yaqin maqsadga, ko‘prik ustidagisiga ham, to‘g‘ri chiziq bilan borardi; marshrutning birinchi nuqtasini tashlash qoidasi ham shunday qilardi.
- **Yiqilgan bot buyrug‘i, 4 ta.** Bot yiqilsa, buklash buyrug‘i unda qolardi. `plan_folds` esa bitta buyruq ochiq turganda yangisini bermaydi: Suv yadrosida jamoa shu raundda boshqa panel buklamay qolardi.
- **Juda uzoq topshiriq, 4 ta.** 78–114 m yo‘l 25 s ga sig‘masdi.

**Bajarildi.**
- **Ko‘prik qiyaligi etagi.** Har bir qiyalik etagiga yerda alohida yo‘l nuqtasi qo‘shildi (`street_layout.add_ramp_feet`, `ramp_feet`): katak → etak → ko‘prik usti. `arena.route_to_waypoint` qiyalik ostidagi katak nuqtasini tashlab o‘tadi, baland maqsadga to‘g‘ri chiziq bilan bormaydi.
  - Etaklar xarita tekshiruvidan keyin qo‘shiladi, shuning uchun seed’dan chiqadigan xarita o‘zgarmaydi (1000 seed solishtirildi). Protokol o‘zgarmadi.
- **Yiqilgan bot.** Bot yiqilganda buklash buyrug‘i bekor qilinadi (`game.knocked_out → finish_fold(actor, "fell")`), keyingi `plan_folds` uni boshqa botga beradi.
- **Uzoq topshiriq.** 50 m dan uzoq buklash buyrug‘i berilmaydi (`FOLD_MAX_ROUTE`). Kutish vaqti yo‘l uzunligidan hisoblanadi: `max(25, yo‘l / 4 + 8)` s.
- Testlar:
  - yangi `tests/bridge_fold_smoke.gd`: 111866 xaritasida bot ko‘prikka har bir qo‘shni ko‘chadan kelib buklaydi; eski kodda 10 holatdan 2 tasida qotardi;
  - `bridge_smoke.check_route_up`: ko‘prik ostidan yo‘l avval qiyalikka boradi;
  - `gameplay_smoke.check_fold_jobs`: yiqilgan bot buyrug‘i bekor bo‘ladi, uzoq topshiriq berilmaydi.

**Natija** (24 tadan match, daraja 2):

| O‘lchov | Buklash | Xato | Timeout |
|---|---|---|---|
| Markaz, eski | 170 | 13 | 12 |
| Markaz, yangi | 169 | 1 | 0 |
| Suv yadrosi, eski | 154 | 23 | 21 |
| Suv yadrosi, yangi | 158 | 1 | 0 |
| Suv yadrosi, 2-to‘plam, eski | 129 | 30 | — |
| Suv yadrosi, 2-to‘plam, yangi | 146 | 7 | 5 |

- Yangi kodda jami 473 buklashdan 5 tasi timeout (1.1%).
- Suv yadrosida hujum ulushi to‘plamdan to‘plamga keskin tebranadi:
  - 1-to‘plam: eski 65%, yangi 49%;
  - 2-to‘plam: eski 53%, yangi 61%.

  Yo‘nalish bir xil emas, ya’ni bu xaritalar shovqini.

**Qolganlar.**
- Bir holatda bot panelga 3.4 m da to‘xtaydi, buklash chegarasi esa aynan 3.4 m: yo‘l nuqtasi panelning o‘zidan 3.0 m da, botni nuqtaga 0.67 m aniqlik bilan yetgan deb hisoblaydi. Chegarani ~3.8 m qilish mumkin.
- 278165 xaritasidagi ko‘prik yonida yana ikki qotish bor, alohida tekshirish kerak.

## 3-bosqich: Yengil rejimda qirralarni silliqlash (AA) tugmasi (foydalanuvchi talabi, 2026-12-14)

**Talab.** Yengil (LOW) profilda zinapoyasimon qirralarni yo‘qotish uchun anti-aliasing (AA) yoqish/o‘chirish tugmasi.

**Avvalgi holat.** Grafika sahifasida "Qirralarni silliqlash" (MSAA) qatori bor edi, lekin uni yoqsangiz profil "Maxsus" bo‘lib qolardi, F3 esa tanlovni o‘chirib yuborardi.

**Bajarildi.**
- **F7** (`aa_toggle`, Boshqaruv sahifasida boshqa tugmaga almashtiriladi) AA ni O‘chiq ↔ oxirgi tanlangan daraja (birinchi marta 2× MSAA) o‘rtasida almashtiradi. Ekranda "Qirralarni silliqlash · 2× MSAA" / "· O‘chiq" yoziladi.
- AA profildan alohida: Yengil + AA "Yengil · AA" deb ko‘rsatiladi, F3 va Grafika profili tugmalari tanlangan AA ni saqlaydi (`preferences.aa_chosen`, `aa_level`, `set_aa`, `toggle_aa`, `profile_label`).
  - Hali AA tanlamagan o‘yinchida presetlar avvalgidek ishlaydi: Yengil — o‘chiq, To‘liq — 2×.
- Grafika sahifasidagi qator nomi "Qirralarni silliqlash (F7)".
- FXAA compatibility rendererda yo‘q, shuning uchun AA = MSAA. Standart o‘chiqligicha qoldi.
- Test: `gameplay_smoke.check_preferences` (F7, profil nomi, F3 dan keyin saqlanishi, eski konfiglar). Test `game.toggle_aa()` ni emas, `preferences.toggle_aa()` ni chaqiradi, chunki birinchisi haqiqiy `user://preferences.cfg` ga yozadi.

**Tekshiruv.**
- 75% 3D aniqlikda ham MSAA ishlaydi: o‘chiq va 2× kadrlar farqi faqat geometriya qirralarida (skrinshot farq xaritasi). Serverdagi llvmpipe 2× va 4× ni bir xil chizadi (ehtimol faqat 4× ni qo‘llaydi).
- Tezlik (`perf_probe --preset=low`, llvmpipe, protsessorda rendering): o‘chiq 44.6 ms (p90 49.2), 2× MSAA 117.1 ms (p90 138.2). Haqiqiy GPU’da MSAA ancha arzon, lekin kuchsiz kompyuter va telefonda sezilishi mumkin. Shuning uchun standart o‘chiq.

## 4-bosqich: onlayn himoya (foydalanuvchi talabi, 2026-12-14)

**Talab.** Server klient yuborgan ma’lumotga ko‘r-ko‘rona ishonmasin: teleport, devordan o‘tish, cheksiz o‘q, tez otish va so‘rov bilan bosish (flood) to‘xtatilsin. ~150 ms kechikishdagi halol o‘yinchi esa orqaga tortilmasin.

**Avvalgi holat.** Klient o‘z o‘rnini, tezligini va o‘q sonini `c_state` da yuborar, server ularni tekshirmasdan qabul qilardi. Otish tezligi ×0.6 bo‘shliq bilan tekshirilardi, ulanishlar va so‘rovlar soni cheklanmagan edi.

**Bajarildi** (`scripts/net_guard.gd`, `net.guard`; `Net.PROTOCOL` 8).
- **Harakat.** Server o‘yinchining oxirgi qabul qilingan o‘rnini saqlaydi.
  - Tezlik byudjeti: 9.6 m/s, uzilishdan keyin 2 soniyagacha yig‘iladi, ustiga +2 m bo‘shliq. Granata yoki zarba itarsa, byudjet ko‘payadi.
  - Devor tekshiruvi: tana o‘qi bo‘ylab nur (1-qatlam). Qisqa qadam (< 1.5 m) burchakni kesib o‘tsa, L shaklidagi ikki yo‘ldan biri ochiq bo‘lsa yetarli.
  - Uchish: polsiz holda 1.7 m dan baland yoki 2.2 s dan uzoq havoda bo‘lish.
  - Rad etilgan o‘rinda server o‘yinchini oxirgi to‘g‘ri joyga qaytaradi (`s_place`). Keyingi 0.8 s ichida yo‘lda kelayotgan eski paketlar jimgina tashlanadi.
  - Server o‘yinchini o‘zi joylashtirganda (`reset_at_base`, `actor.placed`), tekshiruv yangi joydan boshlanadi.
- **O‘q serverda.** Magazin va zaxira serverniki (`actor.magazines`), klient yuborgan son qabul qilinmaydi.
  - Qayta o‘qlashni klient boshlaydi (`c_state` da `reload_in`), server o‘z taymerini qo‘yadi (qurol vaqtining 80%).
  - Bo‘sh magazindan yoki qayta o‘qlash paytidagi otish rad etiladi, klientga serverning soni yuboriladi (`s_loadout`).
- **Otish tezligi.** Har qurol uchun 3 ta o‘q zaxirasi bo‘lgan "chelak" (`1 / interval` tezlikda to‘ladi). Pichoq alohida, 0.28 s.
- **Ulanishlar va so‘rovlar.**
  - Salomlashmagan ulanishlar 16 tadan oshmaydi.
  - Ishonchli so‘rovlar (otish, xarid, `zc_ping` va boshqalar): 30/s, birdaniga 60 tagacha.
  - Holat paketlari: 75/s, 150 tagacha.
  - Oshib ketsa, ulanish uziladi.
- **Shubha ballari.** Har rad etilgan da’vo ball qo‘shadi (harakat 1, bo‘sh magazin 1, tez otish 0.5). Ball har 6 s da 1 tadan kamayadi.
  - 8 ga yetsa, o‘yinchi chiqariladi: "Server sizni chiqarib yubordi: noto‘g‘ri o‘yin ma’lumotlari (sabab)".
  - Server logiga nom, IP va sabab yoziladi ("Shubhali: …", "Chiqarib yuborildi: …").
  - Bitta xato faqat o‘yinchini orqaga qaytaradi.
- **Kechikish sinovi.** `-- --net-lag=150` klientning so‘rovlarini 150 ms (holat paketlarini ±50 ms) kechiktiradi. Paketlar tartibi saqlanadi, chunki WebSocket TCP ustida ishlaydi.

**Bir IP dan 3 ta ulanish chegarasi qilinmadi.** Server nginx/Cloudflare ortida, shuning uchun hamma ulanish 127.0.0.1 dan keladi. Bunday chegara hamma o‘yinchini birga bloklab qo‘yadi. Uning o‘rniga salomlashmagan ulanishlar soni cheklandi. Haqiqiy IP bo‘yicha chegarani nginx da `limit_conn` bilan qo‘yish mumkin (server o‘zgarishi, alohida rozilik kerak).

**Testlar** (`tests/net_smoke.gd`, haqiqiy server jarayoni bilan):
- `check_honest_lag`: 150 ms ± 50 ms kechikish, 10 s yugurish (sprint), sakrash, 14 marta burilish va 1 soniyalik uzilish. Natija: 0 ta tuzatish, ulanish uzilmadi (4 ta ketma-ket ishga tushirishda ham).
- `check_impossible_moves`: 40 m teleport va devor orqasidagi joyga sakrash — ikkalasi rad etildi, o‘yinchi qaytarildi.
- `check_empty_magazine`: magazindan ortiq otish rad etildi, klientning soni 0 ga tenglashtirildi, o‘yinchi chiqarilmadi.
- `check_pending_cap`: 20 ta jim ulanishdan kamida 4 tasi rad etildi.
- `check_flood`: 200 ta so‘rov yuborgan klient uzildi.
- Test klienti `--fixed-fps 60` da real vaqtdan tez ishlamasligi uchun har kadrni real vaqtga moslaydi (server tezlikni real vaqt bo‘yicha o‘lchaydi).

**Qamrovdan tashqari:** devor orqasini ko‘rish (snapshotlarni kesish), aimbot.

## 6-bosqich: imzo, Windows yangilanishi va mayda ishlar (foydalanuvchi talabi, 2026-12-14)

**Qarorlar.**
- **Imzo:** B varianti. Hozircha imzolanmaydi: sertifikat pullik, o‘z-o‘zini imzolash esa SmartScreen’ga yordam bermaydi. Uning o‘rniga saytdagi ko‘rsatma yangilandi.
- **Windows sinovi:** foydalanuvchi o‘zi Windows 11 da sinaydi. Serverga wine o‘rnatilmaydi.

**Bajarildi.**
- **`.exe` ikonkasi va versiyasi.** `export_presets.cfg` da `application/modify_resources=true`, versiya `0.17.0.0` (avval 0.11).
  - Godot 4.7 buni rcedit’siz bajaradi. Tekshirildi: eksport qilingan `.exe` ichidagi 6 ta RT_ICON tasviri `tools/installer/icon.ico` bilan bir xil, VERSIONINFO da `0.17.0.0` va "Karton Shahar" yozilgan.
- **Versiya tekshiruvi.** `tools/release.sh` endi to‘rt joyni solishtiradi: `game.VERSION`, `project.godot` `config/version`, `release.json` va Windows presetidagi `file_version`/`product_version` (`X.Y.0.0`). Biri boshqacha bo‘lsa, reliz boshlanmaydi.
- **O‘rnatuvchi** (`windows.nsi`):
  - o‘rnatish va o‘chirish `KartonShahar.exe.old` ni ham o‘chiradi (aks holda papka qolib ketardi);
  - o‘chirish `%APPDATA%\Godot\app_userdata\Karton Shahar\update` ni ham o‘chiradi, sozlamalar esa qoladi.
- **`-- --update-now`** (`updater.install_when_ready`): yuklab bo‘lingach, yangilanish o‘zi o‘rnatiladi, xuddi menyu qatori bosilgandek. Faqat sinov uchun.
- **Sayt** (`site/index.html`):
  - Windows kartochkasida brauzerning "Saqlash" (Keep) qadami qo‘shildi.
  - "Windows noma’lum nashriyotchi deydi" savoli kengaytirildi: brauzer ogohlantirishi, SmartScreen, Smart App Control (unda chetlab o‘tish tugmasi yo‘q, shuning uchun /play taklif qilinadi), antivirus va PowerShell’dagi `Get-FileHash`.
  - "Yangilanishni qanday olaman?" javobi o‘yin ichidagi avtomatik yangilanishga moslab yozildi.

**Tekshiruv.**
- Linux’da yangilanish zanjiri to‘liq sinaldi. Bu Windows bilan bir xil "nom almashtirish" yo‘li. Bosqichlar:
  1. 0.17 build mahalliy `version.json` (0.99) ni o‘qidi, haqiqatan 0.99 deb yig‘ilgan zipni yukladi va SHA-256 ni tekshirdi.
  2. Faylni almashtirdi (md5 yangi build bilan bir xil) va qayta ishga tushdi.
  3. Yangi jarayon `.old` ni o‘chirdi, yangilanishni qayta taklif qilmadi va `update` papkasini tozaladi.
- `makensis` o‘rnatuvchini xatosiz yig‘di.
- Windows’ning o‘zidagi sinov qadamlari `reports/windows_sinov.md` da. Sinov to‘plami: `build/windows_sinov.zip`.
