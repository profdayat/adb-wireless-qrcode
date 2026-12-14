#!/bin/bash

# Exit on error and undefined variables (pipefail disabled due to /dev/urandom usage)
set -eu

# Enable verbose mode if DEBUG=1 is set
if [ "${DEBUG:-0}" = "1" ]; then
    set -x
    echo "🐛 Debug mode enabled"
fi

# Check dependencies before execution
check_dependencies() {
    local missing_deps=()
    for cmd in qrencode nmap fping adb; do
        if ! command -v "$cmd" &> /dev/null; then
            missing_deps+=("$cmd")
        fi
    done
    
    if [ ${#missing_deps[@]} -gt 0 ]; then
        echo "❌ Error: Missing required dependencies: ${missing_deps[*]}"
        echo "Please install them using:"
        echo "  macOS: brew install android-platform-tools nmap fping qrencode"
        echo "  Ubuntu: sudo apt install adb nmap fping qrencode"
        exit 1
    fi
}

# Function to Generate NanoID-like Name (Cryptographically Secure)
generate_name() {
    # Use /dev/urandom for cryptographically secure random generation
    # Note: SIGPIPE is expected when head closes the pipe, so we ignore it
    local name=""
    name=$(LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c 14)
    name+="-"
    name+=$(LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c 6)
    echo "$name"
}

# Function to Generate NanoID-like Password (Cryptographically Secure)
generate_password() {
    # Use /dev/urandom for cryptographically secure random generation
    # Note: SIGPIPE is expected when head closes the pipe, so we ignore it
    LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c 21
}

# Validate IP address format
validate_ip() {
    local ip="$1"
    if [[ ! "$ip" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
        return 1
    fi
    
    # Check each octet is <= 255
    local IFS='.'
    local -a octets=($ip)
    for octet in "${octets[@]}"; do
        if [ "$octet" -gt 255 ]; then
            return 1
        fi
    done
    return 0
}

# Validate port number
validate_port() {
    local port="$1"
    if [[ ! "$port" =~ ^[0-9]+$ ]] || [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
        return 1
    fi
    return 0
}

# Function to Show QR Code
function showQR() {
    local name="$1"
    local password="$2"
    local qr_text="WIFI:T:ADB;S:${name};P:${password};;"
    qrencode -t ANSIUTF8 "$qr_text"
}

function startDiscover() {
    local timeout="${ADB_DISCOVER_TIMEOUT:-60}"
    echo "🔍 Searching for ADB devices (timeout: ${timeout}s)..." >&2
    [ "${DEBUG:-0}" = "1" ] && echo "🐛 Waiting for device to scan QR code..." >&2
    
    local elapsed=0
    local discovered_ip=""
    local discovered_port=""
    local spinner=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
    local spinner_idx=0
    
    while [ $elapsed -lt $timeout ]; do        
        local device_nearby
        device_nearby=$(adb mdns services 2>&1)
        local adb_status=$?
        
        if [ $adb_status -ne 0 ]; then
            echo "⚠️ Warning: adb mdns services failed with status $adb_status" >&2
            [ "${DEBUG:-0}" = "1" ] && echo "🐛 Output: $device_nearby" >&2
        fi
        
        # Show spinner and status on same line if in TTY stderr
        if [ -t 2 ]; then
            printf "\r${spinner[$spinner_idx]} Waiting for device to scan QR code... [%d/%ds]" "$elapsed" "$timeout" >&2
            spinner_idx=$(( (spinner_idx + 1) % ${#spinner[@]} ))
        else
            # Non-TTY: print every 10 seconds
            if [ $((elapsed % 10)) -eq 0 ]; then
                echo "⏳ Still waiting for device... [${elapsed}/${timeout}s]" >&2
            fi
        fi
        
        [ "${DEBUG:-0}" = "1" ] && echo -e "\n🐛 Device list:\n$device_nearby" >&2

        local result
        # Extract only the IP:PORT field (field 3), trim whitespace
        result=$(echo "$device_nearby" | grep -F "_adb-tls-pairing._tcp" | awk '{print $3}' | head -n 1 | xargs || true)
        
        [ "${DEBUG:-0}" = "1" ] && [ -n "$result" ] && echo "🐛 Found pairing service: $result" >&2
        
        if [ -n "$result" ]; then
            # Extract IP and port, trim any whitespace
            discovered_ip=$(echo "$result" | cut -d':' -f1 | xargs)
            discovered_port=$(echo "$result" | cut -d':' -f2 | xargs)
            
            [ "${DEBUG:-0}" = "1" ] && echo "🐛 Extracted IP: [$discovered_ip], Port: [$discovered_port]" >&2
            
            # Validate IP and port
            if validate_ip "$discovered_ip" && validate_port "$discovered_port"; then
                # Clear spinner line if in TTY
                [ -t 2 ] && printf "\r\033[K" >&2
                echo "✅ Found Device: $discovered_ip:$discovered_port" >&2
                echo "$discovered_ip $discovered_port"
                return 0
            else
                # Always show validation errors, not just in debug mode
                echo "⚠️ Invalid IP or port format detected: IP=[$discovered_ip], Port=[$discovered_port]" >&2
                echo "   Continuing search for valid device..." >&2
            fi
        fi

        sleep 1
        ((elapsed++))
    done
    
    # Clear spinner line if in TTY
    [ -t 2 ] && printf "\r\033[K" >&2
    
    echo "❌ Timeout: No device found after ${timeout} seconds" >&2
    echo "" >&2
    echo "💡 Troubleshooting tips:" >&2
    echo "  1. Make sure your Android device is on the same WiFi network as this computer" >&2
    echo "  2. On your device: Settings → Developer Options → Wireless debugging (must be ON)" >&2
    echo "  3. Tap 'Pair device with QR code' and scan the QR code above" >&2
    echo "  4. Keep the screen unlocked during pairing" >&2
    echo "" >&2
    echo "🔍 Devices found during scan:" >&2
    adb mdns services 2>&1 >&2
    return 1
}

# Function to pair to Device (with proper error handling and no password exposure)
function pair() {
    local address="$1"
    local pair_port="$2"
    local password="$3"
    
    # Don't expose password in terminal output
    echo "🔗 Pairing with ADB Device: $address:$pair_port [password hidden for security]"

    local output
    output=$(adb pair "$address:$pair_port" "$password" 2>&1)
    local exit_status=$?

    if [ $exit_status -ne 0 ]; then
        echo "❌ Pairing Error: $output"
        return 1
    fi

    echo "✅ Pairing Success: $output"
    return 0
}

# Function to connect to Device
function connect() {
    local address="$1"
    local port_range_start="${ADB_PORT_RANGE_START:-30000}"
    local port_range_end="${ADB_PORT_RANGE_END:-50000}"
    
    adb kill-server
    echo "🔗 Connecting to ADB Device: $address"
    
    for attempt in {1..3}; do
        local connect_port
        connect_port=$(nmap "$address" -p "${port_range_start}-${port_range_end}" | awk "/\/tcp/" | cut -d/ -f1)
        
        if [ -n "$connect_port" ]; then
            local adb_output
            adb_output=$(adb connect "$address:$connect_port" 2>&1)
            local connect_status=$?

            if [ $connect_status -eq 0 ]; then
                echo "✅ Connected to $address:$connect_port"
                echo "$adb_output"
                return 0
            fi
        fi

        if [ -z "$connect_port" ]; then
            echo "⚠️ No open port found, checking previous connections..."
            if adb devices | grep -q "$address"; then
                echo "✅ Device already connected"
                return 0
            fi

            echo "🔄 Pinging device and retrying... (attempt $attempt/3)"
            fping -c1 "$address" > /dev/null 2>&1
            adb kill-server
        fi
        sleep 2
    done
    
    echo "❌ Unable to find open port for ADB connection after 3 attempts"
    return 1
}

# Cleanup function to clear sensitive data
cleanup() {
    # Clear variables containing sensitive data if they exist
    if [ -n "${ADB_WIFI_NAME:-}" ]; then
        unset ADB_WIFI_NAME
    fi
    if [ -n "${ADB_WIFI_PASSWORD:-}" ]; then
        unset ADB_WIFI_PASSWORD
    fi
}

# Main Function
function main() {
    # Set trap to ensure cleanup on exit
    trap cleanup EXIT
    
    echo "📱 ADB Wireless Debugging via QR Code - by profdayat [https://github.com/profdayat/adb-wireless-qrcode]"
    echo ""
    
    # Check dependencies first
    check_dependencies
    
    # Generate cryptographically secure credentials (use global vars for cleanup)
    [ "${DEBUG:-0}" = "1" ] && echo "🐛 Generating secure credentials..."
    ADB_WIFI_NAME="ADB_WIFI_$(generate_name)"
    ADB_WIFI_PASSWORD="$(generate_password)"
    [ "${DEBUG:-0}" = "1" ] && echo "🐛 Credentials generated: Name=${ADB_WIFI_NAME}, Password=[hidden]"
    
    echo "📖 Instructions:"
    echo "   1. On your Android device, go to:"
    echo "      Settings → Developer options → Wireless debugging"
    echo "   2. Tap 'Pair device with QR code'"
    echo "   3. Scan the QR code below:"
    echo ""
    showQR "$ADB_WIFI_NAME" "$ADB_WIFI_PASSWORD"
    echo ""
    
    # Discover device with timeout
    [ "${DEBUG:-0}" = "1" ] && echo "🐛 Starting device discovery..."
    local discover_result
    discover_result=$(startDiscover)
    local discover_status=$?
    
    if [ $discover_status -eq 0 ]; then
        local ip pair_port
        ip=$(echo "$discover_result" | awk '{print $1}')
        pair_port=$(echo "$discover_result" | awk '{print $2}')
        
        [ "${DEBUG:-0}" = "1" ] && echo "🐛 Discovery successful: $ip:$pair_port"
        
        if pair "$ip" "$pair_port" "$ADB_WIFI_PASSWORD"; then
            [ "${DEBUG:-0}" = "1" ] && echo "🐛 Pairing successful, attempting connection..."
            connect "$ip"
        else
            echo "❌ Pairing failed, cannot proceed with connection"
            exit 1
        fi
    else
        echo "❌ Device discovery failed"
        [ "${DEBUG:-0}" = "1" ] && echo "🐛 Try running with DEBUG=1 for more details"
        exit 1
    fi
    
    echo ""
    echo "🎉 All done! Your device should now be connected via WiFi"
    echo "   Run 'adb devices' to verify the connection"
}

main
