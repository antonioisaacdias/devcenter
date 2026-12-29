# DevCenter

macOS menu bar app for developers: system load and Colima containers behind one owl icon.

Click the owl to see:

- **CPU**: total usage, last 60 seconds, and a bar per core.
- **Memory**: used of total, split into apps, wired, compressed and free, plus swap and memory pressure.
- **Network**: download and upload rates of the primary interface, with its IP address.
- **Top processes**: the five heaviest by CPU or by memory, including system processes.
- **System**: disk, CPU temperature (Apple Silicon), load average, uptime and battery.
- **Containers**: every Docker container of each running Colima profile, with CPU, memory,
  published ports (click to open `localhost:<port>`), start / stop / restart and remove (stopped
  containers only, after confirming). Each Colima profile can be started and stopped from its header.

The owl turns orange or red when the CPU stays busy or memory pressure rises. The limits are in
**Settings… › Menu bar icon**.

English and Português (Brasil). Requires macOS 14 or later (Apple Silicon or Intel).

## Install

1. Download `DevCenter.dmg` from the [Releases](../../releases) page.
2. Open it and drag **DevCenter** into the **Applications** folder. Run it from there:
   "Launch at login" only works for the copy in Applications.
3. The first time, macOS warns that it can't verify the developer:
   go to **System Settings → Privacy & Security** and click **Open Anyway**.

## Build

Requires Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
swift test --package-path Packages/DevCenterCore   # unit tests
./build.sh                                         # produces DevCenter.dmg
```

Tests against the real Colima: `DEVCENTER_INTEGRATION=1 swift test --package-path Packages/DevCenterCore`.

## License

[PolyForm Noncommercial 1.0.0](LICENSE.md): free to use, study, modify and redistribute
for noncommercial purposes. Selling or commercial use is not permitted.

Copyright © 2026 DIAS LABS SERVICOS DE TI LTDA (CNPJ 65.673.716/0001-03).
