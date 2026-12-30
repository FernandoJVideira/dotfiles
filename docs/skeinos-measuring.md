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
