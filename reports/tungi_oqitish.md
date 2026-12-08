# Tungi o‘qitish hisoboti (action_net, self-play)

## Tayyorlov
- Server: x86_64, 4 yadro, 23 GB RAM, diskda 14 GB bo‘sh.
- Boshlanish: 2026-12-05 18:51 UTC. O‘qitish tmux `train` sessiyasida 18:52 UTC da boshlandi (`--minutes=500`).
- Smoke test: 1 avlod 6 s da o‘tdi; `bot_smoke` 0 xato (10 raund, 10 s).
- Parametrlar: `--sigma=0.05 --population=8 --rounds=6 --per-generation=16 --jobs=4`.

## To‘xtatilgan xizmatlar (tiklash: `~/overnight_restore.sh`)
- docker konteynerlari: odysseus-odysseus-1, odysseus-chromadb-1, odysseus-searxng-1, odysseus-ntfy-1
- systemd: ollama.service, ai-voice.service, nginx.service
- Tegilmagan (tizim yoki noaniq): docker/containerd daemoni, ssh, tailscaled, zerotop-agent, Oracle agentlari, cron, snapd, systemd-*.

## Kuzatuv jurnali
| Vaqt (UTC) | Avlod | Eng yaxshi fitness | Oldingi o‘rtacha o‘rni | Izoh |
|---|---|---|---|---|
| 18:58 | 0 | 0.158 | 8/8 | 1-avlod 369 s (~6 daq) — 15 daqiqadan kam, shuning uchun --per-generation=16 qoldirildi |
| 19:23 | 3 | 0.083 | 4/8 | ishlayapti, xato yo‘q; ~6,5 daq/avlod; disk 71%, RAM 19 GB bo‘sh |
| 19:48 | 7 | 0.188 | 2/8 | ishlayapti, xato yo‘q |
| 03:40 | 72 (oxirgi) | 0.104 | 4/8 | o‘qitish 03:09 da `--minutes` tugagani uchun o‘zi to‘xtadi, xato yo‘q |

**Muammo:** 19:48 dan keyin mening kuzatuv sessiyam taxminan 8 soat uyg‘onmadi. Shu sababli 19:48 dan 03:40 gacha oraliq tekshiruvlar yozilmagan. O‘qitishning o‘ziga bu ta’sir qilmadi: tmux’da to‘liq ishladi, logda `Traceback`/`RuntimeError` yo‘q, `mean.json` saqlangan.

## Natijalar
- O‘qitish: 2026-12-05 18:52 → 2026-12-06 03:09 UTC (500 daqiqa).
- Avlodlar: 73 (0–72), o‘rtacha **6,9 daq/avlod** (8 nomzod × 96 raund).
- Fitness trendi (12 avlodlik bloklar bo‘yicha o‘rtacha):

| Avlodlar | Eng yaxshi | Populyatsiya o‘rtachasi | Oldingi o‘rtachaning o‘rni |
|---|---|---|---|
| 0–11 | 0.151 | 0.007 | 5.50 |
| 12–23 | 0.148 | 0.009 | 5.50 |
| 24–35 | 0.124 | −0.010 | 3.25 |
| 36–47 | 0.145 | 0.007 | 4.50 |
| 48–59 | 0.146 | −0.011 | 4.67 |
| 60–72 | 0.140 | −0.002 | 4.08 |

Trend tekis. Populyatsiya o‘rtachasi butun tun davomida ≈ 0 da qoldi, demak sezilarli o‘sish bo‘lmagan.

## Validatsiya (yangi xaritalar, qoida botlariga qarshi, 24 o‘yin × 6 raund)
| Tarmoq | MLP g‘alabalari | Qoida g‘alabalari | Raund | Ulush |
|---|---|---|---|---|
| overnight_out/mean.json (o‘qitilgan) | 151 | 136 | 288 | 0.526 ± 0.029 |
| data/action_weights.json (klon) | 152 | 133 | 285 | 0.533 ± 0.030 |

Farq: **−0.007** (talab ≥ 0.06).

## Qaror
**O‘lchanadigan yutuq yo‘q.** `data/action_weights_tuned.json` yozilmadi. Natija faqat `overnight_out/mean.json` da qoldi. `data/action_weights.json` o‘zgartirilmadi.

## Xizmatlar
- 03:46 UTC da `~/overnight_restore.sh` ishga tushirildi.
- ollama, ai-voice, nginx: `active`.
- 4 ta odysseus konteyneri: `Up` (searxng: healthy).
- Hammasi tiklandi.

## Kuzatishlar
- Har bir avlodda fitness tarqalishi ±0.15–0.2. Bu bir nomzod uchun 96 raund shovqiniga mos keladi. Shu sababli `sigma=0.05` bilan qilingan qadamlar shovqin ichida yo‘qolgan bo‘lishi mumkin.
- Keyingi urinish uchun: har avlodda nomzodlar kamroq, raundlar ko‘proq (masalan `--population=6 --per-generation=48`), yoki fitness boshqacha tanlansin (masalan raund ulushi o‘rniga uzoqroq seriya).
