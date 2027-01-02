# MikroTik Home — Installation and operations manual

## 1. Overview

This repository provides generic RouterOS 6.x scripts for load balancing across three WAN connections, automatic failover, DHCP inventory, per-client traffic monitoring and alerts. It is neither a complete router configuration nor an export from a real network. The scripts are independent and shared across all documentation languages. RouterOS 7 requires changes to routing tables and routing marks; do not import these examples unchanged on RouterOS 7.

| File | Purpose |
|---|---|
| [balanceo-tres-wan.rsc](../../balanceo-tres-wan.rsc) | Distributes new connections by address pair; one preferred route and two fallback routes per marked routing table. |
| [monitoreo-failover.rsc](../../monitoreo-failover.rsc) | Monitors each WAN with an external ICMP probe, Netwatch and safety routes. |
| [inventario-clientes.rsc](../../inventario-clientes.rsc) | Cross-references bound DHCP leases with the bridge host table: IP, hostname, MAC address and port. Read-only. |
| [historial-dhcp.rsc](../../historial-dhcp.rsc) | Circular DHCP event log holding 1,500 events in RAM. |
| [monitoreo-consumo.rsc](../../monitoreo-consumo.rsc) | Creates per-client queues and monitors throughput. New LAB installation. |
| [actualizacion-clientes.rsc](../../actualizacion-clientes.rsc) | Migrates an existing HOME monitor. |
| [actualizacion-clientes-lab.rsc](../../actualizacion-clientes-lab.rsc) | Migrates an existing LAB monitor. |
| [TELEGRAM.md](../../TELEGRAM.md) | Spanish Telegram guide; section 7 below provides the English instructions. |

### Architecture and reference parameters

Three Internet service providers connect to the router. The LAN distributes access through switches and access points. Per-connection classification distributes sessions; it does not combine the capacity of multiple Internet links for a single connection. Access points may operate as bridges or appropriately configured DHCP relays, with a central DHCP server.

| Parameter | Reference value |
|---|---|
| Connection distribution | Three equal groups; adjust for actual link capacity |
| WAN probes | Every 20 seconds, with a 3-second timeout |
| DHCP history | 1,500 events in RAM; not retained after reboot |
| Traffic sampling | Every 60 seconds |
| Alert threshold | More than 100 Mbps, upload plus download, over five consecutive intervals |
| Equivalent per 60-second interval | 750,000,000 bytes |
| Notifications | Local log; optional Telegram |
| Maximum for new queues | 1 Gbps per direction; adapt to hardware capacity |

### Requirements and precautions

- Ensure local administrative access and an independent recovery option.
- Verify the RouterOS version, interfaces, subnets, gateways, CPU load and router capacity.
- LAN, WAN, DHCP, DNS, NAT, firewall and the main routing table must already be operational. These examples do not create them.
- Back up and export the configuration privately. Never publish backups, real addresses, client identifiers or secrets.
- Use WinBox Safe Mode while making network changes. Verify access and connectivity before leaving Safe Mode.
- FastTrack can bypass simple queues and connection/routing marking. Review its interactions and the necessary exceptions; do not arbitrarily disable production rules.
- Do not import the examples before adapting them. Do not run HOME and LAB monitors simultaneously for the same clients.

## 2. Three-WAN load balancing

1. Download `balanceo-tres-wan.rsc`.
2. Replace the example LAN interface, subnet and three gateway/interface pairs locally. The example public IP ranges are reserved for documentation; do not use them in production.
3. Adjust the connection groups according to actual link capacity. Check for conflicting routes and LAB marks.
4. Exclude internal networks, management traffic and local services from classification by placing the required mangle exceptions before the balancing rules.
5. Set the `configured` variable to `true` only after checking the parameters.
6. Upload the file under Files, then import it and inspect the results:

```routeros
/import file-name=balanceo-tres-wan.rsc
/ip route print detail where comment~"LAB-DEFAULT-"
/ip firewall mangle print detail where comment~"LAB-BALANCE-"
```

Marked routes and mangle rules are created disabled. First verify gateway reachability and enable the routes; then enable the mangle rules. The example does not create the main routing table, which must be checked separately. Test Internet access from the LAN and mangle counters before leaving Safe Mode.

## 3. WAN monitoring and automatic failover

