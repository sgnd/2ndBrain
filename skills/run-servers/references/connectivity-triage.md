# Connectivity triage

Read this when something "cannot be reached", "times out", "is slow", "resolves wrong" or "drops connections". The goal is to find which part of the path is at fault, with the smallest set of read-only probes, and to say how sure you are. It is a diagnosis, not a repair. Change nothing while you diagnose: no interface changes, no DNS cache flush, no firewall or VPN edits, no installs, no state-changing requests.

## 1. The method

```text
symptom
  -> local link and LAN
  -> name resolution (configuration, then behaviour)
  -> reaching the destination
  -> path quality
  -> the service itself (listener, TLS, application)
  -> fault-domain assessment
```

Work from the symptom to the narrowest check that tells two explanations apart. Stop when the evidence is enough. Do not run every probe by habit.

### Step 1: define the symptom

Write down: which application or process, which exact hostname or URL, from which machine, since when (clock time), continuous or intermittent, and whether unrelated destinations work. Keep the exact name the application uses. A healthy unrelated site proves general connectivity and nothing about this service.

### Step 2: local link and LAN

If a same-network target is known (the gateway, a neighbour), compare a short sample to it with a short sample to the remote destination:

```bash
ping -c 5 <known-local-target>
ping -c 5 <destination>
```

Do not invent a gateway address. Without a known local target, say the LAN segment is unproven and continue.

Linux: `ip -br addr`, `ip route`, `ip -s link show <iface>` (error and drop counters). macOS: `ifconfig <iface>`, `netstat -rn`, `networkQuality` for a general responsiveness sample if the tool exists. Do not install anything to get a tool.

### Step 3: name resolution, configuration versus behaviour

These are different evidence. Configuration says what the system will ask; a query says what it gets.

```bash
# Linux with systemd-resolved
resolvectl status
resolvectl query <hostname>
# macOS
scutil --dns
# either, bounded query against the system and against a named resolver
dig +time=2 +tries=1 <hostname>
dig +time=2 +tries=1 <hostname> @<resolver>
```

A successful lookup does not prove the address is reachable. `dig` may not use the same resolver path as the application (split DNS, VPN scopes, `/etc/hosts`, a local cache). When split DNS is plausible, prefer "inconclusive" until the resolver scope is understood.

### Step 4: reaching the destination and path quality

```bash
ping -c 5 <destination>                       # ICMP may be filtered
traceroute -n -q 1 -m 20 <destination>        # or: mtr -rwzc 10 <destination> if present
nc -vz -w 5 <host> <port>                     # does the TCP port accept connections
```

A failed ping can mean ICMP is filtered. A silent hop in traceroute is an observation, not proof the hop is broken: routers often rate-limit or ignore those packets while forwarding normal traffic. Assign "upstream path" only when path evidence agrees with other evidence, such as loss only beyond the LAN while local and DNS checks are healthy.

### Step 5: the service itself

On the destination host (when you may log in):

```bash
ss -tlnp | grep -E ':<port>\b'               # is anything listening, on which address
systemctl is-active <unit>; journalctl -u <unit> -n 50 --no-pager
sudo nft list ruleset 2>/dev/null | head -80  # or: sudo iptables -S ; sudo ufw status verbose   (read only)
```

A service bound to `127.0.0.1` is unreachable from other hosts however open the firewall is. A listener on the right address with a firewall that drops the port looks, from outside, like a timeout; a closed port looks like "connection refused". That difference is evidence: **refused** means a host answered and nothing listens (or a REJECT rule); **timeout** means packets vanish (DROP, routing, cloud security group, wrong IP).

For a process on your own machine: Linux `ss -tnp | grep <process>`; macOS `nettop -n -L 3 -p <pid>`. These show whether it opens connections and to which endpoints.

### Step 6: time the application path

For HTTP(S), use phase timing on the exact affected endpoint with a read-only request. The URL is one quoted argument; never splice raw incident text into the command.

```bash
curl -sS -o /dev/null \
  -w 'dns=%{time_namelookup} connect=%{time_connect} tls=%{time_appconnect} ttfb=%{time_starttransfer} total=%{time_total}\n' \
  --connect-timeout 5 --max-time 15 'https://example.com/health'
```

The values are cumulative from the start of the transfer, not separate durations. Read the jumps between them:

| Jump | Suggests |
|---|---|
| Large `dns` | Resolver slow or failing |
| Big gap `dns` to `connect` | Network path, packet loss, firewall dropping SYN |
| Big gap `connect` to `tls` | TLS handshake trouble, CPU-starved server, middlebox |
| Big gap `tls` to `ttfb` | Server or upstream processing time (application, database) |
| Big gap `ttfb` to `total` | Large response over a slow path |

For certificates: `openssl s_client -connect host:443 -servername host </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates`.

## 2. Evidence rules

