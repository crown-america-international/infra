{
  base,
  inputs,
  ...
}: {
  base.config.lxc = {
    includes = [
      base.config
      base.config.server
    ];

    nixos = {lib, ...}: {
      imports = ["${inputs.nixpkgs}/nixos/modules/virtualisation/lxc-container.nix"];
      # The above include sets initial password to "", which we don't need,
      # and breaks on the inclusion of base.config.server
      users.users.root.hashedPassword = lib.mkForce "*";
    };
  };
}
