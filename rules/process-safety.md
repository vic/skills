# Process Safety Law

1. Kill child processes ONLY by a PID captured explicitly at launch with `$!`.
2. NEVER run `pkill -f`, `killall`, or `kill` fed from `pgrep -f` (matches your own command line or unrelated peer sessions).
3. Put an explicit `timeout` (60–120 s) on every build, test, or probe command; treat a timeout as a datapoint to report, never a reason to wait.
4. Never poll with `while ... sleep ...` loops.
5. Never poll a child process (`try_wait`) with `Stdio::piped` without draining stdout/stderr concurrently (>64 KB deadlocks the pipe); redirect to temp files instead.
