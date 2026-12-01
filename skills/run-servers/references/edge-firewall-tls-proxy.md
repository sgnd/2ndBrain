# Firewall, TLS certificates and reverse proxy

Read this when you review or change a host firewall, check or renew a certificate, or configure nginx (or a similar proxy) in front of an application. These are the three places where a small mistake takes a whole site offline or cuts your own access.

## 1. Firewall

### Read first

```bash
sudo nft list ruleset                 # nftables
sudo iptables-save                    # iptables (read only)
sudo ufw status verbose               # ufw
ss -tlnp                              # what actually listens
```

Find out what is in front of the host as well: a cloud provider's security group or firewall can block traffic before it reaches the host rules, and can also hide a bad host rule. Ask the person, or read the provider settings if you have access.

### Principles

- Default deny for incoming traffic, allow what the service needs, nothing else.
- Management access (SSH) is allowed from known addresses where possible, and the rule is added **before** the default-deny takes effect.
- Databases and admin ports are never open to the internet. Bind them to a private address or loopback and reach them through SSH or a private network.
- Allow established and related traffic and loopback; drop invalid packets.
- Rate-limit new SSH connections rather than hiding the port.
- Docker published ports bypass ufw and plain INPUT rules because Docker writes its own iptables rules. Restrict with the `DOCKER-USER` chain, or publish to `127.0.0.1` and proxy. Check this on any Docker host.
- IPv6 has its own rules. A host protected on IPv4 and open on IPv6 is open.

### Safe change procedure

Every firewall change gets a revert that fires by itself unless cancelled, and that keeps working when your SSH session drops (`SKILL.md`, section 4, move 4). The steps are the same for nftables, iptables and ufw; the commands for each follow the steps.

Pick one UTC time when you start, for example `20261201T0930Z`, and write it in place of `<UTC time>` in every command below. Every file of one change then has the same name, `/root/revert-<UTC time>`, with a different ending.

