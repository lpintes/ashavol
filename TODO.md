# TODO

- Consider a non-linear table if 4.5 dB linear steps feel uneven.
- Replace the `com.example.ashavol` package name (requires uninstall, the
  stored table is lost).
- The `TYPE_HEARING_AID` output disappears ~10 s after playback ends, and the
  music index then switches to the speaker's value. A poll can see that index
  before the removal callback and write a burst for it (seen: speaker index 2
  vs hearing aid index 1). Nothing plays at that moment and the next Start
  rewrites the volume, but it is a louder value than intended; consider
  ignoring index changes when no hearing aid output is present.
- Sometimes only one processor connects for streaming after a service restart
  (e.g. `adb install -r`) or after switching from the TV Streamer back to the
  phone; the user has to disconnect and reconnect them, sometimes several
  times; at other times only restarting the processors helps, which points to
  two different causes. The user suspects Cochlear firmware. After a
  Bluetooth restart (2026-11-02) the right side connected first, the left one
  later and its link was unstable for a while before it settled. Not yet known
  whether our GATT client plays a part. Next time, capture
  `adb logcat -b all` around the event and compare `hearing_aid.cc`
  OnGattConnected / ConnectSocket for both sides with our `state=` lines.
- Watchdog log noise: while the processors are off, it recreates both clients
  every minute and logs 3 lines per side (116 recreations in one hour off).
  Log only the first recreation per disconnect, or back off the interval.
- Optional: notification action to stop the override.
