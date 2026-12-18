# machine/

An empty stand-in for the machine being built. A machine's own files
(`hardware-configuration.nix`, `facter.json`, `settings.nix`) stay on it, in
`/etc/nixos`, and builds use that folder instead of this one:

```sh
rebuild                                   # on the machine (home/bin/rebuild)
./deploy.sh user@address                  # from another machine
```

Both pass `--override-input machine path:/etc/nixos` (deploy.sh first
copies the target's folder over SSH). See flake.nix (`inputs.machine`,
`mkHost`).