1. Find the backend: `sudo nft list ruleset`, `sudo iptables -V` (it prints `nf_tables` or `legacy`), `sudo ufw status verbose`. Change the host with the tool it already uses.
2. Save the current state as a revert file and check it ("Save and check" for your backend, below). Go on only when the last line says `ok`.
3. Write the new rules to a file and check the syntax without applying (`sudo nft -c -f new.nft`, or `sudo iptables-restore --test < new.rules`). Confirm the file holds an allow rule for your own SSH source and for every service that must stay up.
4. Ask the person, then test the revert on a harmless probe ("Test the revert first" for your backend). Do not go on if the probe does not disappear.
5. Ask the person, then schedule the revert for the real change ("Schedule" for your backend), and check that it exists: `systemctl list-timers revert-fw.timer` (or `sudo atq` for an `at` job).
6. Apply. Open a new SSH session in a second terminal while the first stays open. Test each required service from outside.
7. Cancel the revert only after step 6 passes, from that second session: `sudo systemctl stop revert-fw.timer` (or `sudo atrm <job number>`), then check that `systemctl list-timers revert-fw.timer` (or `sudo atq`) no longer lists it. If the revert fired before you cancelled it, the host is back on the saved state: start again at step 3.
8. Persist the rules the way the distribution expects (`/etc/nftables.conf` and the `nftables` service, `iptables-persistent`, or ufw's own files). Reboot behaviour is part of the change: say whether it was tested. A transient timer does not survive a reboot.

Each "Save and check" runs as one root shell: there is one sudo prompt before anything runs, and no second prompt can fail halfway through a pipeline and leave a revert file that holds only `flush ruleset`. Loaded, such a file would wipe the whole firewall, open the host and drop the container runtime's rules. The listing is therefore written to a file of its own first and must hold at least one table before the revert file is built from it. The revert file is written under a temporary name and gets its final name only after every check passes, so a file with the final name is always a checked one.

An empty firewall is the one case this procedure does not cover. When the host has no nftables or iptables ruleset at all, the save refuses, because a revert to "nothing" is not a revert: for nftables a file with only `flush ruleset` would wipe whatever the change added and anything else loaded since, and for iptables a file that names no table restores nothing. Stop and let the person decide, for example to keep the provider console open as the way back instead. (ufw is different: an inactive ufw is a known state, and its revert is `ufw disable`, below.)

Do not use the `iptables -F; iptables -X` or `flush ruleset` pattern on a remote host without the revert in place. On a Docker host a flush also removes Docker's NAT rules and breaks every container's networking; the revert file restores them only if they were in the saved ruleset (iptables-legacy rules do not show in `nft list ruleset`, so check which backend Docker writes to).

### nftables

**Save and check.**

```bash
sudo sh -c '
  set -eu
  nft list ruleset > "$1.listing"
  if ! grep -q "^table " "$1.listing"; then
    echo "REFUSED: the ruleset listing is empty or holds no table; no revert file was written" >&2
    exit 1
  fi
  { echo "flush ruleset"; cat "$1.listing"; } > "$1.nft.check"
  nft -c -f "$1.nft.check"
  mv "$1.nft.check" "$1.nft"
  echo "revert file ok: $1.nft"
' sh /root/revert-<UTC time>
```

The file must start with `flush ruleset`, because the output of `nft list ruleset` alone only adds tables when it is loaded, and a new table with a drop policy would stay in force. `nft -f` loads a file as one transaction, so the flush and the load happen together or not at all.

What the operator sees:

| Case | Output | Revert file |
|---|---|---|
| Saved and checked | `revert file ok: /root/revert-<UTC time>.nft` | Written |
| The host has no ruleset | `REFUSED: the ruleset listing is empty or holds no table; ...` | Not written; see "An empty firewall" above |
| `sudo` or `nft list ruleset` failed | Their own error message, no `ok` line | Not written |
| The listing cannot be loaded back | An `nft` syntax error from the check, no `ok` line | Not written. Often rules written by iptables-nft that `nft` can print but not load (verify with the manual page on the server); this host cannot be reverted with `nft` alone, so ask the person |

**Schedule.** `sudo systemd-run --on-active=5min --unit=revert-fw /bin/sh -c 'nft -f /root/revert-<UTC time>.nft'`

**Test the revert first.**

```bash
sudo systemd-run --on-active=2min --unit=revert-fw-test /bin/sh -c 'nft -f /root/revert-<UTC time>.nft'
sudo nft add table inet revert_probe          # harmless: an empty table
sudo nft list tables | grep revert_probe      # present now
# wait 2 minutes, then:
sudo nft list tables | grep revert_probe      # no output: the revert replaced the ruleset
```

### iptables

**Save and check.** Both IPv4 and IPv6, in one root shell:

```bash
sudo sh -c '
  set -eu
  iptables-save > "$1.rules.check"
  ip6tables-save > "$1.rules6.check"
  for f in "$1.rules.check" "$1.rules6.check"; do
    if ! grep -q "^\*" "$f" || ! grep -q "^COMMIT" "$f"; then
      echo "REFUSED: $f names no table; no revert file was written" >&2
      exit 1
    fi
  done
  iptables-restore --test < "$1.rules.check"
  ip6tables-restore --test < "$1.rules6.check"
  mv "$1.rules.check" "$1.rules"
  mv "$1.rules6.check" "$1.rules6"
  echo "revert files ok: $1.rules $1.rules6"
' sh /root/revert-<UTC time>
```

The operator sees the same cases as for nftables: `revert files ok: ...`, or a `REFUSED: ...` line, or the error of the command that failed, and in the last three cases no file with the final name. A refusal for IPv6 alone is common on a host that only ever had IPv4 rules; it means IPv6 has no rules today, which is the empty case above, and the person decides.

`iptables-restore` flushes and replaces each table named in the file (unless you pass `--noflush`); a table that is not named in the file is left as it is.

**Schedule.** `sudo systemd-run --on-active=5min --unit=revert-fw /bin/sh -c 'iptables-restore < /root/revert-<UTC time>.rules; ip6tables-restore < /root/revert-<UTC time>.rules6'`

On Debian-family systems `iptables-apply` also restores the old rules unless you confirm in time, but it runs inside your SSH session, and whether it still restores when that session drops depends on how it handles the hang-up (verify with the manual page on the server). Use the timer; `iptables-apply` is at most a second layer.

**Test the revert first.**

```bash
sudo systemd-run --on-active=2min --unit=revert-fw-test /bin/sh -c 'iptables-restore < /root/revert-<UTC time>.rules; ip6tables-restore < /root/revert-<UTC time>.rules6'
sudo iptables -N REVERT_PROBE                 # harmless: an empty chain that nothing jumps to
sudo iptables -S REVERT_PROBE                 # prints: -N REVERT_PROBE
# wait 2 minutes, then:
sudo iptables -S REVERT_PROBE                 # an error that the chain does not exist: the revert replaced the table
```

### ufw (when the host already uses it)

ufw keeps its rules in files under `/etc/ufw` and loads them into the kernel. The revert copies those files back. Whether ufw was active before the change decides what the revert does, so the save records it.

**Save and check.**

```bash
sudo sh -c '
  set -eu
  ufw status | head -n 1 > "$1.ufw-state"
  if ! test -s /etc/ufw/user.rules; then
    echo "REFUSED: /etc/ufw/user.rules is missing or empty; no revert copy was made" >&2
    exit 1
  fi
  cp -a /etc/ufw "$1.ufw.check"
  mv "$1.ufw.check" "$1.ufw"
  echo "revert copy ok: $1.ufw, before the change: $(cat "$1.ufw-state")"
' sh /root/revert-<UTC time>
```

**Schedule**, by the state on the last line:

- `Status: active`: `sudo systemd-run --on-active=5min --unit=revert-fw /bin/sh -c 'cp -a /root/revert-<UTC time>.ufw/. /etc/ufw/ && ufw reload'`
- `Status: inactive` (you are about to enable it): `sudo systemd-run --on-active=5min --unit=revert-fw /bin/sh -c 'ufw disable; cp -a /root/revert-<UTC time>.ufw/. /etc/ufw/'`. This puts the host back to no ufw rules, which is how it was.

That `ufw reload` loads the rules again from the files in `/etc/ufw`, and that `ufw disable` asks no question when it runs without a terminal: verify with the manual page on the server. The probe below shows it on the host itself.

**Test the revert first.** Port 9 is the old discard service; check first that nothing listens on it (`ss -tln 'sport = :9'` prints only a header line).

```bash
sudo ufw show added | grep -w '9/tcp'         # no output before the probe
sudo systemd-run --on-active=2min --unit=revert-fw-test /bin/sh -c '<the command from "Schedule" for your state>'
sudo ufw deny 9/tcp                           # harmless: blocks a port nothing uses
sudo ufw show added | grep -w '9/tcp'         # present now
# wait 2 minutes, then:
sudo ufw show added | grep -w '9/tcp'         # no output: the revert restored the files
```

`ufw show added` lists the rules in ufw's files, also when ufw is inactive (verify with the manual page on the server).

Everyday ufw commands:

```bash
sudo ufw status numbered
sudo ufw limit from 203.0.113.0/24 to any port 22 proto tcp   # replace with your own range; allowed only from it, rate limited; add before enabling
sudo ufw allow 443/tcp
sudo ufw enable                      # only after the SSH allow rule exists
sudo ufw delete <number>             # remove a rule; check the number first
```

`ufw --force reset` and `ufw --force enable` remove or apply rules without asking. Both need the person's yes with the exact rule set.

### Without systemd: an `at` job

Where `systemd-run` is not available, `at` does the same if `atd` is running. Put the command from "Schedule" for your backend in the here-document:

```bash
sudo at now + 5 minutes <<'EOF'
nft -f /root/revert-<UTC time>.nft
EOF
```

`at` prints a job number. `sudo atq` lists the job; `sudo atrm <job number>` cancels it. Test it with the probe as above, with `now + 2 minutes`.

### What the probe test proves

A revert that has never run is a guess. The probe proves that the job fires without your session, runs as root, loads the file, and that loading it replaces the live state: something added after the save is gone.

It does not prove that:

- every live rule is in the saved file (rules from another backend, for example iptables-legacy rules on an nftables host, and rules a service such as Docker or fail2ban adds after the save are not);
- the services work after a revert: test them as in step 6;
- the revert survives a reboot: a transient timer does not;
- the revert undoes a change that is not only firewall rules (sshd, routes, the proxy).

To check the content as well on nftables, save `sudo nft -s list ruleset` before the probe and compare it with the same command after the revert; `-s` leaves out counter values, which change by themselves (verify the flag with the manual page on the server). Sets that a service fills while you wait can differ.

Keep a second way in (provider console or another session) until the real change has passed step 6.

### nftables skeleton

```nft
flush ruleset

table inet filter {
  chain input {
    type filter hook input priority 0; policy drop;
    ct state established,related accept
    ct state invalid drop
    iif "lo" accept
    ip protocol icmp icmp type { echo-request, destination-unreachable, time-exceeded } limit rate 10/second accept
    meta l4proto ipv6-icmp accept
    tcp dport 22 ip saddr { 203.0.113.0/24 } ct state new limit rate 6/minute accept   # replace with your own range
    tcp dport { 80, 443 } accept
    counter limit rate 5/minute log prefix "nft-drop: "
  }
  chain forward { type filter hook forward priority 0; policy drop; }
  chain output  { type filter hook output  priority 0; policy accept; }
}
```

This starts with `flush ruleset`, so use it only through the procedure above. In the last rule the statements run left to right: the counter counts every dropped packet and the limit then throttles the log lines (verify the statement order against nft(8) for your version). Allow ICMPv6 fully: neighbour discovery needs it. Add a rule for the monitoring system if one scrapes the host. Replace the example network with the real management range.

### Audit questions

- Which ports listen on non-loopback addresses, and is each one meant to?
- Does every allowed port have a named reason and owner?
- Is SSH reachable from the whole internet? If so, is key-only login enforced (`ssh-and-access.md`)?
- Do the cloud firewall and host firewall agree?
- Are rules persistent across reboot?

## 2. TLS certificates

### Read-only checks

```bash
# What the server presents (subject, issuer, validity)
openssl s_client -connect example.com:443 -servername example.com </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates

# Does it expire within 14 days? Exit code 0 means no, 1 means yes. Works on Linux and macOS.
openssl s_client -connect example.com:443 -servername example.com </dev/null 2>/dev/null \
  | openssl x509 -noout -checkend $((14*24*3600))

# Chain as served (look for a missing intermediate)
openssl s_client -connect example.com:443 -servername example.com -showcerts </dev/null 2>/dev/null | grep -E 's:|i:'

# Local file
openssl x509 -in /etc/letsencrypt/live/example.com/fullchain.pem -noout -subject -dates -ext subjectAltName
```

`-checkend` avoids date arithmetic, which differs between GNU and BSD `date`.

### Alert thresholds

The source guidance warned at 30 days and went critical at 7. With automatic renewal that starts at 30 days left, a 30-day warning fires every renewal cycle. Alert when **fewer than 14 days** remain (renewal should have happened and has not) and critical under 7. Without automatic renewal, warn at 30.

### Let's Encrypt with certbot

Ask the person before installing certbot, and name the version from the distribution. Then:

```bash
sudo certbot certonly --nginx --test-cert -d example.com -d www.example.com   # staging run first
sudo certbot certonly --nginx -d example.com -d www.example.com               # real issue, after the staging run works
sudo certbot renew --dry-run                                         # test renewal (uses the staging server)
systemctl list-timers | grep -i certbot                              # renewal timer present and scheduled
sudo certbot certificates                                            # what is managed, expiry
```

- The first run registers an account with the certificate authority, sends an email address to it and accepts its terms of service on the person's behalf. Ask the person first, use the email address they give, and do not add `--agree-tos`, `-m` or `--non-interactive` yourself to get past the prompt.
- Test new setups against the staging endpoint (`--test-cert`) first: production has rate limits, and repeated failed attempts hit them (some limits last a week; verify the current limits on the authority's rate-limit page).
- Renewal needs the challenge to work: port 80 reachable for HTTP-01, or DNS API access for DNS-01 (wildcards need DNS-01).
- The renewal must reload the services that use the certificate. A deploy hook does it: `--deploy-hook "systemctl reload nginx"`, or a script in `/etc/letsencrypt/renewal-hooks/deploy/`. A renewed file that the process never re-reads leaves the old certificate in use until it expires.
- Serve `fullchain.pem`, not `cert.pem`. A missing intermediate works in a browser that caches it and fails in `curl` and mobile clients.
- DNS API tokens for DNS-01 live in a file with mode 0600, scoped to the one zone with edit-DNS permission and nothing else. The person creates it.
- Keep private keys at mode 0600, owned by root, never in a repository or a backup that is not encrypted.
- A certificate inventory (hostname, issuer, expiry, where it is renewed, who owns it) avoids the surprise expiry of the forgotten host.

### Server TLS settings

- Allow TLS 1.2 and 1.3 only.
- Take the current "intermediate" profile from the Mozilla server-side TLS guidelines for cipher lists, instead of copying lists from articles (they age). Ask the person for the current profile text or mark the list as unverified.
- `ssl_prefer_server_ciphers off;` with modern profiles: clients choose among equally strong options. (One of the source skills had `on` and another `off`; `off` is the current recommendation.)
- OCSP stapling: Let's Encrypt has ended its OCSP service (verify the date on its site), so stapling is pointless for its certificates. Check your authority's current position before enabling.
- HSTS: `Strict-Transport-Security: max-age=63072000; includeSubDomains` only after every subdomain serves HTTPS, because browsers will refuse plain HTTP for the whole period. Add `preload` only on a deliberate decision: removal from the preload list takes months.
- Redirect HTTP to HTTPS in a separate `server` block, and keep `/.well-known/acme-challenge/` reachable when HTTP-01 is in use.
- To test a configuration from outside without special tools, `openssl s_client -connect host:443 -tls1_2` and `-tls1_3` show whether each version negotiates. A public scanner gives a fuller grade; the person decides whether to send the hostname to it.

## 3. Reverse proxy (nginx examples)

### Validate and apply

```bash
sudo nginx -t                    # syntax and file check, run before every reload
sudo systemctl reload nginx      # graceful: keeps connections, applies the new config
sudo nginx -T | head -200            # the full merged configuration (pipe to grep -n to find a directive)
tail -n 50 /var/log/nginx/error.log
```

`nginx -t` passing means the syntax is valid, not that the behaviour is right: test a request after the reload.

### Basic TLS proxy

```nginx
server {
    listen 80;
    server_name app.example.com;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl;
    http2 on;
    server_name app.example.com;

    ssl_certificate     /etc/letsencrypt/live/app.example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/app.example.com/privkey.pem;
    ssl_protocols       TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers off;
    ssl_session_cache   shared:SSL:10m;
    ssl_session_tickets off;

    add_header X-Content-Type-Options nosniff always;
    add_header Referrer-Policy strict-origin-when-cross-origin always;
    add_header X-Frame-Options DENY always;

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host              $host;
        proxy_set_header X-Real-IP         $remote_addr;
        proxy_set_header X-Forwarded-For   $remote_addr;
        proxy_set_header X-Forwarded-Proto $scheme;

        proxy_connect_timeout 5s;
        proxy_read_timeout    60s;
        proxy_send_timeout    60s;
    }
}
```

Notes:

- `http2 on;` is the form for current nginx; the older `listen 443 ssl http2;` warns on new versions. Check `nginx -v`.
- Set `X-Forwarded-For` to `$remote_addr` (overwrite) when this proxy is the first hop, so a client cannot inject its own value. Use `$proxy_add_x_forwarded_for` only when a trusted proxy sits in front. The application must trust forwarded headers only from the proxy's address.
- Bind the backend to `127.0.0.1` or a private address, so nobody can reach it around the proxy and its limits.
- Without `X-Forwarded-Proto`, applications generate `http://` links and loop on redirects ("mixed content", too many redirects).
- `proxy_pass http://127.0.0.1:8080/;` with a trailing slash in a `location /api/` block strips the `/api/` prefix; without the slash it keeps it. This is the usual cause of "works at the root, 404 on the path".

### WebSockets

```nginx
location /ws/ {
    proxy_pass http://127.0.0.1:8080;
    proxy_http_version 1.1;
    proxy_set_header Upgrade    $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_set_header Host       $host;
    proxy_read_timeout 3600s;
}
```

The default 60 s read timeout closes idle sockets; raise it for these paths and use application pings.

### Rate limits

```nginx
# in http { }
limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;
limit_req_zone $binary_remote_addr zone=login:10m rate=1r/s;

# in location blocks
limit_req zone=api   burst=20 nodelay;
limit_req zone=login burst=5;
limit_req_status 429;
```

Per-address limits hit everyone behind a shared NAT. Choose the numbers from observed traffic, not from a template, and log rejections (`limit_req_log_level warn`).

### Admin paths

```nginx
location /admin/ {
    allow 203.0.113.0/24;   # replace with your own range
    deny  all;
    proxy_pass http://127.0.0.1:3000;
}
```

An IP allowlist is a second layer. The application still authenticates.

### Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| 502 | Upstream down or wrong address or port | `ss -tlnp`, service log, `proxy_pass` target |
| 504 | Upstream slower than `proxy_read_timeout` | Find the slow call first, raise the timeout only for the paths that need it |
| Redirect loop | App unaware of HTTPS | Send `X-Forwarded-Proto`; configure the app to trust the proxy |
| 404 on a sub-path only | Trailing slash in `proxy_pass` | Section 3 notes |
| Large uploads fail with 413 | `client_max_body_size` too small | Set it per location |
| WebSocket drops after a minute | Read timeout | Raise for the socket location |
| Real client address missing in logs | Forwarded headers not used by the app | Configure the app's trusted-proxy setting |
| Certificate renewed but browser shows the old one | Service not reloaded | Deploy hook with `systemctl reload nginx` |

Traefik or another proxy: the same questions apply (what is exposed, who terminates TLS, which headers are trusted, where limits live). Do not expose a proxy dashboard without authentication. Treat the Docker socket as root on the host: a read-only mount (`:ro`) only stops the file from being replaced, it does not limit the Docker API, so a container that can reach the socket can start a privileged container and own the host whatever the mount flag says. What does limit it is not mounting the socket at all, or putting a filtering socket proxy in between that allows only the few API calls the tool needs (verify the proxy's own documentation and its pinned version, and ask the person before adding one).
