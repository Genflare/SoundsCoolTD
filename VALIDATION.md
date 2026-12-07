# Publication validation

Checked on 8 December 2026 on Windows with Godot 4.7.1, official stable build.

| Check | Result |
| --- | --- |
| Headless editor import | Passed without reported script or resource errors. |
| Existing solo scenario | Passed rules, defeat handling, and a complete 30-wave victory. |
| Existing full co-op scenario | Passed with two local peers through 30 waves and the rematch lobby. |
| Peer agreement | Host and guest both reported 50 lives, 1,122 kills, and zero leaks. |
| Documentation links | Local Markdown link destinations were checked; unavailable Warcraft III references are labeled external. |
| Public content | Source files were checked for credential patterns and accidental local configuration. The exported Windows executable and reference map archives are excluded from Git history. |

The solo script was invoked directly with Godot. The full co-op scenario used tests/verify.ps1 under the installed PowerShell 7. Both used isolated application-data folders so validation did not alter ordinary player saves. Windows PowerShell 5.1 execution was blocked by local policy; no system policy was changed.

These runs do not cover all campaign combinations, eight-player load, reconnect scenarios, remote internet connections, graphics, audio playback, or Windows export packaging. The original source includes additional scenarios for further development.
