# Secure Go: injection, worked examples

Adapted from `references/injection.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

`secure-go.md` has the basic rules: placeholders for SQL values, no shell, `html/template`. This file adds the cases where the basic rule is not enough: lists, names, filters, templates, and decoding. Fetching a URL that someone else chose (SSRF) is in `secure-go-network.md`. Each case has a wrong and a right form. Placeholder syntax depends on the driver: `$1` for Postgres drivers, `?` for MySQL and SQLite.

## A list of values: `IN (...)`

Wrong, the ids are joined into the statement text:

```go
query := fmt.Sprintf("SELECT id, name FROM app_user WHERE id IN (%s)", strings.Join(ids, ","))
```

Right, one placeholder per value:

```go
func usersByID(ctx context.Context, db *sql.DB, ids []int64) (*sql.Rows, error) {
    if len(ids) == 0 {
        return nil, errors.New("no ids") // "IN ()" is a syntax error: the caller answers an empty list without asking the database
    }
    placeholders := make([]string, len(ids))
    args := make([]any, len(ids))
    for i, id := range ids {
        placeholders[i] = fmt.Sprintf("$%d", i+1)
        args[i] = id
    }
    query := "SELECT id, name FROM app_user WHERE id IN (" + strings.Join(placeholders, ", ") + ")"
    return db.QueryContext(ctx, query, args...)
}
```

Only the placeholder numbers are built into the text, never a value. A database limits the number of parameters in one statement (Postgres: 65535), so cut a very long list into chunks.

Shorter, where the driver can send a slice as one array parameter (for example pgx; with `database/sql` and the `lib/pq` driver, wrap the slice in `pq.Array`): `WHERE id = ANY($1)`. Check what your driver supports. If the repository already uses `sqlx`, `sqlx.In` expands the list and `db.Rebind` turns `?` into `$1, $2, ...`.

## A column name or a sort order

Placeholders carry values, not names or keywords. A name that comes from input is chosen from a list in code.

Wrong:

```go
query := fmt.Sprintf("SELECT id, name FROM app_user ORDER BY %s %s", sortCol, sortDir)
```

Right:

```go
var sortColumns = map[string]string{"name": "name", "created": "created_at", "email": "email"}

col, ok := sortColumns[sortCol]
if !ok {
    col = "created_at" // or return an error for an unknown value
}
dir := "ASC"
if sortDir == "desc" {
    dir = "DESC"
}
query := "SELECT id, name FROM app_user ORDER BY " + col + " " + dir
```

The map turns what the client typed into what the code owns. A test that sends a hostile value and expects the default catches a later change that bypasses the map.

## A filter that varies: a WHERE builder

Build the text from fixed fragments, and put every value in the argument list. The placeholder number comes from the length of the list, so it cannot drift.

```go
func findUsers(ctx context.Context, db *sql.DB, name string, minAge int) (*sql.Rows, error) {
    var conds []string
    var args []any
    add := func(cond string, v any) {
        args = append(args, v)
        conds = append(conds, fmt.Sprintf(cond, len(args))) // cond holds one %d for the placeholder number
    }
    if name != "" {
        add("name = $%d", name)
    }
    if minAge > 0 {
        add("age >= $%d", minAge)
    }
    query := "SELECT id, name, age FROM app_user"
    if len(conds) > 0 {
        query += " WHERE " + strings.Join(conds, " AND ")
    }
    return db.QueryContext(ctx, query+" ORDER BY id LIMIT 100", args...)
}
```

Every fragment is a constant in the code. For a "contains" search, put the wildcards inside the value (`"%" + escaped + "%"`) and escape `%`, `_` and `\` in what the person typed, or they become wildcards of their own. Drivers and query builders (`sqlx`, `pgx`) give named parameters and list expansion that make this easier: use them when the repository already has them.

## Running a command

Passing arguments separately (`secure-go.md`) stops shell parsing. It does not stop the tool from reading an argument as an option, and often the command is not needed at all.

Wrong:

```go
exec.Command("sh", "-c", "rm -f /tmp/"+filename).Run()
```

Better, the standard library does the job:

```go
if filepath.Base(filename) != filename || filename == "." || filename == ".." {
    return errors.New("invalid file name")
}
if err := os.Remove(filepath.Join(os.TempDir(), filename)); err != nil && !errors.Is(err, fs.ErrNotExist) {
    return fmt.Errorf("removing %s: %w", filename, err)
}
```

When a command is needed, give the name and each argument separately, put `--` before a value that came from outside where the tool supports it, validate the value first, and use `exec.CommandContext` so the command stops with the request. Do not let input choose the program name.

## Templates and HTML

Wrong, HTML written by hand from a value:

```go
fmt.Fprintf(w, "<div>Welcome, %s!</div>", name)
```

Right, `html/template` escapes by context (text, attribute, URL, script):

```go
var page = template.Must(template.New("page").Parse(`<div>Welcome, {{.Name}}!</div>`))

if err := page.Execute(w, struct{ Name string }{name}); err != nil {
    return err
}
```

- `html.EscapeString` is right only for a value placed as text between tags. It does not make a value safe inside an attribute with a URL, or inside a script.
- Never convert input to `template.HTML`, `template.JS` or `template.URL`: those types tell the template not to escape.
- The template text is code. Do not build it from input (`template.New("x").Parse(userText)`): the person then writes code that runs with your data. Pass input as data.
- Use `html/template` for HTML. `text/template` does no escaping.

## Choosing code by name

Wrong, a name from the request builds code, a file path or a call target:

```go
src := "func handle" + resourceName + "() {}"   // generated from input
```

Right, the input selects from what the code already has:

```go
var handlers = map[string]http.HandlerFunc{
    "orders":   ordersHandler,
    "invoices": invoicesHandler,
}

h, ok := handlers[resourceName]
if !ok {
    http.NotFound(w, r)
    return
}
h(w, r)
```

The same idea covers queries in other languages (an XPath or LDAP filter): the standard library has no parameter form for them, so validate the value against a strict pattern (digits only for an id) before it goes into the text, and prefer a library that has one.

## Decoding untrusted data

Wrong:

```go
var v any
gob.NewDecoder(r.Body).Decode(&v) // gob is not made for hostile input, and v has no shape to check
```

Right:

```go
type createUser struct {
    Name  string `json:"name"`
    Email string `json:"email"`
}

dec := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1<<20))
dec.DisallowUnknownFields()
var in createUser
if err := dec.Decode(&in); err != nil {
    http.Error(w, "bad request", http.StatusBadRequest)
    return
}
if err := dec.Decode(&struct{}{}); !errors.Is(err, io.EOF) {
    http.Error(w, "bad request", http.StatusBadRequest) // anything after the first object is an error
    return
}
// then validate the fields: length, format, allowed values
```

Decode into a concrete type, bound the size first, and validate after decoding. `encoding/json` does not run code, but a huge or deeply nested body costs memory, which is why the limit comes first.

## Checks

- [ ] No value, and no name that came from input, is joined into SQL text; names come from a map in code.
- [ ] A list uses one placeholder per item or an array parameter; the empty list is handled.
- [ ] Commands get separate arguments, a context, and a validated value; `--` where the tool supports it.
- [ ] HTML goes through `html/template`; no `template.HTML` of input; no template text from input.
- [ ] Decoding uses a concrete type, a size limit, and validation after.
