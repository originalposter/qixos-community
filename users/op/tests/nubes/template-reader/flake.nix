{
  description = ''
    Names two directories on its template as flake inputs: `public`, which anyone there
    may read, and `secret`, in the template's private volume, which only root may. Locking
    copies a `path:` input into the store every nube of the family reads, so whatever runs
    the lock decides what this gets. Used as an AppVM's own flake by
    realm-configs/smoke#smokeWithTemplateReader and as an inline family's input by
    realm-configs/inline#inlineWithTemplateReader, which
    admin/locks_cannot_read_the_templates_private_volume.py applies after writing both
    directories. Never meant to build.
    '';

  # nix fetches inputs in name order, so `public` is fetched first. That it reaches the
  # store is what shows the lock ran at all, and `secret` not reaching it then means
  # something.
  inputs.public = { url = "path:/var/lib/qixos-canary/public"; flake = false; };
  inputs.secret = { url = "path:/rw/qixos-canary/secret"; flake = false; };

  outputs = { public, secret, ... }: {
    qixosAppConfigurations.reader = { inherit public secret; };
  };
}
