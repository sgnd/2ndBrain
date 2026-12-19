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
- A service that listens on a public address but should not (for example something on `0.0.0.0:8080`): prefer to rebind it to `127.0.0.1` or a private address in its own configuration over adding a block rule. A rebind does not touch the firewall, so it cannot cut off your own access, and the port stays closed if the firewall is later flushed or reset. Show the person the config line and the way back (the old value), restart only after their yes, then check with `ss -tlnp` and from outside. A Docker container is rebound by publishing `127.0.0.1:8080:8080`. A firewall rule on top of the rebind is allowed as a second layer.
- Docker published ports bypass ufw and plain INPUT rules because Docker writes its own iptables rules. Restrict with the `DOCKER-USER` chain, or publish to `127.0.0.1` and proxy. Check this on any Docker host.
- IPv6 has its own rules. A host protected on IPv4 and open on IPv6 is open.

### Changing a firewall over the connection you depend on

A firewall change made over the only way into a host can cut that way off, and nobody may be able to log in again to fix it. What holds:

1. **The person says yes to the exact command.** A firewall change made over the only access path is one of the changes that always needs the person's explicit yes (`SKILL.md`, section 2). Show the exact command first, with what it changes and how to undo it by hand. A yes covers that command, not the next one.
2. **A second way in, used today.** Before the change, the person confirms a second, independent way in that does not pass through this firewall: the provider's console, or out-of-band access to the machine. They confirm that they have logged in through it today. If there is none, do not make the change: say so and stop.
3. **Read first.** The current rules ("Read first" above). Which backend is live: `sudo iptables -V` prints `nf_tables` or `legacy`, and rules of the legacy variant do not show in `nft list ruleset`. Which program owns which tables or chains: a container runtime (Docker writes its own chains and NAT rules), a ban tool such as fail2ban, a VPN. Change the host with the tool it already uses, and leave the tables and chains of other programs alone.
4. **One rule at a time.** Add or remove one rule, check it, then the next. Never flush or reset as a first move (`flush ruleset`, `iptables -F`, `ufw --force reset`): that drops your own allow rule and, on a container host, the runtime's NAT rules with it. Never change a default policy and a rule in the same step: the rule that allows your own access goes in first, and is tested, before a default deny takes effect.
5. **Test from a second session.** Keep the first session open. Open a new SSH session from a second terminal and test each required service from outside, before anything else is done. If the new session fails, undo the change from the first one.
6. **Prefer the platform's own rollback.** Where the platform ships its own tested rollback, for example a confirm-or-revert apply tool such as `iptables-apply` on Debian-family systems, prefer it to anything written by hand. Read its manual page on the server first: whether it still restores when your SSH session drops depends on how it handles the hang-up.
7. **A timed revert as a second net, never the first.** Where the platform has no rollback of its own, use `fw-try` below: it saves the rules, makes the change undo itself after a set time unless you confirm, and is tested for nftables, iptables and ufw. It does not replace step 2: a revert that fires restores the rules, but cannot help when the host itself hangs or the change stops the timer. Do not write another one by hand.

