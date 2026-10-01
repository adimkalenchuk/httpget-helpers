# httpget-helpers

Curl wrappers that print status codes and timing. One entry point, `bin/httpget`,
plus two sourced libs so the formatting stays testable without touching the network.

## Why

Wrapping curl by hand means retyping the `-w` format and guessing what
`time_total` actually covers. This keeps one format string in one place.

## What it does

- `bin/httpget <url|alias>` runs curl with a fixed `--write-out` format
- prints code, class (ok/redirect/client/server) and phase timings
- resolves aliases from `conf/httpget.json`
- `-o json` emits one object per request, `-q` prints the code only
- exit codes: 0 for 2xx, 3 for any non-2xx, 2 for usage or config errors, 4 for transport failure
- timings come from curl, not from bash, so retries and redirects are honest

## Usage

```
bin/httpget health
bin/httpget -o json -t 5 https://httpbin.org/status/503
bin/httpget -X POST -H 'content-type: application/json' http://localhost:8080/echo
```

Sample output:

```
health  200 ok    dns 0.004s  connect 0.011s  ttfb 0.038s  total 0.041s
```

## Caveats

- needs `curl` and `python3` on PATH; python only reads the JSON config
- no cookie jar, no upload streaming, no redirect-chain breakdown
- `-r` retries transport errors only, never 5xx responses
- aliases are plain strings; no templating and no env expansion

## Tests

```
bash tests/run_tests.sh
```

Tests swap in a stub `curl` via PATH, so nothing leaves the machine.