1. Adapt `monitoreo-failover.rsc` to the same gateways used for load balancing.
2. Choose three distinct, stable external ICMP destinations that reliably respond to ping. The destinations in the example are fictional.
3. Set `configured` to `true` only after adapting and checking these settings. Import the file in Safe Mode:

```routeros
/import file-name=monitoreo-failover.rsc
/ip route print detail where comment~"LAB-PROBE-"
/tool netwatch print
```

The /32 routes bind each probe to its assigned WAN. Blackhole routes prevent a probe from returning through a different ISP if its assigned route disappears. The suffix of each route comment identifies the physical WAN; to monitor main-table default routes as well, use the appropriate LAB-DEFAULT-MAIN-A/B/C comments.

After verifying routes and probe reachability, enable Netwatch:

```routeros
/tool netwatch enable [find where comment~"LAB-WATCH-"]
/tool netwatch print
```

During a controlled maintenance window, temporarily disable only the fixed route for one probe (not its blackhole route). Wait for detection, check that a fallback route is used, immediately restore the probe route and verify that its state returns to UP. An unavailable ICMP destination can cause a false positive. Failover does not guarantee continuity of existing NAT sessions; applications may need to reconnect.

## 4. DHCP inventory and history

Import `inventario-clientes.rsc` or run its contents in the terminal. It cross-references bound DHCP leases with bridge hosts. Map the reported ports to actual access points according to the local cabling. A client may use a randomized MAC address or omit its hostname.

- **IP > DHCP Server > Leases:** IP address, hostname, MAC address and lease state.
- **Bridge > Hosts:** learned MAC addresses and ports.
- **Log:** DHCP assignment and release events.

For circular DHCP history stored in RAM, import `historial-dhcp.rsc` and view:

```routeros
/log print where topics~"dhcp"
```

A bound lease does not prove a device is currently present. The inventory does not inspect communication content. DHCP alone does not measure data transfer.

## 5. New traffic-monitoring installation (LAB)

Check that no other simple queues overlap the client addresses and that FastTrack does not bypass the traffic that needs to be measured. Import in Safe Mode:

```routeros
/import file-name=monitoreo-consumo.rsc
/system script run LAB-TRAFFIC-SYNC
/queue simple print stats where comment~"^LAB-TRAFFIC-"
```

The monitor creates a queue for each bound IPv4 DHCP lease. Its display name is `hostname - MAC`. Hostnames are limited to 48 allowed ASCII characters; other characters are replaced with underscores. If the hostname is missing, the literal fallback is DESCONOCIDO. The queue comment `LAB-TRAFFIC-<MAC>` (or HOME for that installation) is the stable identity key.

Existing managed queues are reused, with their names and targets updated when necessary and existing maximum rates retained. New queues have a reference maximum of 1 Gbps per direction. Queues without a corresponding bound lease are disabled. This is not device authentication or real-time Wi-Fi disconnection detection.

Generate normal client traffic, then verify counters, Internet access, limits, CPU utilization and latency. Initialize the first sample and enable the scheduler, which is disabled on installation:

```routeros
/system script run LAB-TRAFFIC-ALERT
/system scheduler enable [find where name="LAB-TRAFFIC-MONITOR"]
```

In **Queues > Simple Queues**, view Target, Rate, Bytes and Packets. The monitor calculates the combined upload and download from byte-counter differences between samples. More than 750,000,000 bytes in 60 seconds is equivalent to more than 100 Mbps. Five consecutive intervals above the threshold trigger a warning in Log, once per sustained episode. This is an alert threshold, not a 100 Mbps bandwidth cap or a data quota.

When traffic drops to or below the threshold, the target changes, a queue is disabled, a sample becomes invalid or the counter decreases, the consecutive-interval count is reset. The first sample establishes a baseline only. Do not run ALERT manually while the scheduler is active, because this would distort the measurement intervals.

## 6. Migrating an existing monitor (HOME or LAB)

Do not re-import the LAB installer over a working monitor. Migration replaces the sources of the two existing scripts; it does not create a scheduler or modify routing, NAT or firewall rules. Choose the migration file matching the existing prefix.

HOME example:

1. Connect locally through WinBox, confirm RouterOS 6.x and privately back up the previous script sources and router configuration.
2. Identify the actual scheduler. Verify that it runs SYNC followed by ALERT once per minute.

