{base, ...}: {
  base.tools.dev = {
    includes = with base.tools.dev; [
      git
      jujutsu
    ];

    git.nixos = {user, ...}: {
      programs.git = {
        enable = true;
        lfs.enable = true;
      };

      preservation.preserveAt."/persist".users.${user.name}.directories = [
        ".config/gh"
        ".config/lazygit"
        ".local/state/gh"
      ];
    };

    jujutsu.nixos = {
      user,
      pkgs,
      ...
    }: {
      environment.systemPackages = [pkgs.jujutsu];
      preservation.preserveAt."/persist".users.${user.name}.directories = [".config/jj/repos"];
    };
  };
}
