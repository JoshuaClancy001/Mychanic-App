<!-- 2a930d36-3c19-4e2c-ae35-e227a51bf585 062ec9e2-9ce5-4d6c-a774-193ea59cdd71 -->
# Bluetooth OBD-2 Scanner Integration Plan

## Overview

Integrate Bluetooth OBD-2 scanner support into the Mychanic app, allowing users to connect to ELM327-based scanners and read DTC codes directly from their vehicle through the chat interface. This will be implemented as an alternative to manual DTC entry, accessible via a collapsible attachment menu in the chat screen.

## Architecture

### Key Components

1. **OBD-2 Service** (`lib/services/obd2_service.dart`) - Handle Bluetooth connection and ELM327 protocol
2. **OBD-2 Provider** (`lib/providers/obd2_provider.dart`) - Manage scanner state across the app
3. **OBD-2 Scanner Widget** (`lib/widgets/obd2_scanner_widget.dart`) - UI for device discovery, connection, and scanning
4. **Attachment Menu Widget** (`lib/widgets/chat_attachment_menu.dart`) - Collapsible menu with picture/VIN/OBD-2 options
5. **Models** (`lib/models/obd2_device.dart`, `lib/models/obd2_scan_result.dart`) - Data structures

### Integration Points

- **Chat Screen**: Add collapsible attachment menu to left of input field (replacing single VIN scan button)
- **DTC Provider**: Inject scanned codes into existing DTC state management
- **Session Management**: Auto-save scanned DTCs to diagnostic session

## Implementation Steps

### Phase 1: Dependencies & Permissions

**Add Package** (`pubspec.yaml`):

```yaml
dependencies:
  flutter_blue_plus: ^1.32.0  # Bluetooth communication (supports both Classic & BLE)
  permission_handler: ^11.3.0  # Runtime permissions
```

**Android Permissions** (`android/app/src/main/AndroidManifest.xml`):

Add before `<application>` tag:

```xml
<!-- Bluetooth permissions for Android 12+ -->
<uses-permission android:name="android.permission.BLUETOOTH_SCAN"
    android:usesPermissionFlags="neverForLocation" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE" />

<!-- Legacy Bluetooth permissions (Android 11 and below) -->
<uses-permission android:name="android.permission.BLUETOOTH" 
    android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN"
    android:maxSdkVersion="30" />

<!-- Location needed for Bluetooth scanning on Android -->
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
```

**iOS Permissions** (`ios/Runner/Info.plist`):

Add before `</dict>`:

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Mychanic needs Bluetooth access to connect to OBD-2 scanners and read diagnostic trouble codes from your vehicle.</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>Mychanic needs Bluetooth access to connect to OBD-2 scanners.</string>
<key>NSLocationWhenInUseUsageDescription</key>
<string>Mychanic needs location access to discover Bluetooth OBD-2 scanners nearby.</string>
```

**iOS Podfile** (`ios/Podfile`):

Update minimum iOS version (flutter_blue_plus requires iOS 12+):

```ruby
platform :ios, '12.0'
```

### Phase 2: Data Models

**Create `lib/models/obd2_device.dart`**:

```dart
class Obd2Device {
  final String id;           // Device MAC address or UUID
  final String name;         // Device name (e.g., "OBDII", "ELM327")
  final int rssi;            // Signal strength
  final bool isConnected;
  
