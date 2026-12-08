#!/usr/bin/env python3
"""Parallel cross-entropy-method training of the team strategy MLP (data/bot_weights.json).

Each generation samples candidates around the current mean (starting from the saved weights). Every
candidate plays the same set of matches (common random numbers): core and capture, both sides, a
different map per match, with --weights=<candidate> on the MLP side against the plain utility AI.
Fitness is the round win margin (mlp - plain) / rounds. Godot runs in several processes at once.

python3 tools/train_parallel.py --minutes=25 --population=8 --jobs=7 --out=/abs/dir
python3 tools/train_parallel.py --validate=/abs/new.json --against=data/bot_weights.json --matches=12
python3 tools/train_parallel.py --target=action --start=/abs/cloned.json --sigma=0.05 --minutes=25 --out=/abs/dir
(--target=action: candidates play with --action=<file>, both sides use the same team strategy.)
Resume after a crash: --start=<out>/mean.json --first-generation=<last saved generation + 1>.
Nothing is written to data/ ; copy the result there after validation.
"""
import argparse
import concurrent.futures as futures
import json
import os
import random
import subprocess
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get("GODOT", os.path.expanduser(
    "~/.steam/steam/steamapps/common/Godot Engine/godot.x11.opt.tools.64"))


TARGET = {"flag": "weights", "start": os.path.join(ROOT, "data", "bot_weights.json"), "shape": (16, 20, 4)}


def play(weights_path, mode, offset, matches, rounds):
    command = [GODOT, "--headless", "--path", ROOT, "--fixed-fps", "60", "--script", "res://tools/bot_arena.gd",
               "--", f"--matches={matches}", f"--offset={offset}", f"--mode={mode}", "--level=2",
               f"--rounds={rounds}", f"--{TARGET['flag']}={weights_path}"]
    output = subprocess.run(command, capture_output=True, text=True, timeout=1800).stdout
    for line in output.splitlines():
        if line.startswith("BOT ARENA "):
            return json.loads(line[len("BOT ARENA "):])
    raise RuntimeError("no report from bot_arena:\n" + output[-2000:])


def save(path, weights, meta):
    data = dict(meta)
    inputs, hidden, outputs = TARGET["shape"]
    data.update({"inputs": inputs, "hidden": hidden, "outputs": outputs, "weights": weights})
    with open(path, "w") as handle:
        json.dump(data, handle)


def evaluate(pool, paths, schedule, rounds):
    """Returns per path: [mlp, plain, rounds] summed over the schedule of (mode, offset)."""
    jobs = {}
    for path in paths:
        for mode, offset in schedule:
            jobs[pool.submit(play, path, mode, offset, 1, rounds)] = path
    totals = {path: [0, 0, 0] for path in paths}
    for job in futures.as_completed(jobs):
        report = job.result()
        total = totals[jobs[job]]
        total[0] += report["mlp"]
        total[1] += report["plain"]
        total[2] += report["rounds"]
    return totals


def train(args):
    os.makedirs(args.out, exist_ok=True)
    with open(args.start or TARGET["start"]) as handle:
        start = json.load(handle)
    mean = list(start["weights"])
    # Resuming: continue with the saved spread instead of jumping back to the initial sigma.
    sigma = list(start["sigma"]) if args.first_generation > 0 and "sigma" in start else [args.sigma] * len(mean)
    rng = random.Random(args.seed)
    elite = max(2, int(args.population * 0.25))
    deadline = time.time() + args.minutes * 60
    history = list(start.get("history", [])) if args.first_generation > 0 else []
    generation = args.first_generation
    with futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        while time.time() < deadline:
            began = time.time()
            # Same matches for every candidate this generation: core and capture, both sides, new maps.
            pairs = max(1, args.per_generation // 2)
            base = 1000 + generation * pairs
            schedule = [(mode, base + i) for mode in ("core", "capture") for i in range(pairs)]
            candidates = [mean[:]]  # the current mean competes too, so a bad generation cannot drift far
            for _ in range(args.population - 1):
                candidates.append([m + s * rng.gauss(0, 1) for m, s in zip(mean, sigma)])
            paths = []
            for index, weights in enumerate(candidates):
                path = os.path.join(args.out, f"g{generation:02d}_c{index}.json")
                save(path, weights, {})
                paths.append(path)
            totals = evaluate(pool, paths, schedule, args.rounds)
            scored = sorted((((t[0] - t[1]) / max(1, t[2]), paths.index(p)) for p, t in totals.items()), reverse=True)
            chosen = [candidates[i] for _, i in scored[:elite]]
            for k in range(len(mean)):
                values = [c[k] for c in chosen]
                mean[k] = sum(values) / len(values)
                spread = sum((v - mean[k]) ** 2 for v in values) / len(values)
                sigma[k] = max(spread ** 0.5, 0.03)
            fitness = [round(f, 3) for f, _ in scored]
            mean_rank = [rank for rank, (_, i) in enumerate(scored) if i == 0][0]
            history.append({"generation": generation, "fitness": fitness, "old_mean_rank": mean_rank,
                            "seconds": round(time.time() - began)})
            print(f"generation {generation}: fitness {fitness} (previous mean ranked {mean_rank + 1}), "
                  f"{time.time() - began:.0f} s", flush=True)
            save(os.path.join(args.out, "mean.json"), mean,
                 {"generation": generation, "method": "cem-parallel", "history": history, "sigma": sigma})
            generation += 1
    print("saved", os.path.join(args.out, "mean.json"))


def validate(args):
    paths = [os.path.abspath(args.validate), os.path.abspath(args.against)]
    schedule = [(mode, 500 + i) for mode in ("core", "capture") for i in range(args.matches)]
    with futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        totals = evaluate(pool, paths, schedule, args.rounds)
    for path in paths:
        mlp, plain, rounds = totals[path]
        share = mlp / max(1, mlp + plain)
        error = (share * (1 - share) / max(1, mlp + plain)) ** 0.5
        print(f"{os.path.basename(path)}: mlp {mlp} plain {plain} rounds {rounds} "
              f"share {share:.3f} ± {error:.3f}", flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--minutes", type=float, default=25)
    parser.add_argument("--population", type=int, default=8)
    parser.add_argument("--jobs", type=int, default=7)
    parser.add_argument("--rounds", type=int, default=6)
    parser.add_argument("--sigma", type=float, default=0.15)
    parser.add_argument("--seed", type=int, default=11)
    parser.add_argument("--out", default="/tmp/karton_training")
    parser.add_argument("--validate")
    parser.add_argument("--against", default=os.path.join(ROOT, "data", "bot_weights.json"))
    parser.add_argument("--matches", type=int, default=12)
    parser.add_argument("--target", choices=["strategy", "action"], default="strategy",
                        help="strategy: team MLP (data/bot_weights.json); action: per-bot action network")
    parser.add_argument("--per-generation", dest="per_generation", type=int, default=4,
                        help="matches each candidate plays per generation (half core, half capture)")
    parser.add_argument("--first-generation", dest="first_generation", type=int, default=0,
                        help="resume: number of the next generation (new maps; history and sigma from --start)")
    parser.add_argument("--start", help="weights to start from (default: the target's file in data/)")
    args = parser.parse_args()
    if args.target == "action":
        TARGET.update({"flag": "action", "start": os.path.join(ROOT, "data", "action_weights.json"),
                       "shape": (25, 24, 8)})
    if args.validate:
        validate(args)
    else:
        train(args)


if __name__ == "__main__":
    main()