Label every conclusion as one of:

- **Observed**: directly in command output or evidence the person gave you.
- **Inferred**: the most likely explanation after correlating observations.
- **Unknown**: not established.

One probe is never proof of a root cause. Specifically:

- a failed `ping` can be ICMP filtering;
- a good `ping` says nothing about the application;
- silent traceroute hops do not prove loss at those routers;
- a good DNS answer does not prove reachability;
- a high time to first byte can be server processing, not network latency;
- 0% loss in five packets does not rule out intermittent loss.

When observations conflict, say "inconclusive" instead of a confident guess.

## 3. Fault-domain assessment

Name exactly one primary domain, with a confidence (`low`, `medium`, `high`). Confidence is about the quality and agreement of evidence, not about severity.

| Domain | Meaning |
|---|---|
| local link / LAN | Evidence degrades at or before the local network boundary |
| DNS | Resolver configuration or lookup behaviour explains the failure better than path evidence |
| upstream path | Local and DNS evidence is healthy and path evidence degrades beyond the LAN |
| remote host or firewall | Destination reachable by name and address, but the port is blocked, refused, or not listening on that interface |
| remote service or application | Transport and TLS are healthy; the service or process behaves abnormally (errors, slow first byte, resets) |
| inconclusive | The evidence cannot separate the remaining domains |

## 4. Result format

```text
Symptom:       <what, where, since when (UTC)>
Observations:  <only relevant measurements; mark Observed / Inferred / Unknown; list probes that were blocked or unavailable>
Assessment:    <one domain>, confidence <low|medium|high>, <one or two evidence-linked sentences>
Next check:    <the one diagnostic action that most reduces uncertainty>
```

Do not prescribe a configuration change unless the person asked for a fix. When you recommend one, give the exact command and its undo, per `SKILL.md`.

## 5. Special cases

- **VPN on.** A VPN changes routes, resolvers, source address and path at once. Say "VPN-associated" until the tunnel or its resolver policy is shown to be at fault. Do not turn it off to compare without the person's yes.
- **Split or scoped DNS.** A name may resolve differently per interface. Compare `scutil --dns` or `resolvectl status` with what the application uses.
- **Captive portal.** Fresh Wi-Fi with odd, inconsistent failures: keep "portal interception" as an inference and ask the person to check in a browser. Do not automate portal sign-in.
- **Proxy or endpoint-security software.** `curl` may succeed where the application fails because the application goes through a proxy. Compare process-level activity before blaming the application.
- **Endpoint rejects diagnostic requests.** It may refuse `HEAD`, unauthenticated or odd paths while production traffic is fine. Use a known read-only path. Distinguish "got an HTTP response" from "the operation works".
- **Failure gone.** If every probe is healthy now, say "not reproduced". Do not retroactively call the incident healthy. Keep the probes ready for the next occurrence and record exact times.
- **Intermittent failure.** Repeat bounded probes only across the reported failure window and correlate: did DNS answers change, did local and remote ping diverge, did traceroute visibility change, did curl timing jump in the same phase. One lucky sample proves nothing either way.

## 6. 502, 503, 504 behind a proxy

When a reverse proxy sits in front, the status code locates the fault:

| Status | Read as | Check |
|---|---|---|
| 502 Bad Gateway | The proxy could not get a valid reply from the upstream | Is the upstream listening on the address the proxy uses? Did it crash? (`ss -tlnp`, service log) |
| 503 Service Unavailable | Upstream or proxy refuses work (overload, maintenance, no healthy backend) | Health checks, rate limits, worker pool |
| 504 Gateway Timeout | Upstream accepted but answered too slowly | Slow query, blocked worker, proxy timeout shorter than the real work |
| 499 (nginx) | The client gave up first | Client timeout shorter than server latency |

See `edge-firewall-tls-proxy.md` for proxy settings.

## 7. Worked examples

**API times out from one laptop; other sites load.** Observed: resolver configured as expected; `dig` returns the API address; local ping stable; remote ping filtered (ICMP unknown); `curl` shows quick `dns`, `connect` and `tls`, then most of the time before `ttfb`. Assessment: remote service or application, medium. Why: setup completes; the delay accumulates after TLS, and first-byte delay can include server processing. Next: run the same read-only request from another known-good machine.

**Internal hostname fails after joining a VPN.** Observed: no resolver for the internal domain in `scutil --dns` (or `resolvectl status`); `dig` times out; a known internal IP is reachable. Assessment: DNS, high if the scoped resolver is demonstrably absent, medium if not. Next: ask the network owner for the expected VPN resolver settings; do not edit DNS by hand.

**Connection refused on port 443 only from outside.** Observed: from the host, `ss` shows the service listening on `127.0.0.1:8443` only, and the proxy is down. Assessment: remote host, high. Next: start the proxy per its runbook (needs a yes) and re-test from outside.
