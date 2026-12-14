# ADB Wireless Debugging via QR Code

Pair and connect your Android device to ADB over Wi-Fi by scanning a QR code in your terminal. No manual IP or port entry required.

## Table of Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Configuration](#configuration)
- [Troubleshooting](#troubleshooting)
- [Security](#security)
- [License](#license)

## Features

- 📷 **QR code pairing**: generates a pairing QR code directly in the terminal.
- 🔎 **Automatic discovery**: finds the device through `adb mdns services`.
- 🔗 **Auto pair and connect**: pairs right after the scan, then finds the connect port automatically.
- 🔄 **Retry logic**: rescans ports and pings the device up to 3 times if the connection fails.
- 🛡️ **Secure by default**: credentials come from `/dev/urandom`, the password is never printed, and all inputs are validated.

## Requirements

- Android 11 or newer (Wireless debugging is required)
- Computer and Android device on the **same Wi-Fi network**
- `adb`, `nmap`, `fping` and `qrencode`

| OS | Install command |
|---|---|
| Ubuntu / Debian | `sudo apt update && sudo apt install -y adb nmap fping qrencode` |
| macOS (Homebrew) | `brew install android-platform-tools nmap fping qrencode` |

The script checks these dependencies on startup and tells you which ones are missing.

## Installation

```sh
git clone https://github.com/profdayat/adb-wireless-qrcode.git
cd adb-wireless-qrcode
chmod +x adb-wifi-qr.sh
```

## Usage

1. Run the script:
   ```sh
   ./adb-wifi-qr.sh
   ```
2. On your Android device, open **Settings → Developer options → Wireless debugging** and tap **Pair device with QR code**.
3. Scan the QR code shown in the terminal.
4. The script pairs and connects automatically. Verify the connection:
   ```sh
   adb devices
   ```

See [USAGE.md](USAGE.md) for a more detailed guide.

## Configuration

Set these environment variables to change how the script behaves:

| Variable | Default | Description |
|---|---|---|
| `ADB_DISCOVER_TIMEOUT` | `60` | Seconds to wait for the device to scan the QR code |
| `ADB_PORT_RANGE_START` | `30000` | First port to scan for the ADB connect port |
| `ADB_PORT_RANGE_END` | `50000` | Last port to scan for the ADB connect port |
| `DEBUG` | `0` | Set to `1` for verbose output |

Example:

```sh
ADB_DISCOVER_TIMEOUT=120 DEBUG=1 ./adb-wifi-qr.sh
```

## Troubleshooting

| Problem | Fix |
|---|---|
| `Missing required dependencies` | Install the tools listed in [Requirements](#requirements). |
| No device found before the timeout | Check both devices are on the same Wi-Fi, keep the phone screen unlocked, and toggle Wireless debugging off and on. |
| Pairing succeeds but connection fails | Some devices need USB debugging enabled first. Check your firewall and turn off any VPN. |
| Device doesn't appear in `adb mdns services` | Restart ADB with `adb kill-server`, then run the script again. |

Still stuck? Run with `DEBUG=1` to see each step.

## Security

- Pairing name and password are generated with `/dev/urandom`.
- The password is never shown in terminal output.
- Discovered IP addresses and ports are validated before use.
- Credentials are cleared when the script exits.

Details are in [SECURITY_IMPROVEMENTS.md](SECURITY_IMPROVEMENTS.md). Security hardening contributed by [max-flizpay](https://github.com/max-flizpay).

## License

Developed by [profdayat](https://github.com/profdayat) and released under the [MIT License](LICENSE).
