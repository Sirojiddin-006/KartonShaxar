# Overnight training task (read fully before doing anything)

You are a Claude Code session on the user's server. The user is asleep for ~10 hours and has
asked you to run, watch and finish this job on your own. Talk to the user in Uzbek. Write reports
in Uzbek (`reports/tungi_oqitish.md`). The project's own `CLAUDE.md` describes the game.

## Goal

Improve the bots' neural action selection (`scripts/action_net.gd`) by self-play, then measure
honestly whether it beats the starting point.

- **Starting point:** `data/action_weights.json`. It is a behaviour clone of the hand-written
  rule scorer (99.75% agreement) and plays exactly as well as the rules.
- **Earlier attempt:** a 25-minute run on the laptop gave no measurable gain, because every
  candidate played only ~24 rounds and the noise hid any signal. Tonight each candidate plays
  ~4× more rounds.

## Hard rules

- Do not edit anything under `scripts/` or `tools/bot_arena.gd` while training runs. Every Godot
  job reloads them, so an edit would corrupt the run. You may edit `tools/train_parallel.py` only
  between runs.
- Never overwrite `data/action_weights.json`. Save results as `data/action_weights_tuned.json`.
  Turning the network on in the real game is the user's decision.
- Stop only the services listed in step 1, and restore every one of them at the end. Never stop
  `ssh`/`sshd`, `tailscaled`, networking, `systemd-*`, `cron`, `snapd`, cloud agents
  (`oracle-cloud-agent`, `google-*`, `amazon-*`) or anything this session runs on.
- No `git push`, no installs beyond `tools/overnight/setup.sh`, no changes outside this project
  folder, except `~/overnight_restore.sh` and the services you stop and restore.

## Steps

0. **Setup.** If `tools/overnight/env.sh` does not exist, run `tools/overnight/setup.sh`. Then
   `source tools/overnight/env.sh && export GODOT`. Check `nproc`, `free -g` and `uname -m`.

1. **Pause the user's services.** The user asked for this so training gets the whole CPU.
   - Inventory what is running: `systemctl list-units --type=service --state=running`,
     `docker ps` (if docker exists), `pm2 ls` (if pm2 exists) and `crontab -l`.
   - Stop only application services: docker containers, pm2 apps, and non-system systemd units
     such as bots, web apps or databases installed for them.
   - Before stopping anything, write the exact restart commands into `~/overnight_restore.sh`
     (for example `docker start <ids>`, `pm2 resurrect` after `pm2 save`, `sudo systemctl start <unit>`).
   - Write the list into the report.
   - If you are unsure whether something is an application or part of the system, leave it running.

2. **Smoke test.** This must print a generation line within a couple of minutes:
   ```
   python3 tools/train_parallel.py --target=action --minutes=0.01 --population=2 --rounds=1 --jobs=4 --out=/tmp/smoke
   ```
   Also run `tools/run_tests.sh bot_smoke`.
   - Its check "Attacking bots carry the core to a site and plant it" fails about 1 run in 10
     (every round ended by a wipe before a plant). Rerun it once; two failures in a row are a real problem.
   - On this server a 10-round bot match takes ~10 s, about 4× faster than the laptop. Generations
     will be short, so after the first one consider `--population=12` or `--per-generation=24`:
     more rounds per candidate means less noise. Keep each generation under ~40 min.

3. **Start training in tmux.** The run must end with ≥ 60 minutes to spare for validation and
   restoring services. If you start at T, set `--minutes` ≈ (8.5 h − elapsed setup time):
   ```
   tmux new -d -s train "cd $PWD && GODOT=$GODOT python3 tools/train_parallel.py --target=action \
     --start=data/action_weights.json --sigma=0.05 --population=8 --rounds=6 --per-generation=16 \
     --jobs=$(nproc) --minutes=480 --out=$PWD/overnight_out 2>&1 | tee -a overnight_out/train.log"
   ```
   Create `overnight_out/` first.
   - A generation should take 20–40 min. If the first one takes over 50 min (slow CPU), restart
     with `--per-generation=12`.
   - If it takes under 15 min, keep 16. More generations are good.

4. **Watch it.** Check every ~20–30 min, using `/loop` or a wakeup.
   - What to check: `tmux` session alive, new `generation N:` lines in `overnight_out/train.log`,
     no `Traceback`/`RuntimeError`, disk (`df -h`), memory, load.
   - Append one line per check to `reports/tungi_oqitish.md`: time, generation, best fitness,
     where the previous mean ranked.
   - **If it crashed:** restart from the last saved state with new maps:
     `--start=overnight_out/mean.json --first-generation=<generation in mean.json + 1>`, the same
     other flags, and a shorter `--minutes`.
   - The fitness numbers are noisy: one bad generation means nothing. Do not stop early because of
     them.

5. **Validate.** Do this when training ends or when ~60 min are left (kill it in that case; the
   last `mean.json` is kept). Validation uses held-out maps and compares both networks against the
   rule bots:
   ```
   python3 tools/train_parallel.py --target=action --validate=$PWD/overnight_out/mean.json \
     --against=$PWD/data/action_weights.json --matches=24 --rounds=6 --jobs=$(nproc)
   ```
   - **Clear gain:** the tuned share minus the clone's share is ≥ 0.06 (about two standard errors
     on ~290 rounds each). Then copy `overnight_out/mean.json` to `data/action_weights_tuned.json`.
   - **Otherwise:** say plainly that there was no measurable gain, and keep the file only in
     `overnight_out/`.

6. **Restore services.** Run `~/overnight_restore.sh`. Then check that everything from step 1 is
   running again (`systemctl status`, `docker ps`, `pm2 ls`) and write the result into the report.

7. **Final report** (`reports/tungi_oqitish.md`, in Uzbek, short). Include:
   - when the job started and ended;
   - the number of generations and the minutes per generation;
   - the fitness trend;
   - the validation table (shares ± error for both networks);
   - the decision (`action_weights_tuned.json` written or not);
   - the services that were stopped and restored, and any problems.

   Leave the tmux session and all files in place.
