# proxy_tools: proxy lists in PostgreSQL

A PostgreSQL extension that reads proxy lines in any common format and writes clean proxy URLs. It only works on text: no network
access, nothing to configure, no dependencies.

```sql
CREATE EXTENSION proxy_tools;
```

## parse_proxy(line text)

Returns the columns `scheme`, `host`, `port`, `username` and `password`, or `NULL` when the line isn't a proxy.

```sql
SELECT * FROM parse_proxy('gw.example.com:8080:bob:s3cret');
--  scheme |      host      | port | username | password
--         | gw.example.com | 8080 | bob      | s3cret

SELECT (parse_proxy('socks5://bob:p%40ss@[2001:db8::1]:1080')).password;
-- p@ss
```

| Format | Example |
|---|---|
| host:port | `1.2.3.4:8080` |
| host:port:user:pass | `1.2.3.4:8080:bob:s3cret` |
| user:pass@host:port | `bob:s3cret@1.2.3.4:8080` |
| user:pass:host:port | `bob:s3cret:1.2.3.4:8080` |
| host:port@user:pass | `1.2.3.4:8080@bob:s3cret` |
| URL | `http://bob:s3cret@1.2.3.4:8080`, also `https`, `socks4`, `socks4a`, `socks5`, `socks5h` |

Passwords may contain `:` and `@`. IPv6 addresses go in brackets and come back without them. Logins in a URL are percent-decoded.

## proxy_url(line text, default_scheme text DEFAULT 'http')

Writes any of those formats as one URL, with the login percent-encoded, or `NULL` when the line isn't a proxy. A line without a
scheme gets `default_scheme`.

```sql
SELECT proxy_url('1.2.3.4:8080:bob:p@ss');
-- http://bob:p%40ss@1.2.3.4:8080

SELECT proxy_url('1.2.3.4:1080', 'socks5');
-- socks5://1.2.3.4:1080
```

## Examples

Accept proxies in any format, and store each one once:

```sql
CREATE TABLE proxies (
    line text NOT NULL CHECK (proxy_url(line) IS NOT NULL),
    url  text GENERATED ALWAYS AS (proxy_url(line)) STORED UNIQUE
);

INSERT INTO proxies VALUES ('1.2.3.4:8080:bob:s3cret'), ('bob:s3cret@1.2.3.4:8080')
ON CONFLICT DO NOTHING;
```

Both functions are `IMMUTABLE`, so they also work in indexes:

```sql
CREATE INDEX ON proxies (((parse_proxy(line)).host));
```

Give every account its own sticky [Proxmint](https://proxmint.com) IP by building the username in SQL
([targeting syntax](https://proxmint.com/docs/targeting)):

```sql
SELECT id, proxy_url('gw.proxmint.com:823:LOGIN__cr.us;sessid.acc' || id || ':PASSWORD') AS proxy
FROM generate_series(1, 3) id;
```

No proxies to test with? The [Proxmint free proxy list](https://proxmint.com/free-proxies) has a plain-text API.

## Install

Needs PostgreSQL 13 or later and a C compiler.

```bash
make
sudo make install
make installcheck   # tests, against a running server
```

With several PostgreSQL versions on one machine, add `PG_CONFIG=/path/to/pg_config` to each command. The extension is trusted, so
anyone with `CREATE` on a database can add it.

In a database that isn't UTF-8, `parse_proxy` raises an error when a decoded login has a character the database can't store.

## About

Made by [Proxmint](https://proxmint.com), a paid proxy service. The functions work with any provider's lines. There is a
[DuckDB version](https://github.com/proxmint/duckdb-proxy-tools) with the same parser. MIT license.
