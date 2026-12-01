# Secure Go: cryptography, worked examples

Adapted from `references/cryptography.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

`secure-go.md` has the short rules (no own ciphers, `crypto/rand`, Argon2id or bcrypt, no `InsecureSkipVerify`). This file has the choices behind them and the code. Algorithm advice ages: when a value below matters for a real decision, ask the person to check it against a current guide such as the OWASP cheat sheets, or ask first before you fetch one, because the numbers may be out of date.

## Which primitive for which job

| Job | Use | Avoid | Reason |
|---|---|---|---|
| Encrypt data | AES-256-GCM, or ChaCha20-Poly1305 | DES, 3DES, RC4, AES without authentication (ECB, plain CBC) | ECB shows patterns, DES and RC4 are broken, and unauthenticated modes let an attacker change the ciphertext unseen |
| Hash a password | Argon2id first, then scrypt, bcrypt, PBKDF2 | MD5, SHA-1, plain SHA-256 | A fast hash is fast to guess; a memory-hard one is slow on a graphics card too |
| Check a message was not changed | HMAC-SHA256 | HMAC-MD5, HMAC-SHA1, Poly1305 on its own | The old hashes have known weaknesses. Poly1305 is safe only inside an AEAD such as ChaCha20-Poly1305, not as a general MAC |
| Sign | Ed25519, ECDSA P-256; RSA-PSS if RSA is required | RSA keys under 2048 bits | Small RSA keys can be factored |
| Agree on a key | X25519, ECDH P-256 | Encrypting a key with static RSA | Fresh keys per session give forward secrecy |
| Random bytes | `crypto/rand` | `math/rand` | `math/rand` output can be predicted |
| Transport | TLS 1.2 or higher, 1.3 where both sides can | SSL, TLS 1.0 and 1.1 | Known attacks on the old versions |
| Plain checksum, no attacker | SHA-256 | MD5, SHA-1 | Also the right choice when a name says "digest" and nothing secret is involved |

RSA PKCS1v1.5 is a real risk for encryption (padding oracles). For signatures it is not broken, but PSS is the better choice for a new design.

## Key sizes

| Algorithm | Minimum | Recommended |
|---|---|---|
| RSA | 2048 bits | 3072 or 4096 bits |
| AES | 128 bits | 256 bits |
| ECDSA | P-256 (about 128 bits of security) | P-256, or Ed25519 |

Wrong, a key that is too small:

```go
key, err := rsa.GenerateKey(rand.Reader, 1024)
```

Right:

```go
key, err := rsa.GenerateKey(rand.Reader, 3072)
if err != nil {
    return nil, fmt.Errorf("generating key: %w", err)
}
```

## Authenticated encryption with AES-GCM

Go has no "ECB mode" function: the mistake is to call `block.Encrypt` on each 16-byte block yourself, which gives equal ciphertext for equal blocks. Use GCM, with a fresh random nonce for every message, stored in front of the ciphertext.

Wrong:

```go
block, _ := aes.NewCipher(key)
for i := 0; i+aes.BlockSize <= len(data); i += aes.BlockSize {
    block.Encrypt(out[i:], data[i:])          // ECB: patterns show through, no authentication
}
nonce := []byte("fixed_nonce!")                 // a repeated nonce under one key breaks GCM completely
```

Right:

```go
func encrypt(key, plaintext []byte) ([]byte, error) {
    block, err := aes.NewCipher(key) // key length 16, 24 or 32 bytes
    if err != nil {
        return nil, err
    }
    aead, err := cipher.NewGCM(block)
    if err != nil {
        return nil, err
    }
    nonce := make([]byte, aead.NonceSize())
    if _, err := rand.Read(nonce); err != nil {
        return nil, err
    }
    return aead.Seal(nonce, nonce, plaintext, nil), nil // nonce || ciphertext || tag
}

func decrypt(key, data []byte) ([]byte, error) {
    block, err := aes.NewCipher(key)
    if err != nil {
        return nil, err
    }
    aead, err := cipher.NewGCM(block)
    if err != nil {
        return nil, err
    }
    if len(data) < aead.NonceSize() {
        return nil, errors.New("ciphertext too short")
    }
    nonce, sealed := data[:aead.NonceSize()], data[aead.NonceSize():]
    return aead.Open(nil, nonce, sealed, nil) // fails if anything was changed
}
```

- The last argument of `Seal` and `Open` is additional authenticated data. Put the context in it (a record id, a version) so that a ciphertext cannot be moved to another record unseen.
- Random 96-bit nonces are safe only for a limited number of messages per key (about 2^32). Rotate the key well before that.
- On a failed `Open`, return a generic error and stop. Do not use the partial output.

`golang.org/x/crypto/chacha20poly1305` has the same shape (`New(key)` with a 32-byte key, then `Seal` and `Open` with a nonce of `aead.NonceSize()` bytes). Use it where AES hardware support cannot be assumed. Both are `cipher.AEAD` values, so code that takes a `cipher.AEAD` works with either.

## Rotating keys: envelope encryption

Encrypt each record with its own data key (DEK), and encrypt the data key with a key-encryption key (KEK). Rotating the KEK then re-encrypts only the small data keys, not all the data.

```go
func envelopeEncrypt(kek, plaintext []byte) (encryptedDEK, ciphertext []byte, err error) {
    dek := make([]byte, 32)
    if _, err := rand.Read(dek); err != nil {
        return nil, nil, err
    }
    if ciphertext, err = encrypt(dek, plaintext); err != nil {
        return nil, nil, err
    }
    if encryptedDEK, err = encrypt(kek, dek); err != nil {
        return nil, nil, err
    }
    return encryptedDEK, ciphertext, nil
}

