# Secure Go: files and archives, worked examples

Adapted from `references/filesystem.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

`secure-go.md` says to confine file access to one root and to avoid the `filepath.Join` plus `HasPrefix` check. This file shows the code, and the cases around it: archives, decompression, temporary files and modes.

## Reading a file chosen by the client

Wrong, the client chooses the path:

```go
full := filepath.Join("/var/www", filename)   // filename "../../etc/passwd" leaves the folder
http.ServeFile(w, r, full)
```

Also wrong, a prefix check:

```go
if !strings.HasPrefix(filepath.Clean(full), filepath.Clean(baseDir)) { // "/data-old" passes for "/data"; symlinks pass
    return errors.New("access denied")
}
```

Right, where the `go` line is 1.24 or higher, `os.Root` confines every operation to one directory and refuses `..` and symlinks that lead out:

```go
func readPublic(name string) ([]byte, error) {
    const maxSize = 10 << 20 // 10 MiB
    root, err := os.OpenRoot("/var/www/public")
    if err != nil {
        return nil, err
    }
    defer root.Close()
    f, err := root.Open(name) // also root.Create, root.OpenFile, root.Stat
    if err != nil {
        return nil, err
    }
    defer f.Close()
    data, err := io.ReadAll(io.LimitReader(f, maxSize+1))
    if err != nil {
        return nil, err
    }
    if len(data) > maxSize {
        return nil, errors.New("file too large") // the extra byte shows there was more
    }
    return data, nil
}
```

To serve files over HTTP from a root, `root.FS()` gives an `fs.FS` that keeps the same confinement, so `http.FileServerFS(root.FS())` serves only what is under the root. Keep the `root` open for the life of the server. Do not pass a request-derived path to `http.ServeFile` with a joined path.

`os.Root` is not a sandbox. It does not stop bind mounts, device files or some special filesystems, so choose a root that attackers cannot mount into, and reject files that are not regular.

Right, for an older `go` line, a lexical check (it does not see symlinks, so it needs a tree that nobody else can change):

```go
func safeJoin(baseDir, userPath string) (string, error) {
    if userPath == "" || !filepath.IsLocal(userPath) { // rejects "..", absolute paths, empty names
        return "", errors.New("invalid relative path")
    }
    full := filepath.Join(baseDir, userPath)
    rel, err := filepath.Rel(baseDir, full)
    if err != nil || rel == ".." || strings.HasPrefix(rel, ".."+string(os.PathSeparator)) {
        return "", errors.New("path escapes base directory")
    }
    return full, nil
}
```

`filepath.IsLocal` needs Go 1.20. Between the check and the open, someone with write access to the tree can swap a folder for a symlink: that is the reason to prefer `os.Root`.

## Extracting an archive

Wrong, the entry name decides where the file goes (zip slip):

```go
for _, f := range reader.File {
    out, _ := os.Create(filepath.Join(dest, f.Name)) // f.Name may be "../../home/user/.bashrc"
    // ...
}
```

Right, with `os.Root`, skipping anything that is not a plain file, with a count and a size limit:

```go
func extract(r *zip.Reader, destDir string) error {
    const (
        maxFiles = 10_000
        maxTotal = 500 << 20 // bytes after decompression
    )
    if len(r.File) > maxFiles {
        return errors.New("too many files")
    }
    root, err := os.OpenRoot(destDir)
    if err != nil {
        return err
    }
    defer root.Close()

    var total int64
    for _, f := range r.File {
        if !f.Mode().IsRegular() { // skips symlinks, devices, and directory entries
            continue
        }
        if dir := filepath.Dir(f.Name); dir != "." {
            if err := root.MkdirAll(dir, 0o750); err != nil { // Go 1.25; on 1.24 create each level with root.Mkdir
                return err
            }
        }
        src, err := f.Open()
        if err != nil {
            return err
        }
        dst, err := root.OpenFile(f.Name, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0o640) // rejects names that escape
        if err != nil {
            src.Close()
            return err
        }
        n, err := io.Copy(dst, io.LimitReader(src, maxTotal-total+1))
        src.Close()
        if cerr := dst.Close(); err == nil {
            err = cerr
        }
        if err != nil {
            return err
        }
        if total += n; total > maxTotal {
            return errors.New("archive too large after decompression")
        }
    }
    return nil
}
```

For an older `go` line, check each name with `safeJoin` (above) before any file is made, and still skip non-regular entries. Do not trust the sizes an archive reports about itself.

## A decompression bomb

A few kilobytes can expand to gigabytes. Cap what you read, and treat hitting the cap as an error, not as the end of the data.

Wrong:

```go
gr, _ := gzip.NewReader(f)
out, _ := os.Create(dst)
io.Copy(out, gr) // no limit
```

Right:

```go
const maxSize = 100 << 20 // 100 MiB

n, err := io.Copy(out, io.LimitReader(gr, maxSize+1))
if err != nil {
    return fmt.Errorf("decompressing: %w", err)
}
if n > maxSize {
    return errors.New("decompressed size limit exceeded") // the extra byte shows there was more
}
```

`io.LimitReader` ends with a plain `io.EOF` at the limit, so reading one byte more than you allow is how you tell a file that fits from one that was cut. The same applies to `zip` and `tar` entries and to an HTTP body (`http.MaxBytesReader` returns an error for you).

## Temporary files

Wrong, a fixed name in a shared folder (another user can create it first, or make it a symlink):

```go
f, _ := os.Create("/tmp/myapp.temp")
```

Right:

```go
f, err := os.CreateTemp("", "myapp-*.tmp") // random name, mode 0600, created exclusively
if err != nil {
    return err
}
defer os.Remove(f.Name())
defer f.Close()
```

For a private folder, `os.MkdirTemp`. In tests, use `t.TempDir()`.

## Modes

Wrong:

```go
os.OpenFile("config.json", os.O_CREATE|os.O_WRONLY, 0o644)  // readable by every user on the machine
os.MkdirAll("/var/myapp/cache", 0o777)                      // writable by every user
os.OpenFile("app.log", os.O_CREATE|os.O_WRONLY, 0o666)      // writable by every user
```

Right:

| What | Mode |
|---|---|
| Secrets, keys, tokens, private data | `0o600` |
| A log file written by one service | `0o640` (owner writes, group reads) |
| A folder for one service | `0o750` |
| Public static content | `0o644`, and `0o755` for its folders |

```go
os.OpenFile("config.json", os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0o600)
os.MkdirAll("/var/myapp/cache", 0o750)
```

The mode you pass is reduced by the process `umask`, so it can only be narrower than you wrote. A file that already exists keeps its old mode: call `Chmod` when a mode must be exact.

## Checks

- [ ] Every path that comes from outside goes through `os.Root` or `safeJoin`; no `HasPrefix` check.
- [ ] Archive entries are checked by name, type, count and total size.
- [ ] Decompressed output has a limit, and reaching it is an error.
- [ ] Temporary files come from `os.CreateTemp` or `os.MkdirTemp`.
- [ ] Private files are `0o600`; nothing is `0o666` or `0o777`.
