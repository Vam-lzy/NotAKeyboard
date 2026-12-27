"""Preflight only. macOS validates the actual signature and provisioning profile."""
import datetime, plistlib, sys
from pathlib import Path
profile = plistlib.loads(Path(sys.argv[1]).read_bytes())
bundle = plistlib.loads(Path(__file__).with_name('Helper.plist').read_bytes())['CFBundleIdentifier']
hid = 'com.apple.developer.hid.virtual.device'
aid = 'com.apple.application-identifier'
team = 'com.apple.developer.team-identifier'
ent = profile.get('Entitlements', {})
if ent.get(hid) is not True:
    sys.exit('Profile does not authorize virtual HID')
if ent.get(aid) not in [prefix + '.' + bundle for prefix in profile.get('ApplicationIdentifierPrefix', [])]:
    sys.exit('Wrong trackpad helper App ID')
if ent.get(team) not in profile.get('TeamIdentifier', []):
    sys.exit('Team mismatch')
if profile.get('ExpirationDate',datetime.datetime.min) <= datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None):
    sys.exit('Expired profile')
if not set(profile.get('Platform', [])).intersection({'OSX','macOS'}):
    sys.exit('Not a macOS profile')
Path(sys.argv[2]).write_bytes(plistlib.dumps({k:ent[k] for k in (hid,aid,team)}))
