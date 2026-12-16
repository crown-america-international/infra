{
  client.samba.nixos = {
    host,
    pkgs,
    lib,
    ...
  }: let
    sshkeyattrib = "info";
    binduser = "sshkeyget";
    bindpass = "SSHkeyg3t";
  in {
    preservation.preserveAt."/persist".directories = [
      "/var/lib/samba"
    ];

    security = {
      krb5 = {
        enable = true;
        settings.libdefaults.udp_preference_limit = 0;
        settings.libdefaults.default_realm = "${host.samba.realm}";
      };
      # Create home dir on first login
      pam = {
        makeHomeDir.umask = "077";
        services.login.makeHomeDir = true;
        services.sshd.makeHomeDir = true;
      };
      # Add group unix admins to sudoers
      sudo.extraRules = [
        {
          groups = ["Unix\\ Admins"];
          commands = ["ALL"];
        }
      ];
    };

    services.samba = {
      enable = true;
      package = pkgs.sambaFull;
      nsswins = true;
      openFirewall = true;
      winbindd.enable = true;
      settings = {
        global = {
          "security" = "ads";
          "winbind enum groups" = "yes";
          "winbind enum users" = "yes";
          "winbind offline logon" = "yes";
          "winbind refresh tickets" = "yes";
          "winbind use default domain" = "yes";

          "kerberos method" = "secrets and keytab";
          "dedicated keytab file" = "/etc/krb5.keytab";

          # Default ID mapping configuration using the autorid
          # idmap backend. This will work out of the box for simple setups
          # as well as complex setups with trusted domains.
          "idmap config * : backend" = "autorid";
          "idmap config * : range" = "10000-9999999";
          "template shell" = lib.mkDefault "${pkgs.bash}/bin/bash";
          "template homedir" = "/home/%U";
          "workgroup" = "${host.samba.domain}";
          "realm" = "${host.samba.realm}";
        };
      };
    };
    #allow key lookup from DC
    environment.systemPackages = [pkgs.openldap];
    environment.etc."ssh/fetch-ssh-keys" = {
      mode = "0555";
      text = ''
        #!${pkgs.stdenv.shell}

        account=$1

        if [[ "$account" == *"${host.samba.domain}"* ]]; then
          account=$(${pkgs.coreutils}/bin/echo $account | ${pkgs.coreutils}/bin/cut -d "\\" -f2)
        fi

        sshkeyfile=$(${pkgs.openldap}/bin/ldapsearch \
          -H ldap://${host.samba.realm} \
          -D ${binduser}@${host.samba.realm} \
          -w ${bindpass} \
          -b cn=users,$(${pkgs.coreutils}/bin/echo "${host.samba.realm}" | ${pkgs.gnused}/bin/sed 's/^/dc=/; s/\./,dc=/g') \
          -tt SAMAccountName=$account ${sshkeyattrib} | \
          ${pkgs.gnugrep}/bin/grep ${sshkeyattrib}: | \
          ${pkgs.coreutils}/bin/cut -d " " -f2 | \
          ${pkgs.gnused}/bin/sed -e 's/file:\/\///g')

          ${pkgs.coreutils}/bin/cat $sshkeyfile
          ${pkgs.coreutils}/bin/rm $sshkeyfile
      '';
    };
    services.openssh = {
      authorizedKeysCommand = "/etc/ssh/fetch-ssh-keys";
      authorizedKeysCommandUser = "nobody";
    };

    #needed for DC user login
    #system.nssDatabases.passwd = lib.mkForce [ "files systemd winbind" ];
    #system.nssDatabases.group = lib.mkForce [ "files [success=merge] systemd winbind" ];
    system.nssDatabases.passwd = ["winbind"];
    system.nssDatabases.group = ["winbind"];
  };
}