```routeros
/system scheduler print detail where name="HOME-TRAFFIC-MONITOR"
/system script print detail where name~"^HOME-TRAFFIC-"
/queue simple print stats where comment~"^HOME-TRAFFIC-"
```

3. Pause the scheduler and wait for active jobs to finish:

```routeros
/system scheduler disable [find where name="HOME-TRAFFIC-MONITOR"]
/system script job print
```

4. Upload the migration file in Files and import it in Safe Mode:

```routeros
/import file-name=actualizacion-clientes.rsc
/system script run HOME-TRAFFIC-SYNC
/queue simple print stats where comment~"^HOME-TRAFFIC-"
```

5. Verify names, MAC addresses, targets, rate limits, Internet access and counters. Initialize the measurement and resume periodic monitoring:

```routeros
/system script run HOME-TRAFFIC-ALERT
/system scheduler enable [find where name="HOME-TRAFFIC-MONITOR"]
```

6. Check Run Count, script errors and Log. Leave Safe Mode only after validating connectivity.

For an existing LAB installation, replace HOME with LAB in the commands and use `actualizacion-clientes-lab.rsc`. If the actual scheduler has a different name, explicitly pause that scheduler before migration. If an error occurs, leave the scheduler paused, restore the previous script sources, check the queues, and re-enable only the correct scheduler. Target changes and RouterOS version differences may reset statistics; counter preservation is not guaranteed.

## 7. Telegram notifications (optional)

The new add-on sends three kinds of notification: WAN DOWN (check every 30 seconds), sustained combined upload/download above 100 Mbps for five consecutive one-minute samples, and a per-client usage summary every four hours. It uses the existing Netwatch and Simple Queues; it does not change failover, routes, NAT or queues.

### Prepare a private bot and HTTPS