  // ELM327 device info
  final String? protocol;    // e.g., "ISO 15765-4 (CAN)"
  final String? voltage;     // Battery voltage
  final String? elmVersion;  // ELM327 version
}
```

**Create `lib/models/obd2_scan_result.dart`**:

```dart
class Obd2ScanResult {
  final List<String> dtcCodes;        // Extracted DTC codes
  final Map<String, String> rawData;  // Raw responses from scanner
  final DateTime scannedAt;
  final String? vehicleVin;           // VIN if available from scanner
  final Map<String, dynamic>? liveData; // RPM, speed, etc. if requested
}
```

### Phase 3: OBD-2 Service

**Create `lib/services/obd2_service.dart`**:

Key responsibilities:

- Device discovery and connection management
- ELM327 protocol implementation (AT commands)
- DTC code reading (modes 03, 07, 0A)
- Connection state tracking and auto-reconnect
- Error handling and timeout management

Critical ELM327 Commands:

```
ATZ         - Reset device
ATE0        - Echo off
ATL0        - Linefeeds off
ATS0        - Spaces off
ATH1        - Headers on
ATSP0       - Auto protocol detection
03          - Request stored DTCs (powertrain)
07          - Request pending DTCs
0A          - Request permanent DTCs
```

Key Methods:

```dart
class Obd2Service {
  Future<List<Obd2Device>> scanForDevices({Duration timeout});
  Future<bool> connectToDevice(String deviceId);
  Future<void> disconnect();
  Future<Obd2ScanResult> scanDtcCodes();
  Future<String?> readVin();
  Future<Map<String, dynamic>> readLiveData(List<String> pids);
  Stream<ConnectionState> get connectionState;
}
```

DTC Parsing Logic:

- Response format: `43 01 33 00 00` → P0133 (Oxygen Sensor Circuit)
- First byte: `43` = response to mode 03
- Each DTC = 2 bytes in hex
- First 2 bits determine system: 00=P, 01=C, 10=B, 11=U

### Phase 4: State Management

**Create `lib/providers/obd2_provider.dart`**:

```dart
@riverpod
class Obd2Scanner extends _$Obd2Scanner {
  final Obd2Service _service = Obd2Service();
  
  @override
  Obd2State build() => Obd2State.initial();
  
  Future<void> startScan();
  Future<void> connectToDevice(String deviceId);
  Future<void> disconnect();
  Future<void> scanForDtcs();
}

class Obd2State {
  final List<Obd2Device> availableDevices;
  final Obd2Device? connectedDevice;
  final bool isScanning;
  final bool isReading;
  final Obd2ScanResult? lastScanResult;
  final String? error;
}
```

### Phase 5: UI Components

**Create `lib/widgets/chat_attachment_menu.dart`**:

Collapsible menu with 3 options (replaces single VIN scan button):

- 📷 Take Picture - Existing image picker
- 🚗 Scan VIN - Existing VIN camera picker
- 🔧 OBD-2 Scanner - New OBD-2 scanner widget

UI Pattern:

```
When collapsed: [+] button (48x48, blue)
When expanded: 
  [📷] Picture
  [🚗] VIN Scan  
  [🔧] OBD-2
  [×] Close
```

**Create `lib/widgets/obd2_scanner_widget.dart`**:

Bottom sheet modal with 3 phases:

1. **Device Discovery** - List nearby OBD-2 scanners with signal strength
2. **Connection** - Connecting animation + ELM327 initialization
3. **Scanning** - Progress indicator + DTC extraction

UI Flow:

```
┌─────────────────────────────┐
│  Connect to OBD-2 Scanner   │
├─────────────────────────────┤
│  Available Devices:         │
│  ● OBDII (-65 dBm)    [→]  │
│  ● ELM327 (-72 dBm)   [→]  │
│                             │
│  [🔄 Refresh]  [Cancel]    │
└─────────────────────────────┘

→ After connection:

┌─────────────────────────────┐
│  Scanning for DTCs...       │
├─────────────────────────────┤
│  Connected: OBDII           │
│  Protocol: ISO 15765-4      │
│                             │
│  ⏳ Reading trouble codes...│
│  [Cancel]                   │
└─────────────────────────────┘

→ After scan:

┌─────────────────────────────┐
│  Scan Complete ✓            │
├─────────────────────────────┤
│  Found 2 DTCs:              │
│  • P0171 - System Too Lean  │
│  • P0420 - Catalyst Issue   │
│                             │
│  [Use These Codes] [Rescan] │
└─────────────────────────────┘
```

### Phase 6: Chat Screen Integration

**Modify `lib/screens/chat_screen.dart`**:

Replace lines 4154-4175 (current VIN scan button) with:

```dart
// Collapsible attachment menu (picture/VIN/OBD-2)
ChatAttachmentMenu(
  isExpanded: _isAttachmentMenuExpanded,
  onToggle: () => setState(() => 
    _isAttachmentMenuExpanded = !_isAttachmentMenuExpanded),
  onTakePicture: _handleTakePicture,
  onScanVin: _handleScanCode,
  onObd2Scan: _handleObd2Scan,
  disabled: _isLoading,
)
```

Add new handler:

```dart
void _handleObd2Scan() async {
  _inputFocusNode.unfocus();
  
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Obd2ScannerWidget(
      onScanComplete: (Obd2ScanResult result) {
        Navigator.pop(context);
        _handleObd2ScanResult(result);
      },
      onCancel: () => Navigator.pop(context),
    ),
  );
}