func envelopeDecrypt(kek, encryptedDEK, ciphertext []byte) ([]byte, error) {
    dek, err := decrypt(kek, encryptedDEK)
    if err != nil {
        return nil, err
    }
    return decrypt(dek, ciphertext)
}
```

Store a key version next to the encrypted data key, so that old and new KEKs can both be read during a rotation. The KEK itself comes from a secret store or a key service, never from source (`secure-go-secrets.md`).

## Hashes: MD5 and SHA-1

Wrong for anything an attacker can influence (signatures, tokens, integrity of downloads):

```go
sum := md5.Sum(data)
sum1 := sha1.Sum(data)
mac := hmac.New(md5.New, key)
```

Right:

```go
sum := sha256.Sum256(data)
mac := hmac.New(sha256.New, key)
```

Verify a MAC with `hmac.Equal`, not `==` or `bytes.Equal`: they stop at the first different byte and leak timing.

```go
func verify(key, message, got []byte) bool {
    mac := hmac.New(sha256.New, key)
    mac.Write(message)
    return hmac.Equal(got, mac.Sum(nil))
}
```

## Passwords

Wrong, a fast hash:

```go
sum := sha256.Sum256([]byte(password))
```

Right, Argon2id with a random salt, and the parameters stored with the hash so they can change later:

```go
const (
    argonTime    = 3
    argonMemory  = 64 * 1024 // KiB: 64 MiB
    argonThreads = 4
    argonKeyLen  = 32
)

func hashPassword(password string) (string, error) {
    salt := make([]byte, 16)
    if _, err := rand.Read(salt); err != nil {
        return "", err
    }
    key := argon2.IDKey([]byte(password), salt, argonTime, argonMemory, argonThreads, argonKeyLen)
    return fmt.Sprintf("$argon2id$v=%d$m=%d,t=%d,p=%d$%s$%s", argon2.Version,
        argonMemory, argonTime, argonThreads,
        base64.RawStdEncoding.EncodeToString(salt),
        base64.RawStdEncoding.EncodeToString(key)), nil
}
```

To verify, parse the stored parameters and salt, derive the key again with them, and compare with `subtle.ConstantTimeCompare`. Choose the cost by measuring on the real hardware: a login should take tens to hundreds of milliseconds. The numbers above are a starting point.

Other choices, if the repository already uses them:

| Function | Notes |
|---|---|
| bcrypt (`golang.org/x/crypto/bcrypt`) | `GenerateFromPassword` and `CompareHashAndPassword` handle salt and comparison. Only the first 72 bytes of the password count, and newer versions of the package reject longer ones. Use a cost of 12 or more. |
| scrypt | `scrypt.Key(password, salt, N, 8, 1, 32)`; a larger `N` costs more memory and time |
| PBKDF2 | `crypto/pbkdf2` in the standard library from Go 1.24: `pbkdf2.Key(sha256.New, password, salt, 600_000, 32)` takes the password as a `string` and returns the key and an error. Use it only where a standard requires it. |

From Go 1.24, `crypto/hkdf`, `crypto/pbkdf2` and `crypto/sha3` are in the standard library; older modules use `golang.org/x/crypto`. Check the `go` line before you choose.

## Random tokens

Wrong:

```go
b := make([]byte, 16)
mrand.Read(b) // math/rand: predictable
```

Right:

```go
func newToken() (string, error) {
    b := make([]byte, 32)
    if _, err := rand.Read(b); err != nil {
        return "", err // do not fall back to something weaker
    }
    return base64.RawURLEncoding.EncodeToString(b), nil
}
```

Store only a hash of a long-lived token (a session or API key) and compare in constant time, so a leaked database does not leak working tokens.

## TLS and SSH

Wrong:

```go
tr := &http.Transport{TLSClientConfig: &tls.Config{InsecureSkipVerify: true}}

cfg := &ssh.ClientConfig{HostKeyCallback: ssh.InsecureIgnoreHostKey()}
```

Right:

```go
tlsCfg := &tls.Config{
    MinVersion: tls.VersionTLS12,
    // leave CipherSuites and CurvePreferences unset unless a policy requires otherwise: the defaults are maintained
}

home, err := os.UserHomeDir()
if err != nil {
    return err
}
hostKeys, err := knownhosts.New(filepath.Join(home, ".ssh", "known_hosts")) // golang.org/x/crypto/ssh/knownhosts
if err != nil {
    return err
}
cfg := &ssh.ClientConfig{User: user, HostKeyCallback: hostKeys}
// or pin one key: ssh.FixedHostKey(publicKey)
```

A skipped certificate check, or an ignored host key, turns encryption into a show: anyone on the path can sit in the middle. If a test needs a self-signed certificate, add it to `RootCAs` for that test.

## Ignored crypto errors

Wrong, the code carries on unencrypted:

```go
ct, _ := encrypt(key, data)
send(ct) // ct is nil if encrypt failed
```

Right, fail closed:

```go
ct, err := encrypt(key, data)
if err != nil {
    return fmt.Errorf("encrypting record: %w", err)
}
send(ct)
```

## Checks

- [ ] Each job in the first table uses the listed primitive; nothing from the avoid column.
- [ ] Every GCM encryption has a fresh random nonce, and the key has a rotation plan.
- [ ] Passwords use a slow salted hash with stored parameters; verification is in constant time.
- [ ] Tokens and nonces come from `crypto/rand`.
- [ ] No `InsecureSkipVerify` and no ignored host key outside a throwaway test.
- [ ] Every crypto error is checked and fails closed.
