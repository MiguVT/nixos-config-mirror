# EasyEffects state seed

EasyEffects has no NixOS/Home Manager module and keeps its live chain in
**mutable** INI files under `~/.config/easyeffects/db/`, which it rewrites
every time it exits. That makes them impossible to manage as read-only
`home.file` symlinks — the app could not save anything.

So this directory holds the tuned **baseline**, and
`modules/apps/audio.nix` seeds it from a home-manager activation:

- one file at a time,
- only if that file does not exist yet,
- with mode `0644` so EasyEffects can keep writing to it.

Consequences:

- A fresh install comes up with the tuned chain (DeepFilterNet at 30 dB with
  no post-filter, the mic chain, a 2x limiter as the only output stage).
- Normal GUI edits are never overwritten; delete a single file to have just
  that one restored on the next `nh os switch`.
- These copies go stale as soon as you tune something in the GUI. That is
  expected — refresh them deliberately, see below.

## Refreshing the baseline after tuning

```bash
cp ~/.config/easyeffects/db/*rc /etc/nixos/modules/apps/easyeffects-db/
git -C /etc/nixos add modules/apps/easyeffects-db
git -C /etc/nixos commit -m "chore(audio): refresh EasyEffects baseline"
nh os switch   # no-op for the current user, only affects fresh state dirs
```

`db/*rc` matches every state file (they all end in `rc`), including
`easyeffectsrc` with the active plugin chain.

## What is in here

| File | Contents |
| --- | --- |
| `easyeffectsrc` | active chain per stream, selected devices, window size |
| `deepfilternetrc` | DeepFilterNet: attenuation limit, post-filter, threshold, bypass |
| `limiterrc` | input and output limiter (threshold, oversampling) |
| `filterrc` | 70 Hz high-pass on the mic |
| `equalizerrc` | 6-band EQ and its input gain |
| `compressorrc`, `deesserrc`, `gaterc` | voice dynamics; the gate is bypassed |
| `stereotoolsrc`, `exciterrc`, `crossfeedrc`, `rnnoiserc` | output/optional plugins, left bypassed or unused |
