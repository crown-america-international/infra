{
  perSystem.treefmt = {
    projectRootFile = "flake.nix";

    programs = {
      alejandra.enable = true;
      deadnix.enable = true;
      statix.enable = true;
      prettier.enable = true;
    };

    settings = {
      on-unmatched = "info";
      global.excludes = [
        "*.lock"
        "**/.gitignore"
      ];

      formatter = {
        alejandra.priority = 1;
        deadnix.priority = 2;
        statix.priority = 3;
        prettier.priority = 4;
      };
    };
  };
}
