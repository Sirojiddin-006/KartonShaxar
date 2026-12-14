# Windows 11 da sinov: o‘rnatuvchi, .exe ikonkasi va o‘yin ichidagi yangilanish (6-bosqich, 2026-12-14)

Sinov to‘plami serverda `build/windows_sinov.zip` (≈71 MB) da. U gitga kirmaydi, qayta yig‘ish yo‘li quyida.

To‘plam ichida:
- `KartonShahar-0.17-windows-setup.exe`: yangi o‘rnatuvchi (ikonka va versiya `.exe` ichida, o‘chirish `.old` faylini ham o‘chiradi);
- `sinov-sayt/`: yangilanish sinovi uchun "sayt":
  - `version.json`: 0.99 versiyasi;
  - `KartonShahar-0.99-windows.zip`: haqiqatan 0.99 deb yig‘ilgan o‘yin;
  - `serve.ps1`: uni `http://localhost:8765` da beradigan kichik server.

Sinov haqiqiy `game.ziro.uz` ga tegmaydi.

## 0. To‘plamni olish

Windows kompyuterda PowerShell oching:

```powershell
scp ubuntu@<server>:/home/ubuntu/karton/game/build/windows_sinov.zip $HOME\Downloads\
```

Keyin uni Explorer’da oching va "Hammasini chiqarish" (Extract all) ni tanlang.

## 1. O‘rnatish (SmartScreen va ikonka)

1. `KartonShahar-0.17-windows-setup.exe` ni ishga tushiring. SmartScreen chiqsa, **More info → Run anyway** ni bosing. Saytdagi ko‘rsatma ham shu.
   - Yozib qo‘ying: ogohlantirish chiqdimi, matni qanday edi. Smart App Control blokladimi?
2. O‘rnatuvchini oxirigacha o‘tkazing.
   - O‘yin `%LOCALAPPDATA%\Programs\Karton Shahar` ga o‘rnatiladi.
   - Ish stolida "Karton shahar" yorlig‘i paydo bo‘lishi kerak.
3. **Ikonka:** Explorer’da `%LOCALAPPDATA%\Programs\Karton Shahar` papkasini oching.
   - `KartonShahar.exe` faylida Godot ikonkasi emas, Karton shahar ikonkasi bo‘lishi kerak.
   - O‘yinni ochganda vazifalar panelidagi (taskbar) ikonka ham shunday bo‘lishi kerak.
4. **Versiya:** `KartonShahar.exe` → o‘ng tugma → **Properties → Details**. Quyidagilar ko‘rinishi kerak:
   - File version va Product version: `0.17.0.0`;
   - Product name: `Karton Shahar`.
5. O‘yinni oching. Bosh menyu sarlavhasida "Mahalliy demo 0.17" yozuvi bo‘lishi kerak. Keyin o‘yinni yoping.

## 2. O‘yin ichidagi yangilanish

1. `sinov-sayt` papkasida o‘ng tugma → **Open in Terminal** ni tanlang va yozing:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\serve.ps1
   ```
   "Sinov sayti ishlayapti" yozuvi chiqadi. Bu oynani yopmang.
   - Windows Firewall so‘rasa, ruxsat bering. Faqat `localhost` ishlatiladi.
2. Ikkinchi PowerShell oynasida o‘yinni sinov sayti bilan oching:
   ```powershell
   & "$env:LOCALAPPDATA\Programs\Karton Shahar\KartonShahar.exe" -- --update-site=http://localhost:8765
   ```
3. Bosh menyuda "Yangi versiya 0.99 · yuklanmoqda N%" qatori, bir necha soniyadan keyin esa "Yangi versiya 0.99 · o‘rnatish" qatori chiqishi kerak.
   - Server oynasida `200 version.json` va `200 KartonShahar-0.99-windows.zip` qatorlari ko‘rinadi.
4. "o‘rnatish" qatorini bosing. O‘yin yopilib, o‘zi qayta ochilishi kerak.
   - Sarlavha "Mahalliy demo 0.99" bo‘lishi kerak.
   - Yangilanish qatori endi chiqmasligi kerak.
5. O‘rnatish papkasini tekshiring:
   - `KartonShahar.exe` → Properties → Details: `0.99.0.0`;
   - `KartonShahar.exe.old` fayli qayta ochilgan o‘yin tomonidan o‘chirilgan bo‘lishi kerak.
6. **Settings → Apps → Installed apps** da "Karton shahar" versiyasi 0.99 ko‘rinishi kerak.
7. Ish stolidagi yorliq bilan o‘yinni oching. U ham 0.99 ni ochishi kerak.

## 3. O‘chirish

1. **Settings → Apps → Installed apps → Karton shahar → Uninstall** ni bosing.
2. `%LOCALAPPDATA%\Programs\Karton Shahar` papkasi butunlay yo‘qolishi kerak. Ish stoli va Start menyudagi yorliqlar ham o‘chishi kerak.
3. `%APPDATA%\Godot\app_userdata\Karton Shahar\update` papkasi yo‘qolgan bo‘lishi kerak. Sozlamalar (`preferences.cfg`) esa qolishi kerak.

## Natijani yuborish

Har bir qadam uchun "ha / yo‘q" yozing. Kutilmagan oyna yoki xato chiqsa, uning skrinshotini yuboring.

Agar 2.4 qadamda o‘yin qayta ochilmasa, ikkita narsani yuboring:
- o‘rnatish papkasidagi fayllar ro‘yxati;
- `%APPDATA%\Godot\app_userdata\Karton Shahar\logs\godot.log` fayli.

## To‘plamni qayta yig‘ish (server)

1. Loyihani vaqtinchalik nusxaga ko‘chiring.
2. Nusxada `game.VERSION` ni 0.99 ga, Windows presetidagi `file_version` va `product_version` ni `0.99.0.0` ga o‘zgartiring.
3. Nusxadan `--export-release "Windows"` qiling va natijani `KartonShahar-0.99-windows.zip` ga joylang.
4. `version.json` ichidagi `update.windows` ga zip faylning `size` va `sha256` qiymatlarini yozing.
5. Asl loyihadan 0.17 ni eksport qilib, `makensis` bilan o‘rnatuvchini yig‘ing.