void _handleObd2ScanResult(Obd2ScanResult result) {
  // Inject DTCs into existing DTC provider
  ref.read(dtcStateProvider.notifier).setDtcs(result.dtcCodes);
  
  // Add system message to chat
  setState(() {
    _messages.insert(0, ChatMessage(
      text: 'Scanned ${result.dtcCodes.length} DTC codes: ${result.dtcCodes.join(", ")}',
      isUser: false,
      timestamp: DateTime.now(),
      messageType: MessageType.system,
    ));
  });
  
  // Update session
  _createOrUpdateSession();
  
  // Auto-send prompt to AI about scanned codes
  _handleSendMessage('Analyze these DTC codes: ${result.dtcCodes.join(", ")}');
}
```

### Phase 7: Error Handling & Edge Cases

**Connection Issues**:

- Timeout after 30s if no response
- Auto-retry with exponential backoff
- Clear error messages ("Scanner not responding", "Bluetooth disabled")

**Permission Handling**:

- Request permissions before first scan
- Guide user to settings if denied
- Graceful degradation (hide OBD-2 button if Bluetooth unavailable)

**Device Compatibility**:

- Test with common ELM327 clones
- Handle non-standard responses
- Fallback to basic AT commands if advanced features fail

**Platform Differences**:

- iOS: Direct BLE connection in app (no prior pairing)
- Android: May require pairing in system settings first for Classic Bluetooth

### Phase 8: Testing Strategy

**Manual Testing**:

1. Test with physical ELM327 scanner (Bluetooth Classic & BLE variants)
2. Test on multiple vehicles (different OBD-2 protocols)
3. Test permission flows on iOS 14+, Android 12+
4. Test connection/disconnection scenarios
5. Test with vehicle not running (should fail gracefully)

**Edge Cases**:

- No DTCs present (0 codes found)
- Scanner connected but vehicle not responding
- Scanner battery dies during scan
- User cancels mid-scan
- Multiple scanners in range

## Files to Create

1. `lib/services/obd2_service.dart` - Core Bluetooth & ELM327 communication
2. `lib/providers/obd2_provider.dart` - State management
3. `lib/models/obd2_device.dart` - Device model
4. `lib/models/obd2_scan_result.dart` - Scan result model
5. `lib/widgets/obd2_scanner_widget.dart` - Scanner UI modal
6. `lib/widgets/chat_attachment_menu.dart` - Collapsible attachment menu

## Files to Modify

1. `pubspec.yaml` - Add dependencies
2. `android/app/src/main/AndroidManifest.xml` - Add Bluetooth permissions
3. `ios/Runner/Info.plist` - Add Bluetooth usage descriptions
4. `ios/Podfile` - Update minimum iOS version to 12.0
5. `lib/screens/chat_screen.dart` - Replace VIN scan button with attachment menu
6. `lib/main.dart` - Add Bluetooth initialization check

## Success Criteria

✅ Users can discover nearby OBD-2 scanners

✅ Users can connect to ELM327-based scanners (both Bluetooth Classic & BLE)

✅ Users can scan DTC codes from their vehicle

✅ Scanned codes are automatically added to chat context

✅ Seamless integration with existing DTC/diagnostic flow

✅ Works on both iOS and Android

✅ Graceful error handling for connection issues

✅ Clear user feedback at every step

## Future Enhancements (Not in Scope)

- Live data streaming (RPM, speed, coolant temp)
- DTC clearing functionality
- Save connected devices for quick reconnect
- Multi-vehicle support (remember which scanner goes with which vehicle)
- OBD-2 simulator mode for development/demo

### To-dos

- [ ] Add flutter_blue_plus and permission_handler packages to pubspec.yaml
- [ ] Add Bluetooth and location permissions to AndroidManifest.xml
- [ ] Add Bluetooth usage descriptions to Info.plist and update Podfile iOS version
- [ ] Create Obd2Device and Obd2ScanResult data models
- [ ] Implement Obd2Service with ELM327 protocol and Bluetooth communication
- [ ] Create Obd2Scanner provider for state management
- [ ] Build ChatAttachmentMenu widget with collapsible picture/VIN/OBD-2 options
- [ ] Build Obd2ScannerWidget with device discovery, connection, and scanning UI
- [ ] Replace VIN scan button with attachment menu in chat screen and add OBD-2 handlers
- [ ] Test with physical ELM327 scanner on both iOS and Android