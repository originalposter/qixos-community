{
  description = ''
  Here I've put all of my stuff as flake in case I want to use it inside nix.
  '';

  inputs.nixpkgs.url = "nixpkgs/nixos-26.11";
  outputs = { self, nixpkgs, ... }: 
  let
    lib = nixpkgs.lib;
    # `foo.nix` -> foo. A directory with a default.nix is that module; one without is a
    # namespace to recurse into. Both branches have to agree about default.nix.
    #
    # Modules are exported as paths, not imported. The module system recognises a module
    # reached twice as one module only by its path, and an environment imports the same
    # files a nube may also name through here.
    importNixFiles = leaf: dir:
      let
        entries = builtins.readDir dir;
        nixFiles = lib.filterAttrs (n: t:
          (t == "regular" && lib.hasSuffix ".nix" n && n != "default.nix")
          || t == "directory"
        ) entries;
        importEntry = n: t:
          if t == "directory" then
            (if builtins.pathExists (dir + "/${n}/default.nix")
             then leaf (dir + "/${n}")
             else importNixFiles leaf (dir + "/${n}"))
          else leaf (dir + "/${n}");
      in
      lib.mapAttrs' (n: t: lib.nameValuePair
        (lib.removeSuffix ".nix" n)
        (importEntry n t)) nixFiles;
  in {
    nixosModules = {
      modules = importNixFiles (path: path) ./modules;
      nubes = importNixFiles import ./nubes;
      outer-configs = importNixFiles import ./outer-configs;
    };
  };
}
