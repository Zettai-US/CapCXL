"""Extract every new dmesg line, accepting only provable ring-buffer overlap."""


def kernel_log_delta(before, after):
    if after.startswith(before):
        return after[len(before):]
    # A busy host can evict old records even in a short test. Retaining the
    # complete, unique final boundary of the before snapshot proves that all
    # later records are still present; a missing boundary is an audit failure.
    lines = before.splitlines(keepends=True)
    if not lines or not before.endswith('\n'):
        raise ValueError('Incomplete initial kernel log')
    boundary = ''.join(lines[-16:])
    if after.count(boundary) != 1:
        raise ValueError('Kernel log lost the audit boundary')
    return after.split(boundary, 1)[1]
