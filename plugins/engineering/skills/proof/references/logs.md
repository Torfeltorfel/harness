# Logs and findings

**Proves:** that the bug happened, how often, and where, as seen in logs, error tracking, or production data. This is **evidence, not proof**: label it that way at the top of `logs.md`.

**Produce:** a short summary in `logs.md`:
- the query or filter, exactly as run
- the time window (absolute timestamps with timezone)
- the count of matching events, and the first and last occurrence
- one representative entry, trimmed to the fields that matter
- a link to the saved query or issue (e.g. the error tracker's issue page)

After the fix, run the same query over a window after the deploy, when there is one, and add the new count.

**Pin:** the query text and the window, so anyone can rerun it.

**Limit:** redact personal data, tokens and secrets from every entry before saving it. A drop in count after a deploy is a signal, not proof: traffic and timing vary.
