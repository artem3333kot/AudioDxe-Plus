# AudioDxe Plus — OpenCore Boot Audio

![Platform: UEFI x86_64](https://img.shields.io/badge/platform-UEFI%20x86__64-315b9a)
![OpenCore](https://img.shields.io/badge/OpenCore-pre--boot%20audio-6f42c1)
![Status](https://img.shields.io/badge/status-experimental-orange)
![License](https://img.shields.io/badge/license-MIT%20%2B%20BSD--3--Clause-lightgrey)

**Expanded Intel HDA codec detection for OpenCore boot audio, with a clean controller handoff to macOS.**

AudioDxe Plus is a community adaptation of OpenCore's UEFI `AudioDxe`. It aims to make the boot chime work on HDA systems whose firmware reports unusual controller classes or hides output pins. The first verified machine is the **Acer Aspire 3 A315-59** (Intel `8086:51C8`, Realtek ALC256).

> This is pre-boot audio only. It does not replace AppleALC or DMICadapt and does not provide macOS audio or microphone capture.

## Highlights

- Accepts the Intel HDA controller class reported by the A315-59 firmware.
- Scans output-capable pins if the normal codec scan finds no output.
- Uses codec profiles for known pin priorities, GPIO setup, and initialization delays.
- Resets the HDA controller at `ExitBootServices`, handing it to macOS in reset so AppleHDA/AppleALC and DMICadapt can initialize it.
- Includes a build script and a prebuilt x86-64 EFI driver.

## Compatibility

| Hardware | Status |
|---|---|
| Acer Aspire 3 A315-59, Intel `8086:51C8`, Realtek ALC256 | Verified by the project maintainer |
| Other Intel HDA controllers and codecs | Generic fallback is included; device-specific support needs testing |
| Intel cAVS / SOF digital microphone | DMICadapt handles macOS capture; AudioDxe only supplies UEFI playback |

The fallback can discover a usable output path when firmware omits pin associations. It cannot infer every board's GPIO wiring or amplifier sequence. Please report the laptop model, controller and codec IDs, and an OpenCore debug log when testing another machine.

## Install

1. Copy `Binaries/AudioDxe.efi` to `EFI/OC/Drivers/`.
2. Add the driver to `UEFI → Drivers` in `config.plist`:

   ```xml
   <dict>
     <key>Arguments</key>
     <string></string>
     <key>Enabled</key>
     <true/>
     <key>Path</key>
     <string>AudioDxe.efi</string>
   </dict>
   ```

3. Configure `UEFI → Audio` for your controller and output. For the A315-59, the existing project config uses `AudioSupport = true`, `PlayChime = Enabled`, `ConnectDrivers = true`, and `SetupDelay = 100`.
4. Validate `config.plist` with OpenCore's `ocvalidate` and keep a recovery copy of your EFI.

AudioDxe runs in UEFI. At the OS handoff it resets the HDA controller; macOS then initializes its own audio stack. The microphone is not exposed by AudioDxe.

## Build from source

Requirements: macOS with Xcode Command Line Tools and an OpenCorePkg checkout. `build.sh` can fetch missing `nasm`, `iasl`, and `mtoc` tools into the OpenCorePkg checkout; it does not require `sudo`.

```bash
# Synchronize sources only
./build.sh /path/to/OpenCorePkg

# Synchronize and build the EFI driver
./build.sh /path/to/OpenCorePkg --build
```

The result is written to `Binaries/AudioDxe.efi`. Limit parallel build jobs on memory-constrained systems with `JOBS=1`:

```bash
JOBS=1 ./build.sh /path/to/OpenCorePkg --build
```

## Driver options

Pass options in the driver's `Arguments` string:

| Option | Purpose |
|---|---|
| `--gpio-setup[=mask]` | Enable codec GPIO stages (`1` data, `2` direction, `4` enable). The ALC256 profile enables all stages by default. |
| `--gpio-pins=0xNN` | Select GPIO pins; omitted/automatic uses the codec-reported pins. |
| `--codec-setup-delay=MS` | Override codec startup delay in milliseconds. |
| `--force-codec=N` | Use only codec address `N`. |
| `--force-device=DevicePath` | Select a specific HDA controller. |
| `--use-conn-none` | Include pins whose firmware connection is reported as none. |
| `--restore-nosnoop` | Restore the original PCI No Snoop setting at OS handoff. |

## Troubleshooting

- Enable OpenCore debug logging and look for `HDA:` messages.
- Confirm the selected `AudioDevice` matches the controller's PCI device path.
- Try a different `AudioOutMask` if the chime routes to another discovered output.
- If the chime works but macOS microphone capture does not, check DMICadapt's own logs and firmware/configuration. AudioDxe does not implement microphone capture.

## Credits and license

This project is derived from [Acidanthera OpenCorePkg](https://github.com/acidanthera/OpenCorePkg), including AudioDxe code by John Davis, Mike Beaton, and vit9696. Original copyright and license notices remain in the source files. The inherited files use MIT-style and BSD-3-Clause terms; see [`LICENSE`](LICENSE) for the applicable notices. Do not interpret this repository as relicensing the upstream code under a single new license.

## Contributing

Test on real hardware and include the exact laptop model, Intel HDA PCI ID, codec ID, OpenCore version, and relevant debug-log lines. Avoid posting serial numbers, UUIDs, or a full `config.plist` with private data.

---

<details>
<summary>Русский</summary>

### AudioDxe Plus — звук OpenCore до загрузки macOS

Адаптация UEFI-драйвера `AudioDxe` с расширенным поиском выходов HDA. Первая проверенная модель — **Acer Aspire 3 A315-59** (Intel `8086:51C8`, Realtek ALC256).

Драйвер работает только до запуска macOS: он включает звук загрузочного меню и сбрасывает HDA-контроллер при передаче управления системе. Затем macOS инициализирует звук самостоятельно. **AudioDxe не управляет микрофоном**: цифровой микрофон на cAVS/SOF в macOS обслуживает DMICadapt.

Для других моделей добавлен общий поиск запасных выходных пинов, однако GPIO и усилители могут требовать отдельного профиля и проверки на реальном устройстве. Чтобы собрать драйвер, см. команды выше; готовый файл находится в `Binaries/AudioDxe.efi`.

</details>
