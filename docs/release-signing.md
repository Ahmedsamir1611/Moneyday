# Release signing

Every Moneyday APK is signed with the project's own release key, not the Android
debug key.

- Alias: `moneyday-release`
- Certificate SHA-256: `37:A4:17:50:52:5C:75:E3:98:1E:58:48:D8:39:70:83:D0:E1:44:EA:4A:AC:27:45:FE:AE:D8:A1:B1:EE:F0:D2`
- RSA 4096, validity 10000 days, generated 25 December 2026.
- The keystore file and its passwords are NOT in this repository. They live in
  Instinct's vault (`moneyday-release-keystore-*`, files `keystore.jks`,
  `password`, `alias`, `README`) with a working copy at
  `/workspace/moneyday-release/moneyday-release.jks`. `android/key.properties`
  points at that copy and is gitignored.

Builds made before 25 December 2026 were signed with the public Android debug
key (`CN=Android Debug`, SHA-256 `1041D7394CF1586336B18DF46BD8B5BFE3196F296C1D3E70E34C16EA90828D1A`).
That key is public: anyone could sign an APK with it and Android would accept it
as an update over those builds. They are not to be published, and any phone
carrying one has to uninstall before installing a release-signed build, because
Android will not update across two different signing keys.

Losing this key means the same thing for everyone: uninstall and reinstall. Keep
the vault copy safe.
