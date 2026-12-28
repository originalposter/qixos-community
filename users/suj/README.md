# Office environment

[office.nix](modules/environments/office.nix) adds Wordcraft, Gridcraft, Deckcraft,
PDFcraft, Nautilus and Brave to an AppVM. It uses the package set supplied by the
template family.

## Requirements

- **Nixpkgs** — use `nixos-26.11` with all six packages available. The tested
  revision is [3fa8acbc070d](https://github.com/NixOS/nixpkgs/tree/3fa8acbc070dd90e4fca0ddf94ed5d7a891c889b).
- **Nix** — that [Nixpkgs revision requires Nix 2.18 or newer](https://github.com/NixOS/nixpkgs/blob/3fa8acbc070dd90e4fca0ddf94ed5d7a891c889b/lib/minfeatures.nix).
  The QixOS system build was tested with Nix 2.35.6 on `x86_64-linux`.
  Nix 2.18 has not been tested with the full QixOS setup.

## Use in an inline QixOS family

Add a [non-flake input](https://qixos.org/manual/inline-nube-configs.html#inputs)
to the family alongside its existing `nixpkgs`, `qixCore` and `community` inputs.

```nix
inputs.suj = {
  url = "git+https://github.com/originalposter/qixos-community?ref=master";
  flake = false;
};
```

Add the module to the AppVM. This example assumes `community` points to
`users/op` and supplies the basic template profile.

```nix
nube = i: {
  modules = [
    i.community.nixosModules.modules.profiles.basic-template
    "${i.suj}/users/suj/modules/environments/office.nix"
  ];
};
```

The realm controls networking. Brave and the document editors share the same
qube and user files. Consider a separate offline or disposable qube for
untrusted documents.