Create a bot using [@BotFather](https://t.me/BotFather), choose a username ending in bot, save its token securely, and send /start to that bot from the intended private chat. Use the local PowerShell getUpdates example in [TELEGRAM.md](../../TELEGRAM.md) to obtain the chat ID; never paste your token into the repository. Verify DNS, clock and trusted TLS certificates. Test with:

~~~routeros
/tool fetch url="https://api.telegram.org/robots.txt" check-certificate=yes keep-result=no
~~~

If certificate verification fails, obtain the appropriate public root CA from its official issuer, verify its fingerprint and import it. Never disable certificate checking.

Make a private ASCII file with one line TOKEN_REAL|CHAT_ID_REAL (no BOM or trailing newline). Name it LAB-TELEGRAM-PRIVATE.txt or HOME-TELEGRAM-PRIVATE.txt according to the existing monitoring prefix and upload it via WinBox Files. Delete the temporary plaintext PC copy. This file is readable by router administrators; store it persistently if your router requires a flash directory, adapting the script reference. Do not publish it or private exports/backups. Revoke exposed tokens in BotFather.

### Install, test and enable

Use [notificaciones-telegram-lab.rsc](../../notificaciones-telegram-lab.rsc) for LAB or [notificaciones-telegram-home.rsc](../../notificaciones-telegram-home.rsc) for HOME. An existing traffic monitor and enabled Netwatch probes matching the prefix are required; do not import over an existing sender. The new schedulers are disabled by default.

~~~routeros
/import file-name=notificaciones-telegram-lab.rsc
/system scheduler disable [find where name="LAB-TRAFFIC-MONITOR"]
/system script set [find where name="LAB-TRAFFIC-ALERT"] policy=read,write,policy,test
/system scheduler set [find where name="LAB-TRAFFIC-MONITOR"] policy=read,write,policy,test
~~~

Pause the existing traffic scheduler and wait for running jobs to finish before modifying its permissions. The policy and test permissions allow scheduled global state to persist; do not bypass permission checks.

~~~routeros
:global LABAlertText "TRAFFIC TEST"; /system script run LAB-TELEGRAM
:global LABWanTest true; /system script run LAB-WAN-ALERT
/system script run LAB-USAGE-REPORT
:global LABUsageTest true; /system script run LAB-USAGE-REPORT
~~~

Confirm all test messages in the authorized chat. These tests do not interrupt a WAN or reset the period. Generate traffic, sample again, verify totals, then enable:

~~~routeros
/system scheduler enable [find where name="LAB-TRAFFIC-MONITOR"]
/system scheduler enable [find where name="LAB-WAN-MONITOR"]
/system scheduler enable [find where name="LAB-USAGE-MONITOR"]
/system scheduler print detail
/log print where message~"LAB-WAN-ALERT|LAB-USAGE-REPORT|LAB-TELEGRAM"
~~~

For HOME, substitute HOME for LAB in every command. Inspect Run Count, actual counters and logs; a one-shot scheduler test with the same permissions confirms scheduled delivery. A real outage test must be done during controlled maintenance.

### Behavior and limitations

WAN alerts are DOWN only (no recovery message); if all links fail, pending notices wait until any probe is UP. A failed ICMP probe can be a false positive. Usage is sampled every minute by stable queue comment; reports include visible client name/MAC, combined upload/download in decimal MB and overall total. The first report is four hours after initialization, not at fixed wall-clock times. A successful report clears only the period accumulators. Failed deliveries retry with accumulated data; partial multipage delivery may duplicate pages. Counter resets or deletion between samples can lose traffic; MAC randomization can split devices. Data not passing through queues is not measured. RAM-based partial periods and pending alerts are lost on reboot. Telegram receives private network metadata; use only an authorized chat. No browsing content is collected.

To remove the add-on, disable and delete only the WAN/USAGE monitor schedulers and WAN-ALERT, USAGE-REPORT and TELEGRAM scripts of the chosen prefix, and remove the private file if unused. Retain the existing routes, Netwatch, queues and local traffic monitor. See [the full Spanish guide](../../TELEGRAM.md).

The underlying approach was checked on RouterOS 6.49.24 with certificate verification, manual and scheduled Telegram sends and actual byte accumulation. The generic LAB/HOME packaging requires its own validation; no physical outage or full four-hour cycle was tested.

## 8. Operations and troubleshooting

| Symptom | What to check |
|---|---|
| No Internet access | Main routing table, gateways, NAT and mangle rules |
| Incorrect failover | Probes, /32 routes, blackhole routes, comments and Netwatch |
| Client has no name | DHCP hostname and MAC matching |
| Traffic counters remain at zero | FastTrack, overlapping queues and traffic path |
| No traffic alerts | One-minute interval, Run Count, permissions, logs and threshold |
| Telegram messages missing | DNS, clock, TLS, local token and authorized chat |

WinBox: **Queues > Simple Queues** (rate, bytes and packets), **IP > DHCP Server > Leases**, **Bridge > Hosts**, **Tools > Netwatch**, **System > Scripts**, **System > Scheduler**, and **Log**.

Acceptance checks:

- Verify ordinary Internet access and local administration.
- Confirm WAN failover and recovery during controlled maintenance.
- Verify recognizable queue names, coherent counters and the five-interval alert using controlled traffic; do not deliberately saturate a production link.
- Verify that CPU utilization and latency remain acceptable.
- Confirm that no real identifiers, exports, tokens or other private data are published.

The updated templates have undergone static review; they still require validation on the actual RouterOS device before production use.

## 9. Rollback and limitations

- To stop the traffic monitor, disable its scheduler and, if needed, only the managed queues matching its prefix.
- To disable the example WAN monitoring, use `/tool netwatch disable [find where comment~"LAB-WATCH-"]`.
- To disable the example connection balancing, use `/ip firewall mangle disable [find where comment~"LAB-BALANCE-"]`. Verify that the main routing table works before disabling marked routes.
- Remove only components identified by the example comments. If removing DHCP logging, delete its logging rule referencing CLIENTEVENTS before removing the action. Do not delete rules belonging to other services.
- If in doubt, restore a valid backup from a local session.

Randomized MAC addresses can change and create a new identity. The monitor assumes one bound IPv4 DHCP lease per MAC address. Static IPs, IPv6, locally bridged traffic and some FastTrack paths may not be represented. In-memory counters do not constitute a persistent daily or monthly history; use a protected external collector with an appropriate retention period if needed. Protect privacy and never publish real identifiers, exports, tokens or third-party network data.

## References

- [RouterOS documentation](https://manual.mikrotik.com/)
- [Telegram bot features](https://core.telegram.org/bots/features)
- [Telegram Bot API](https://core.telegram.org/bots/api)
- [Spanish documentation](../es/GUIA-TECNICA.md)
- [French documentation](../fr/MANUEL.md)
- [Change history](../../CHANGELOG-clientes.md)
