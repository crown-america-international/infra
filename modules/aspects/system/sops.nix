{
  inputs,
  server,
  ...
}: {
  base.sops = {
    includes = [server.ssh];
    nixos = {pkgs, ...}: {
      imports = [inputs.sops-nix.nixosModules.sops];

      preservation.preserveAt."/persist".directories = [
        {
          directory = "/var/lib/sops/age";
          mode = "0700";
        }
      ];

      environment.systemPackages = [
        pkgs.sops
        pkgs.age-plugin-yubikey
      ];

      sops.age = {
        keyFile = "/persist/var/lib/sops/age/ssh.txt";
        sshKeyPaths = ["/persist/etc/ssh/ssh_host_ed25519_key"];
        generateKey = true;
      };
    };
  };
}
