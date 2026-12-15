# Skiff-Lupe 2.5.1 v8

Skiff 2.5.1 with Lupe's screen link, for the M-VAVE FM-1. This build adds one thing over the November Skiff-Lupe 2.5.1: Lupe can delete a project slot on the FM-1, so Lupe for Android 0.4.0 can offer Delete and Move to this phone in Projects. Everything else is Skiff 2.5.1 as released.

- **Skiff** is by illuminus5 (<https://github.com/illuminus5/skiff>), a fork of **Felucca** by Leo Kuroshita, Hügelton Instruments (<https://github.com/hugelton/Felucca>). All credit for the firmware is theirs.
- **Lupe adds** the screen link (SCREEN, SCREEN_GOTO, the step cursor, METER, SCOPE), steady 48 kHz USB audio for Android phones, FREE TAKE and UNDO over the link (v7), and the project-slot delete (v8): PROJ_NAME op 3, which runs Skiff's own SAVE › PROJECT › DELETE. The music playing stays, and patterns only that slot used stay in the pool until you clear unused patterns. INFO reports `FELUCCA v2.5.1` with the screen link tag `56 01 08`.
- **Licence:** GPL-3.0-only, as Skiff. Complete corresponding source: <https://github.com/sgerstl/skiff>, tag [`lupe-skiff-2.5.1-screen-link.8`](https://github.com/sgerstl/skiff/tree/lupe-skiff-2.5.1-screen-link.8) at `fa66878`.
- **File:** `Skiff-Lupe-2.5.1-v8.fwsc`, 610,429 bytes, SHA-256 `fc5ec055d0490c7d77a377b242062989430fa948140b288d2c12b497617c8b01`. Identity `FM-1_725`, the same as Skiff 2.5.1 and the November build.
- **Built** 2026-11-23 with `./build.sh --release 2.5.1` (Python 3.12 with Pillow and fontTools). RAM 86,344 of 94,208 bytes.
- **Tests:** Skiff's `editor_test.c` passes, with a new check for DELETE (the slot emptied, the music kept, an empty slot refused, bad arguments unanswered).
- **On the FM-1:** installed on Scott's unit on 2026-11-24 with `tools/fm1fw`, with backups before and after: all 29 objects identical. Delete itself has run in Lupe's tests and against the fake FM-1, not yet in daily use.

Lupe downloads this file from its GitHub release (`lupe-firmware-4`) when it installs Skiff-Lupe, checks the SHA-256, and only then installs it. From a computer: `python tools/fm1_install.py Skiff-Lupe-2.5.1-v8.fwsc` with Skiff's `tools/` folder (`pip install mido python-rtmidi` first). Back up your music first. Please report problems to Lupe (<https://github.com/sgerstl/fm1-ipad/issues>), not to Skiff.
