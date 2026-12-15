{inputs, ...}: {
  imports = [
    inputs.den.flakeModule
    inputs.treefmt-nix.flakeModule
  ];
}
