# Secrets and login methods.
{ inputs, ... }:

{
  # sops-nix: secrets (passwords, keys, tokens) are stored in this repo
  # ENCRYPTED, and decrypted on the machine at boot with that machine's SSH
  # host key. No secrets yet: the first one will be my real password, set up
  # when we install on the laptop (needs the laptop's host key).
  imports = [ inputs.sops-nix.nixosModules.sops ];

  # Fingerprint login (fprintd). Works where the reader is supported; the
  # hardware report also enables it automatically when it finds one.
  services.fprintd.enable = true;
}
