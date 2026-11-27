# RTK — Rust Token Killer

Use `rtk` as a CLI proxy for repetitive dev commands (`status`, `diff`, `log`, `test`, `build`) to cut terminal token noise by 60–90%.

```sh
rtk gain              # Show token savings analytics
rtk gain --history    # Show recent command savings
rtk discover          # Find missed compression opportunities
rtk proxy <cmd>       # Run raw command without filtering
```

When exact verbatim output or exit codes matter for verification oracles, capture raw output to a file and run `echo EXIT=$?` immediately after the command.
