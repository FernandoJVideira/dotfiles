# Measuring SkeinOS

`tests/skeinos-measure.sh` reads the running system and changes nothing. Use it for the baseline and again
after each tuning, one change at a time. Keep a change only when its gain is larger than the difference between
repeated runs.

Numbers from a virtual machine show that the script works. They say nothing about real hardware, apart from the
installed size and the list of services.

## Start time, idle use, services and size

1. Reboot and sign in to the desktop. Open nothing except one terminal, or connect over SSH.
2. Run `tests/skeinos-measure.sh system > system-1.txt`. It waits until the desktop has been up for two minutes, then
   measures idle use for 60 seconds. Pass a number of seconds for a longer window.
3. Do it three times, with a reboot before each, and compare the middle values.

Start time is what `systemd-analyze time` reports, up to the end of system startup. It leaves out the time taken to
type the password and to load the desktop after it. Memory is the total minus what the kernel calls available.
Each service is listed with its description, so one without a purpose stands out.

## Result in the virtual machine

The `minimal` profile with AI off, built from nixpkgs 26.11.20261222:

- installed size: 6.33 GiB in 1434 store paths
- running services: 17 system and 18 user

Times and memory are left out: a virtual machine's say nothing about hardware. About 11 seconds of its start went to
Linux probing 29 empty ports, one after another, on VirtualBox's 30-port SATA controller. SkeinOS does not cause that.

One thing is worth a look on the physical machine: `systemd-ask-password-plymouth.service` was still running after
sign-in.

The frame time steps below were tried with MangoHud 0.8.4 and `vkcube`, drawn by the processor on a virtual display.
The options and the key press gave a 60-second log of 21951 frames, and the script's 367.4 fps matches MangoHud's own
367.3. The same demo on the VM's desktop made Xwayland crash, and the VM then hung. Launching from Steam is untested.

## Frame times

Use the Gaming or Hybrid profile. MangoHud logs every frame when `log_interval` is 0. Start a game from Steam with
these launch options, using a folder that exists:

```sh
MANGOHUD_CONFIG=output_folder=/home/dev/frames,log_interval=0,log_duration=60 mangohud %command%
```

Press left Shift and F2 at the same place in the game each time. The log stops after 60 seconds. Record three logs with
the same game version, scene, resolution, graphics settings and Proton version, and note them with the results.
Leave out the first run after an update, which can compile shaders.

`tests/skeinos-measure.sh frames ~/frames/*.csv` prints one line per log:

| Column | Meaning |
|---|---|
| `fps` | Frames divided by time |
| `1%low` | Frame rate over the slowest 1% of frames |
| `median ms`, `99% ms`, `99.9% ms` | Half, 99% and 99.9% of frames took this long or less |
| `>2xmedian` | Frames that took more than twice the median, seen as stutter |

MangoHud writes a `_summary.csv` next to each log, which the script skips. It refuses logs that leave out frames or
hold fewer than 1000. A frame limit or vertical sync hides differences in `fps`; compare the frame times then.

`tests/skeinos-measure-frames.sh` checks these calculations on made-up logs, on any system.

## Result with a frame limit

A Windows game at 1920x1080 on a laptop's 60 Hz screen, three 60-second logs each; maps and enemies varied
between runs.

| | No limit | `fps_limit=60` |
|---|---|---|
| Average fps | 219.5 to 228.4 | 59.8 to 60.0 |
| 99% of frames within | 7.1 to 7.3 ms | 16.9 ms |
| Graphics card load (median) | 91 to 96% | 35 to 36% |
| Graphics card temperature (median) | 63 to 69 °C | 49 to 50 °C |
| Processor load (average) | 43 to 50% | 19 to 21% |
| Processor temperature (median) | 81 to 87 °C | 81 to 83 °C |

Without a limit the graphics card was the limit and nothing pointed to a system setting worth tuning, and with
the limit the game looked as smooth. A frame limit is therefore an option for each game, set with
`fps_limit=60` in `MANGOHUD_CONFIG` at the screen's refresh rate, and not a system default, because screens
differ.