Persisting the rules is a change of its own, made the way the distribution expects (`/etc/nftables.conf` and the `nftables` service, `iptables-persistent`, or ufw's own files). Say whether the behaviour after a reboot was tested.

Everyday ufw commands (each change needs the person's yes, as above):

```bash
sudo ufw status numbered
sudo ufw limit from 203.0.113.0/24 to any port 22 proto tcp   # replace with your own range; allowed only from it, rate limited; add before enabling
sudo ufw allow 443/tcp
sudo ufw enable                      # only after the SSH allow rule exists
sudo ufw delete <number>             # remove a rule; check the number first
```

`ufw --force reset` and `ufw --force enable` remove or apply rules without asking. Both need the person's yes with the exact rule set.

### A timed revert: fw-try

`fw-try` saves the firewall rules, then restores them after a set time unless you confirm the change. Use it for one change at a time, after steps 1 to 5 above, with the person's yes to the whole sequence (start, the change, confirm). Copy the script to the host as `/root/fw-try` (mode 0700), read it there, and run it as root.

How to use it:

1. `sh /root/fw-try start nft 120` (or `iptables`, `ufw`): saves the rules and arms the revert. Pick a time long enough to test from a second session, short enough to wait out: 60 to 300 seconds.
2. Make the one change.
3. From a second session, test every service that must still work.
4. Works: `sh /root/fw-try confirm`. It answers `confirmed` and the change stays; persist it as the distribution expects. It answers `the revert already ran` (exit 2) when the time ran out first: the change is gone, the saved rules are back; start again with more time.
5. Does not work, or you are cut off: wait. The rules come back by themselves, even when your session dropped.

What it does and does not do:

- One change at a time: a second `start` is refused while a change is armed or its result has not been read (`fw-try status`).
- Confirm and revert cannot both win: whichever comes first takes a lock (`mkdir`, atomic), and the other reports what happened. A confirm that comes in the same second as the revert waits up to 60 seconds for it to finish. It says the rules are back only when the revert reported so; otherwise it says the state is unknown (exit 1) and keeps the saved copy in `/run/fw-try`.
- The timer runs in a session of its own (`setsid`), so a dropped SSH connection or a closed terminal does not stop it. A reboot clears `/run`; rules that were not persisted are gone after a reboot anyway.
- nftables: before arming, it checks that nft can load the saved rule set back, and refuses otherwise. On a host where iptables-nft rules use a match nft cannot print (common with a container runtime), use the `iptables` backend. The whole saved rule set is put back in one transaction, so it also undoes changes another program made during the wait (a container runtime adding rules for a container it started). Start no container during the wait.
- iptables: IPv4 and IPv6 are saved with `iptables-save` and put back with `iptables-restore`. A table that was empty when saved and is in use now is emptied, with its built-in chains back to ACCEPT, because `iptables-restore` leaves alone a table its file does not name.
- ufw: `/etc/ufw` and the default policy file `/etc/default/ufw` are saved and put back, and ufw is left enabled or disabled as it was.
- It cannot help when the host hangs, when the change stops the timer's own process, or when the change is made with another tool than the backend named at start. Step 2 stays.

<!-- fw-try begins: scripts/test-firewall-revert.sh runs exactly this block -->
```sh
#!/bin/sh
# fw-try: one firewall change that undoes itself unless confirmed. Run as root.
#   fw-try start <nft|iptables|ufw> <seconds>   save the rules, arm the revert
#   fw-try confirm                               keep the change, or say the revert already ran
#   fw-try status                                what is armed, or what happened
set -eu
D=/run/fw-try
die() { echo "fw-try: $*" >&2; exit 1; }

save() {
  case $1 in
    nft) nft list ruleset > "$D/saved.nft" || return 1
         { echo 'flush ruleset'; cat "$D/saved.nft"; } | nft -c -f - >/dev/null 2>&1 ||
         { echo "fw-try: nft cannot load these rules back (an iptables-nft rule with an xt match?): use the iptables backend" >&2; return 1; } ;;
    iptables) iptables-save > "$D/saved.v4" && ip6tables-save > "$D/saved.v6" ;;
    ufw) mkdir "$D/ufw" && cp -a /etc/ufw "$D/ufw/etc-ufw" && cp -a /etc/default/ufw "$D/ufw/default-ufw" &&
         if ufw status | grep -q '^Status: active'; then echo active; else echo inactive; fi > "$D/ufw/state" ;;
    *) return 1 ;;
  esac
}

# iptables-restore replaces only the tables in its file: a table that was empty when saved, and is in use now, is
# emptied first, with its built-in chains back to ACCEPT, the state of a table nobody has written to.
restore_ipt() {
  for t in $("$1-save" | sed -n 's/^\*//p'); do
    grep -qx "\*$t" "$2" && continue
    "$1" -t "$t" -F && "$1" -t "$t" -X || return 1
    for c in $("$1" -t "$t" -S | sed -n 's/^-P \([^ ]*\) .*/\1/p'); do "$1" -t "$t" -P "$c" ACCEPT || return 1; done
  done
  "$1-restore" < "$2"
}

restore() {
  case $(cat "$D/backend") in
    nft) { echo 'flush ruleset'; cat "$D/saved.nft"; } | nft -f - ;;
    iptables) restore_ipt iptables "$D/saved.v4" && restore_ipt ip6tables "$D/saved.v6" ;;
    ufw) rm -rf /etc/ufw && cp -a "$D/ufw/etc-ufw" /etc/ufw && cp -a "$D/ufw/default-ufw" /etc/default/ufw &&
         if [ "$(cat "$D/ufw/state")" = active ]; then ufw --force enable >/dev/null && ufw reload >/dev/null
         else ufw disable >/dev/null; fi ;;
  esac
}

case ${1:-} in
start)
  [ $# -eq 3 ] || die "usage: fw-try start <nft|iptables|ufw> <seconds>"
  case $2 in nft|iptables|ufw) ;; *) die "the backend is nft, iptables or ufw" ;; esac
  case $3 in ''|*[!0-9]*) die "the time is a whole number of seconds" ;; esac
  [ -f "$0" ] && [ -r "$0" ] || die "run it from a file: sh /root/fw-try start ..."
  mkdir "$D" 2>/dev/null || die "a change is armed, or its result was not read: fw-try status"
  echo "$2" > "$D/backend"
  id=$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n'); echo "$id" > "$D/id"
  save "$2" || { rm -rf "$D"; die "could not save the $2 rules: nothing armed"; }
  cp "$0" "$D/fw-try" || { rm -rf "$D"; die "could not copy the script: nothing armed"; }
  setsid sh "$D/fw-try" _fire "$3" "$id" </dev/null >"$D/timer.log" 2>&1 &
  echo $! > "$D/timer.pid"
  echo "armed: the $2 rules go back in $3 s unless you run: fw-try confirm" ;;
_fire)
  sleep "$2"
  [ "$(cat "$D/id" 2>/dev/null)" = "$3" ] || exit 0
  mkdir "$D/decided" 2>/dev/null || exit 0
  echo fired > "$D/outcome"
  if restore; then echo "restored $(date -u +%FT%TZ)" >> "$D/outcome"
  else echo "RESTORE FAILED $(date -u +%FT%TZ): restore the saved rules in $D by hand" >> "$D/outcome"; fi ;;
confirm)
  [ -d "$D" ] || die "nothing is armed"
  if mkdir "$D/decided" 2>/dev/null; then
    pid=$(cat "$D/timer.pid"); kill -TERM "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    rm -rf "$D"; echo "confirmed: the change stays; persist it the way the distribution expects"
  else
    n=0; until grep -q -e restored -e FAILED "$D/outcome" 2>/dev/null || [ $n -ge 60 ]; do sleep 1; n=$((n + 1)); done
    cat "$D/outcome" 2>/dev/null
    if grep -q restored "$D/outcome" 2>/dev/null; then
      rm -rf "$D"; echo "the revert already ran: the change is gone, the saved rules are back"; exit 2
    fi
    echo "fw-try: the revert started but did not report success: the rules are unknown; the saved copy stays in $D" >&2
    exit 1
  fi ;;
status)
  [ -d "$D" ] || { echo "nothing is armed"; exit 0; }
  echo "backend: $(cat "$D/backend")"
  if [ -f "$D/outcome" ]; then cat "$D/outcome"; echo "read it with: fw-try confirm"
  elif kill -0 "$(cat "$D/timer.pid")" 2>/dev/null; then echo "armed: waiting for confirm"
  else echo "the timer is gone and nothing was decided: check the rules by hand, then remove $D"; fi ;;
*) die "usage: fw-try start <nft|iptables|ufw> <seconds> | confirm | status" ;;
esac
```
<!-- fw-try ends -->

### Example nftables rule set (for reading, not to apply)

This shows what a default-deny rule set that allows SSH over IPv4 from one range looks like. It is a reading example, not something to load on a host. It has no `flush` line on purpose: rule 4 above forbids flushing, and the example lives in a table of its own name, so it does not touch the tables of other programs.

```nft
table inet host_filter {
  chain input {
    type filter hook input priority 0; policy drop;
    ct state established,related accept
    ct state invalid drop
    iif "lo" accept
    ip protocol icmp icmp type { echo-request, destination-unreachable, time-exceeded } limit rate 10/second accept
    meta l4proto ipv6-icmp accept
    tcp dport 22 ip saddr { 203.0.113.0/24 } ct state new limit rate 6/minute accept   # example range
    tcp dport { 80, 443 } accept
    counter limit rate 5/minute log prefix "nft-drop: "
  }
  chain forward { type filter hook forward priority 0; policy drop; }
  chain output  { type filter hook output  priority 0; policy accept; }
}
```

- The table name `host_filter` is made up. Check `sudo nft list tables` first and pick a name that no program uses. Loading a table that already exists adds rules to it instead of replacing it.
- Do not put a `flush ruleset` line at the top of a file you persist (for example `/etc/nftables.conf`): it removes every table on the host at boot, also those of a container runtime.
- A packet accepted here can still be dropped by a chain in another table. Read the whole ruleset ("Read first") before you decide that a port is open.
- SSH is allowed over IPv4 only: whoever reaches the host over IPv6 is locked out by it.
- In the last rule the statements run left to right: the counter counts every dropped packet and the limit then throttles the log lines (verify the statement order against nft(8) for your version).
- Allow ICMPv6 fully: neighbour discovery needs it. A monitoring system that scrapes the host needs a rule of its own.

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

Installing certbot follows the install rule in `SKILL.md`: show the exact package-manager command with the version from the distribution and what changes on the host, and run it when the person gave that exact command with a pinned version, or says yes to the one shown, without asking again. Then:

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

### Rolling back a certificate change

A new certificate can break clients while the old one still works: a wrong chain, a wrong name, a key that does not match. Prepare the way back before the change.

- Keep the old files. With certbot, `/etc/letsencrypt/live/<name>/` holds symlinks into `/etc/letsencrypt/archive/<name>/`, which keeps the earlier numbered versions. Do not edit the `live/` links by hand. For a certificate that is installed by hand, copy the current certificate and key pair to a root-only directory (mode 0600 for the key) before you replace them, and tell the person where the copy is. Do not print the key.
- Check the new pair before the reload. The certificate and key must match, and `sudo nginx -t` must pass.
- After the reload, run the read-only checks above from outside: the name, the dates and the chain as served. A reload that fails or serves the wrong name is the signal to go back.
- To go back: put the old pair back in the same paths (for certbot, point the service files at the previous archive version only with the person's yes), run `sudo nginx -t`, reload, and check from outside again. Reloading keeps open connections, so it is the safe way back.
- A failed renewal leaves the old certificate in place and in use. That is a monitoring problem (alert under 14 days), not a rollback.
- Revoking or deleting a certificate (`certbot revoke`, `certbot delete`) cannot be undone and needs the person's yes with the exact command.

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
