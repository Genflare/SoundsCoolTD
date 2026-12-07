# Direct-IP co-op

**Only the host needs to forward a port.** Guests select **Join Co-op** and enter the host's address and UDP port. Everyone uses the same build and balance data.

During preparation the host can choose **Start Wave** or press **Space** to begin the current wave for everyone. New co-op lobbies allow early starts. Turn off **Allow early wave starts** to require the full countdown.

If a player selects **Random builder**, the lobby shows **Random** for that seat. The arena reveals the assigned builder and awards the Random gold bonus at match start.

## Internet play

1. On the host PC, select **Host Co-op**. Keep the default port **7000** or choose a different UDP port.
2. Allow inbound UDP on that port for **Sounds CoolTD.exe** in Windows Firewall. On the router, forward the same UDP port to the host PC’s local IPv4 address. A DHCP reservation keeps the target address stable.
3. Give your own public IPv4 address and the external port to your friends. They use those values in **Join Co-op** while the lobby is open. Confirm the first connection from a different internet connection.
4. If the router’s WAN address is private or in `100.64.0.0/10`, check for double NAT or carrier-grade NAT. Ask the ISP for a reachable public IPv4 address, or put all players on the same private mesh VPN and give them the host’s VPN IPv4. Join by IP works with a reachable VPN address. Built-in relays and public lobbies are future work.

For LAN play, give guests the host’s local IPv4 shown in the lobby. For multiple instances on one PC, use `127.0.0.1`. Loopback checks cover gameplay and networking on one machine. Internet reachability depends on the host network.

## Disconnect and reconnect

If a guest loses the connection during a match, the host keeps their zone open, leaves their defenses running, and keeps their gold and builder. The match continues for the connected players. The guest retries for about 25 seconds after the game detects the drop.

If that fails, reopen the game if needed and choose **Reconnect to Last Match**. Match tickets stay on the Windows profile that joined, so use that profile and the same build. The host reassigns the original seat and sends current match state. A new visitor cannot take the disconnected seat. Choose **Join Co-op** again for a lobby that is still pre-match.

Guests can rejoin while the same host still has the same match open. Leaving as the host ends the session. Selecting **Play Again** starts a new lobby and invalidates the previous match’s tickets.

[Godot hosting guidance](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html#hosting-considerations) · [Windows inbound firewall rules](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/configure) · [Shared IPv4 space for carrier-grade NAT](https://www.rfc-editor.org/rfc/rfc6598)
