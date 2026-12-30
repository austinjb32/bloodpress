# Security

Please report security problems privately, through
[GitHub's private reporting](https://github.com/austinjb32/bloodpress/security/advisories/new), not in a public issue.
Say which version you use and how to reproduce the problem. Only the latest version gets fixes.

## What to expect

Bloodpress runs [Blood Browser](https://github.com/context-dot-dev/blood-browser), which is written in
[Blood](https://github.com/anomalyco/blood). Both are pre-alpha and haven't had a security audit. **Only convert HTML you trust.** Problems in the browser itself should go to
[that project](https://github.com/context-dot-dev/blood-browser/security).

These count as security problems in Bloodpress:

- HTML passed to the gem can read files on the machine
- a page reaches private network addresses while `allow_private_networks` is off
- the browser accepts requests from anything other than the gem
- the installer keeps a program that doesn't match its SHA-256
- document contents or app secrets show up in the process list or logs
