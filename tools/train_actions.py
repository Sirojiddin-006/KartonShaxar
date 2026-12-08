#!/usr/bin/env python3
"""Behaviour cloning for scripts/action_net.gd: teaches the action network to pick what the rule
scorer in bot_brain.decide picks, so self-play training starts from bots that already play sensibly.

Samples come from bot_arena --record=/abs/samples.jsonl (one JSON object per decision:
{"x": inputs, "y": rule action, "mask": allowed actions}).

python3 tools/train_actions.py --samples=/abs/samples.jsonl --out=data/action_weights.json [--epochs=60]
"""
import argparse
import json

import numpy as np

INPUTS, HIDDEN, OUTPUTS = 25, 24, 8


def load(path):
    xs, ys, masks = [], [], []
    with open(path) as handle:
        for line in handle:
            row = json.loads(line)
            xs.append(row["x"])
            ys.append(row["y"])
            masks.append(row["mask"])
    return np.array(xs, np.float32), np.array(ys, np.int64), np.array(masks, bool)


def forward(params, x, mask):
    w1, b1, w2, b2 = params
    hidden = np.tanh(x @ w1.T + b1)
    logits = hidden @ w2.T + b2
    logits = np.where(mask, logits, -1e9)
    return hidden, logits


def train(x, y, mask, epochs, rate, seed):
    rng = np.random.default_rng(seed)
    params = [rng.normal(0, 0.3, (HIDDEN, INPUTS)).astype(np.float32), np.zeros(HIDDEN, np.float32),
              rng.normal(0, 0.3, (OUTPUTS, HIDDEN)).astype(np.float32), np.zeros(OUTPUTS, np.float32)]
    moments = [np.zeros_like(p) for p in params]
    squares = [np.zeros_like(p) for p in params]
    # Rare actions (throw, trade) would be drowned by "follow": weight classes by inverse frequency.
    counts = np.bincount(y, minlength=OUTPUTS).astype(np.float32)
    class_weight = np.where(counts > 0, (counts.sum() / np.maximum(counts, 1)) ** 0.5, 0.0)
    class_weight /= class_weight[y].mean()
    step = 0
    for epoch in range(epochs):
        order = rng.permutation(len(x))
        for start in range(0, len(x), 256):
            batch = order[start:start + 256]
            xb, yb, mb = x[batch], y[batch], mask[batch]
            hidden, logits = forward(params, xb, mb)
            logits -= logits.max(axis=1, keepdims=True)
            probs = np.exp(logits)
            probs /= probs.sum(axis=1, keepdims=True)
            grad = probs.copy()
            grad[np.arange(len(yb)), yb] -= 1.0
            grad *= class_weight[yb][:, None] / len(yb)
            w1, b1, w2, b2 = params
            g_w2 = grad.T @ hidden
            g_b2 = grad.sum(axis=0)
            g_hidden = (grad @ w2) * (1 - hidden ** 2)
            g_w1 = g_hidden.T @ xb
            g_b1 = g_hidden.sum(axis=0)
            step += 1
            for p, g, m, s in zip(params, [g_w1, g_b1, g_w2, g_b2], moments, squares):
                m[:] = 0.9 * m + 0.1 * g
                s[:] = 0.999 * s + 0.001 * g * g
                p -= rate * (m / (1 - 0.9 ** step)) / (np.sqrt(s / (1 - 0.999 ** step)) + 1e-8)
        if epoch % 10 == 9 or epoch == epochs - 1:
            _, logits = forward(params, x, mask)
            accuracy = (logits.argmax(axis=1) == y).mean()
            print(f"epoch {epoch + 1}: accuracy {accuracy:.4f}", flush=True)
    return params


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--samples", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--epochs", type=int, default=60)
    parser.add_argument("--rate", type=float, default=0.003)
    parser.add_argument("--seed", type=int, default=3)
    args = parser.parse_args()
    x, y, mask = load(args.samples)
    print(f"{len(x)} samples, actions {np.bincount(y, minlength=OUTPUTS).tolist()}")
    split = int(len(x) * 0.9)
    params = train(x[:split], y[:split], mask[:split], args.epochs, args.rate, args.seed)
    _, logits = forward(params, x[split:], mask[split:])
    held = logits.argmax(axis=1) == y[split:]
    print(f"held-out accuracy {held.mean():.4f}")
    for action in range(OUTPUTS):
        chosen = y[split:] == action
        if chosen.any():
            print(f"  action {action}: {held[chosen].mean():.3f} of {chosen.sum()}")
    w1, b1, w2, b2 = params
    weights = np.concatenate([w1.ravel(), b1, w2.ravel(), b2]).astype(float).tolist()
    with open(args.out, "w") as handle:
        json.dump({"inputs": INPUTS, "hidden": HIDDEN, "outputs": OUTPUTS, "method": "behaviour-cloning",
                   "samples": len(x), "held_out_accuracy": float(held.mean()), "weights": weights}, handle)
    print("saved", args.out)


if __name__ == "__main__":
    main()
