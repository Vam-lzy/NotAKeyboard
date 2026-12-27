# NAKTrackpad

Experimental macOS arm64 helper, separate process, GPL-2.0-only. No network or file input. Standard input is an inherited local socket carrying fixed-size five-slot contact snapshots. Replies are device state codes only. Terminating the keyboard closes the socket and releases all contacts.

TrackpadFeatures.h, TrackpadMT.h and KeyboardBoard.h are from the local Erhai v0.17 keyboard source snapshot. PogoProtocol.h and PogoContacts.h are the compatible Erhai v0.16 transport headers. Original notices are retained. test.cpp is the Erhai native-trackpad host test. See COPYING and LICENSE.HID.

Build from this directory on macOS with
```
xcrun clang++ -arch arm64 -mmacosx-version-min=14.0 -std=c++17 -fobjc-arc -fblocks -O2 Bridge.mm -framework Foundation -framework IOKit -o NAKTrackpad
c++ -std=c++17 test.cpp -o /tmp/test-mt && /tmp/test-mt
c++ -std=c++17 sequences.cpp -o /tmp/test-frames && /tmp/test-frames
```

## Provisioned helper

For the restricted virtual HID entitlement, register the explicit macOS App ID
`com.vamlzy.NotAKeyboard.Native.Trackpad`. Set NAK_MT_PROFILE to the Apple-issued
profile path and NAK_MT_IDENTITY to the matching keychain identity before running
Source/build.sh. Keep profiles and private keys outside the source directory.
The preflight checks platform, expiration, identifier, team and HID eligibility.
Only macOS can decide whether the resulting helper is authorized. A successful
launch still requires a feature handshake and a matching driver in IORegistry.
Without the variables, the development build retains the original fallback.
