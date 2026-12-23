# ashavol

Android foreground service that overrides the volume Android sends to ASHA
(Audio Streaming for Hearing Aids) devices.

## Why this exists

I use a Motorola edge 40 neo with two Cochlear Nucleus sound processors. ASHA
streaming never worked well for me: the streamed sound was far too loud, even
at the lowest volume step, and there seemed to be no fix. Neither the phone
nor the Nucleus Smart app offers a setting for it, and changing how Android
maps volume needs root. This service is a workaround built to solve that one
problem.

It has not been tested with any other hearing aids or sound processors, nor
with any other phone. It may help on other devices with a similar problem, but
there is no guarantee that it will.

## Problem

Android maps the music volume index 1..15 for hearing aids to a narrow range,
on the tested phone -42..0 dB in 3 dB steps (index 0 is mute, -128). For some
devices, here Cochlear Nucleus sound processors, even -42 dB is far too loud;
the usable range is roughly -127..-64 dB. Android cannot be reconfigured
without root.

## How it works

ASHA devices accept writes to the Volume characteristic
(`00e4ca9e-ab14-41e4-8823-f9e70c7e91df`, service `FDF0`) from a second GATT
client. The service keeps its own GATT connection to every bonded LE device
whose name contains "Hearing" and writes a value from its own table whenever
Android may have written its own.

The service follows the same stream Android uses for the hearing aid volume:
the voice call stream during a call (or while a voice communication app is
playing), otherwise the music stream. It writes on:

- a change of that stream's volume index (polled every 20 ms, plus
  `VOLUME_CHANGED_ACTION`); polling runs only while audio is playing or a call
  is active and a hearing aid output exists, to save battery,
- a change of the audio mode (for example a call starting or ending),
- every stream start, detected through the AudioStatusPoint notification
  (`38663f1a-e711-4cac-b641-326b56404837`) that follows each Start command,
- hearing aid audio output added, device services discovered, playback start,
  service start.

Each event triggers several writes with growing delays so that the last write
lands after Android's. A very short loud blip on volume change can still occur.

Index 0 is left to Android (muted). Index 1..max of the followed stream maps
linearly to `min..max` dB; music and calls use the same table.
A per-side offset (`left`, `right`, up to ±30 dB) is added, so a weaker side
can be balanced; the side comes from the ASHA ReadOnlyProperties
characteristic. Every written value is clamped to -127..-40 dB, so no setting
can go above the -40 dB ceiling. Both the ceiling and the comfortable range
above were chosen by how loud the sound felt to me; they are not derived from
any specification, so other people and devices may need different values.

## Build

No Gradle. Needs a JDK (17 or newer) and an Android SDK with build-tools and
platform android-35 or newer. Set `ANDROID_HOME` to the SDK directory; the JDK is taken
from `JAVA_HOME` or `PATH`. On Windows run the script from Git Bash. The newest
installed build-tools and platform are used; set `BUILD_TOOLS_VERSION` or
`ANDROID_PLATFORM` to pick others.

    ./build.sh
    adb install -r ashavol.apk

## Use

Opening the app starts the service. The screen has:

- a "Hearing devices" button, which opens the system page for connecting and
  disconnecting hearing devices,
- rows Minimum, Maximum, Left and Right, each with "Quieter" and "Louder"
  buttons in 1 dB steps; changes apply immediately,
- a "Stop service" / "Start service" button.

Until it is granted, the app asks on start to be exempted from battery
optimization. Without
that, some phones (Motorola among them) freeze the app shortly after the screen
turns off, and volume changes then go through at Android's level.

The same values can be set from adb:

    adb shell am start -n com.example.ashavol/.MainActivity --ei min -127 --ei max -64 --ei left 3 --ei right 0
    adb shell am start -n com.example.ashavol/.MainActivity --ez stop true

The table is stored and reused on later starts. If the service was running, it
starts again after a reboot, already on the lock screen before the first
unlock, and after an app update. Log tag: `AshaVol`.

Tested only on Motorola edge 40 neo, Android 15, with two Cochlear Nucleus
processors.

## Known issue: battery drain after streaming

On the tested phone, after any ASHA streaming session the Bluetooth driver
keeps the CPU awake almost all the time, even after the hearing devices are
disconnected or switched off. Overnight this cost about 12 % of battery
instead of about 4 %. It is not caused by ashavol: it also happens with the
service stopped and without the hearing device manufacturer's app running.
It is most likely a bug in this phone's Bluetooth driver.

Turning Bluetooth off and on again clears it until the next streaming
session. To check whether your phone is affected, look at the kernel wakelock
`bt_drv_io` (the name may differ on other phones):

    adb shell dumpsys batterystats | grep "Kernel Wake lock bt_drv_io"
