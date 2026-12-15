# Android hardware check

Keep the desktop window as the primary interface. Use an entry-level phone now to test the same parser, layout, history, text and rasterizer without building a second interface. This follows [the hardware matrix and roadmap](../../vision.txt). The current [Bend window runtime](https://github.com/bendlang/bend/blob/main/bend2/effs/window.c) uses AppKit on macOS and X11 on Linux. A native Android window still needs a surface, touch input and lifecycle support.

[Mobile.bend](Mobile.bend) runs from a shell. It uses the same local pages, prepared Inter fonts and [navigation trace](Trace.bend) as the desktop experiment at a fixed 360 × 720 logical viewport and 2× scale. It opens the index with the original builder, then changes focus and follows links. `check` compares every visible pixel on 22 actions. `original` and `bins` each run 44 actions in a fresh process. Timings end at the CPU image and include a sampled pixel. They exclude display, touch latency, installation and process startup.

## Run the prepared folder

Use a 64-bit ARM Android device with [USB debugging](https://developer.android.com/tools/adb) enabled. Authorize the development computer on the phone. From the directory containing `navigation-arm64`, run these commands. They copy test files to a temporary shell directory on the single USB device.

```sh
adb -d push navigation-arm64 /data/local/tmp/
adb -d shell 'cd /data/local/tmp/navigation-arm64 && chmod 755 mobile && ./mobile +RTS --gpu off -RTS check'
adb -d shell 'cd /data/local/tmp/navigation-arm64 && for mode in original bins bins original; do ./mobile +RTS --gpu off -RTS "$mode" || exit 1; done'
```

Check for `PASS navigation=22 differing_pixels=0`. Compare runs on the same device. Record the model, Android version, RAM, worker count, power mode, temperature conditions and run order. A real low-end phone is still needed to measure sustained performance, memory pressure and battery impact.

## Build from the repository root

Follow the [navigation setup](NAVIGATION.md#reproduce) to produce the two font packs. Set `ANDROID_NDK_HOME` to an installed [Android NDK](https://developer.android.com/ndk/guides/other_build_systems). This command uses r27c on macOS, ARM64 and an API 24 target. The compiler generates the intermediate C file directly from Bend. No hand-written platform code is required for this check.

```sh
out=build/navigation-arm64
mkdir -p "$out/build/reader" "$out/experiments/reader" "$out/experiments/navigation"
bun ../bend/bend2/main.ts experiments/navigation/Mobile.bend -o build/mobile.c
cc="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/darwin-x86_64/bin/aarch64-linux-android24-clang"
"$cc" -O2 -std=gnu11 -pthread -Wl,-z,max-page-size=16384 -Wl,-z,common-page-size=16384 \
  build/mobile.c -lm -o "$out/mobile"
cp build/reader/Inter-Regular.bbf build/reader/Inter-SemiBold.bbf "$out/build/reader/"
cp experiments/reader/article.html "$out/experiments/reader/"
cp experiments/navigation/index.html experiments/navigation/feira.html experiments/navigation/cinema.html "$out/experiments/navigation/"
cp LICENSE ../UniiBots/native/window/fonts/Inter-LICENSE.txt "$out/"
```

## First execution

Android 15 emulator, API 35, ARM64, two virtual CPUs, 2,560 MiB configured RAM, no window or GPU acceleration. Both builds passed all 22 comparisons. [Eight timing runs](profiles/android-emulator.txt) completed with matching samples. The second set uses the packaged executable with [16 KiB ELF alignment](https://developer.android.com/guide/practices/page-sizes). The emulator does not validate every Android version or page size.

Host work overlapped the second set. The candidate was faster in the first set, then produced the slowest run in the second. Treat these results as a portability check only. Keep the original builder available and repeat the comparison on a physical device.
