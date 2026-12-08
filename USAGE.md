# ADB WiFi QR Code - Usage Guide

## Quick Start

```bash
./adb-wifi-qr.sh
```

## What's New - Security Fork

This is a security-hardened fork of the original [profdayat/adb-wireless-qrcode](https://github.com/profdayat/adb-wireless-qrcode) with comprehensive security improvements.

### Key Security Features

✅ Cryptographically secure random generation  
✅ Password masked in terminal output  
✅ Command injection protection  
✅ Input validation (IP & port)  
✅ 60-second timeout mechanism  
✅ Dependency checks with helpful errors  
✅ Automatic cleanup of sensitive data  
✅ Proper error handling throughout

## Prerequisites

### macOS

```bash
brew install android-platform-tools nmap fping qrencode
```

### Ubuntu/Debian

```bash
sudo apt install adb nmap fping qrencode
```

## How It Works

1. **Run the script** - Generates a secure QR code with random credentials
2. **On your Android device:**
   - Go to Settings → Developer Options → Wireless debugging
   - Tap "Pair device with QR code"
   - Scan the QR code from your terminal
3. **Automatic pairing** - Script detects and pairs automatically
4. **Auto-connect** - Connects to the device via WiFi

## Configuration

### Custom Port Range

```bash
export ADB_PORT_RANGE_START=30000
export ADB_PORT_RANGE_END=50000
./adb-wifi-qr.sh
```

### Discovery Timeout

Default is 60 seconds. Modify in script if needed.

## Troubleshooting

### Script fails with "Missing required dependencies"

Install the required tools using the commands above.

### No device found after 60 seconds

- Ensure both devices are on the same WiFi network
- Check that "Wireless debugging" is enabled on Android
- Try toggling Wireless debugging off and on
- Keep Android device screen unlocked during pairing

### Connection fails after pairing

- Some devices require USB debugging enabled first
- Check firewall settings on your computer
- Verify no VPN is interfering with local network

## Security Notes

- **Passwords are never displayed** in terminal output
- **Credentials are cleared** from memory on script exit
- **All inputs are validated** before use
- **Cryptographically secure** random generation using /dev/urandom

## Repository

- **Secure Fork:** https://github.com/max-flizpay/adb-wireless-qrcode
- **Original:** https://github.com/profdayat/adb-wireless-qrcode
