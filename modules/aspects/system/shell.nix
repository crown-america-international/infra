{
  base.shell.nixos = {pkgs, ...}: {
    programs.fish = {
      enable = true;

      interactiveShellInit = ''
        set fish_greeting
      '';
    };

    environment.systemPackages = [
      pkgs.fzf
      pkgs.grc
    ];

    users.defaultUserShell = pkgs.fish;
    services.samba.settings.global."template shell" = "${pkgs.fish}/bin/fish";
  };
}
