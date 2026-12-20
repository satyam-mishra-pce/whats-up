# WhatsUp — Quiet. Without quitting.

Editable macOS film project. All inputs for both cuts are in this folder. Nothing needs to run in WhatsUp, and no network access is required after installing dependencies. Keep `source` inside a writable project folder. Output files one level up will be overwritten on a rebuild.

## Render

Tested with Apple Silicon, the macOS 26+ SDK, Xcode Swift, Python 3.15 and FFmpeg with `libx264` and `prores_videotoolbox`. Allow about 14 GB of free scratch space. From `source/`:

```sh
python3 -m venv ../.env
../.env/bin/python -m pip install -r requirements.txt
bash make.sh
bash qa.sh
```

`make.sh` runs `Score.py`, `render.sh`, then `mix.sh`. For an audio-only revision, rerun the first and last steps if `work/` still contains the picture intermediates. `qa.sh` reports stream properties, loudness and darkest frames and extracts one frame per second from each MP4. `work/` is disposable after export. Rebuild the procedural wallpaper and shadow plates only if needed with `../.env/bin/python plates.py`.

## Edit

`Film.swift` draws with Core Graphics and Core Text. SF is resolved at runtime through macOS. Scene functions use seconds and logical 1920×1080 or 1080×1920 coordinates. `frame()` maps portrait shots to the master timeline; `v` selects portrait-specific layouts. `Score.py` holds separate cue times and generates the stereo sound from scratch, including filtered air noise, motor harmonics, switch and key transients, bass, keys and a three-note sign-off. Changing timing means updating both files.

Preview individual times without encoding:

```sh
mkdir -p ../work
swiftc -O Film.swift -o ../work/camera
../work/camera main 0.5 1.8 12.08 20 27.25 38
../work/camera social 0.5 1 8 14 19
../work/camera thumb 1 0
```

The second argument is the resolution multiplier; subsequent arguments are timestamps. PNGs appear in `work`. With no timestamps the renderer writes raw BGRA video to stdout; pipe it as in `render.sh`.

| Master | Picture |
|---|---|
| 0–3.5 | Terminal sessions, fans and CPU trace |
| 3.5–7 | Anonymous processes in a reconstructed Activity Monitor |
| 7–14 | WhatsUp reveal, dolly to the tree, select next :3000 |
| 14–17.5 | Trace node via zsh to Claude Code and Herdr |
| 17.5–23.5 | Codex cargo test, Freeze at 20.00, Resume appears |
| 23.5–29 | Detached Vite server; Clean Orphan at 27.25 |
| 29–35.64 | Supported tools, menu bar popover |
| 35.64–40 | Icon, wordmark and URL |

Portrait is a dedicated 20-second edit ending on Freeze and the sign-off, without the orphan and compatibility sequence.

## Footage and simulations

`1`, `2`, `build3`, `build4` and `ports` are isolated ScreenCaptureKit window images of the WhatsUp debug demo, based on revision `ca1eb85`. `pop.png` and `icon.png` come from the provided WhatsUp docs assets. The inspector is reframed and condensed for legibility. The opening terminal, Activity Monitor rows, cursor choreography, CPU trace after freezing, and port removal are illustrations, not measurements. The project uses no real shell history, live process list, recorded voices or stock audio.

Optional recapture only: run `python3 capture.py /path/to/whats-up` from here. This makes a new copy in `../work/demo-copy` and adjusts only that copy’s debug screenshot harness. From that copy, run `swift build && WHATSUP_CAPTURE_DIR="$PWD/../shots" .build/debug/WhatsUp`. The capture uses only the demo window of that process. Check dimensions and alignment before manually replacing any plates (the two `screenshot-*` files map to `1.png` and `2.png`). Do not use the fallback `.backup.png` files for final artwork. Capture is not part of a regular render.
