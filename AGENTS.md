# AGENTS.md

Guidance for AI agents working in this repository.

## Git remote

The `origin` remote must point at the canonical repository URL:

```
git@github.com:LinuxBeginnings/Fedora-Hyprland.git
```

- Check it before fetching or pushing: `git remote -v`
- If the remote URL is not set to the canonical URL — it does not end in `.git`,
  or it still points at the old `linuxbeginnings` location — update it:

```
git remote set-url origin git@github.com:LinuxBeginnings/Fedora-Hyprland.git
```
