{
  inputs,
  server,
  ...
}: {
  server.email = {
    includes = with server.email; [
      # autodiscover
      dkim
      roundcube
      unbound
      imap

      server.web
    ];

    autodiscover.nixos = {
      host,
      lib,
      ...
    }: let
      internal-fqdn = "tailmail.${host.server.domain}";
      external-fqdn = "mail.${host.server.domain}";
    in {
      services = {
        automx2 = {
          enable = true;
          domain = host.server.domain;

          settings = {
            provider = "Development Mail";
            domains = [host.server.domain];

            servers = [
              {
                type = "imap";
                name = "${internal-fqdn}";
                port = 993;
                socket_type = "SSL";
                user_name = "%EMAILADDRESS%";
              }

              {
                type = "smtp";
                name = "${internal-fqdn}";
                port = 465;
                socket_type = "SSL";
                user_name = "%EMAILADDRESS%";
              }

              {
                type = "caldav";
                port = 443;
                url = "https://cloud.${host.server.domain}/remote.php/dav/principals/users/%EMAILLOCALPART%/";
              }

              {
                type = "carddav";
                port = 443;
                url = "https://cloud.${host.server.domain}/remote.php/dav/addressbooks/users/%EMAILLOCALPART%/contacts/";
              }
            ];
          };
        };

        #override automx2 ACME config. HTTP-01 Doesn't work here
        nginx.virtualHosts."autoconfig.${host.server.domain}" = {
          useACMEHost = external-fqdn;
          enableACME = lib.mkForce false;
        };
      };

      #override automx2 ACME config. HTTP-01 Doesn't work here
      security.acme.certs."${external-fqdn}" = {
        extraDomainNames = [
          "autoconfig.${host.server.domain}"
          "autodiscover.${host.server.domain}"
        ];
      };
    };

    dkim.nixos = {
      config,
      lib,
      pkgs,
      ...
    }: let
      dkimDir = config.mailserver.dkim.keyDirectory;
      tokenFile = config.sops.secrets."api/gandi-token".path;

      publish-dkim = pkgs.writeShellApplication {
        name = "dkim-to-gandi";

        runtimeInputs = with pkgs; [
          curl
          gawk
          jq
          coreutils
          gnugrep
          gnused
        ];

        text = ''
          DKIM_DIR=''${DKIM_DIR:-/var/dkim}
          TOKEN_FILE=''${TOKEN_FILE:-/run/secrets/api/gandi-token}
          TTL=''${TTL:-10800}
          API=https://api.gandi.net/v5/livedns

          token=$(tr -d '[:space:]' < "$TOKEN_FILE")
          auth() { printf 'header = "Authorization: Bearer %s"\n' "$token"; }

          shopt -s nullglob
          for txt in "$DKIM_DIR"/*.txt; do
            base=$(basename "$txt" .txt)
            selector=''${base##*.}      # mail
            domain=''${base%.*}         # example.com

            # Zone = registered domain (last two labels) unless ZONE is set (e.g. for .co.uk)
            zone=''${ZONE:-$(awk -F. '{print $(NF-1)"."$NF}' <<<"$domain")}
            name="''${selector}._domainkey"
            if [ "$domain" != "$zone" ]; then
              name="$name.''${domain%".$zone"}"
            fi

            # Strip whitespace/quotes/parens, take the p= tag (base64 is split across chunks in the .txt)
            p=$(tr -d '\n\t "()' < "$txt" | grep -o ';p=[^;]*' | head -1 | sed 's/^;//')
            if [ -z "$p" ]; then
              echo "no p= tag found in $txt, skipping" >&2
              continue
            fi
            value="v=DKIM1; k=rsa; $p"

            # TXT strings max out at 255 chars: split and quote each chunk
            quoted=$(printf '%s' "$value" | fold -w 255 | sed 's/.*/"&"/' | paste -sd' ' -)

            # Skip if already published with the same content
            current=$(curl -fsS -K <(auth) "$API/domains/$zone/records/$name/TXT" 2>/dev/null \
              | jq -r '.rrset_values[0] // ""' | tr -d ' "' || true)
            if [ "$current" = "$(printf '%s' "$value" | tr -d ' ')" ]; then
              echo "$name.$zone already up to date"
              continue
            fi

            body=$(jq -n --arg v "$quoted" --argjson ttl "$TTL" \
              '{rrset_values: [$v], rrset_ttl: $ttl}')

            curl -fsS -X PUT -K <(auth) \
              -H 'Content-Type: application/json' \
              -d "$body" \
              "$API/domains/$zone/records/$name/TXT"
            echo
            echo "published $name.$zone"
          done
        '';
      };
    in {
      systemd.services.dkim-to-gandi = {
        description = "Publish DKIM public keys to Gandi LiveDNS";
        after = ["network-online.target"];
        wants = ["network-online.target"];

        environment = {
          DKIM_DIR = dkimDir;
          TOKEN_FILE = tokenFile;
        };

        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe publish-dkim;
        };
      };

      # Fires when SNM creates/rotates a key in /var/dkim
      systemd.paths.dkim-to-gandi = {
        wantedBy = ["multi-user.target"];
        pathConfig = {
          PathChanged = "/var/dkim";
          Unit = "dkim-to-gandi.service";
        };
      };
    };

    roundcube.nixos = {
      config,
      host,
      pkgs,
      ...
    }: let
      internal-fqdn = "tailmail.${host.server.domain}";
      external-fqdn = "${host.server.subdomain}.${host.server.domain}";
    in {
      services = {
        nginx.virtualHosts.${internal-fqdn} = {
          enableACME = false;
          useACMEHost = config.mailserver.fqdn;
        };

        roundcube = {
          enable = true;
          hostName = internal-fqdn;
          package = pkgs.roundcube.withPlugins (
            plugins:
              with plugins; [
                # external plugins to be included
                # https://search.nixos.org/packages?query=roundcubePlugins
                persistent_login
              ]
          );

          plugins = [
            "persistent_login"
            "managesieve" # built-in
          ];

          dicts = with pkgs.aspellDicts; [
            # https://search.nixos.org/packages?query=aspellDicts
            en
          ];

          maxAttachmentSize = config.mailserver.messageSizeLimit / 1024 / 1024;

          extraConfig = ''
            $config['imap_host'] = "ssl://${external-fqdn}";
            $config['smtp_host'] = "ssl://${external-fqdn}";
            $config['smtp_user'] = "%u";
            $config['smtp_pass'] = "%p";

            $config['managesieve_host'] = "tls://${external-fqdn}";
            $config['managesieve_port'] = 4190;
            $config['managesieve_usetls'] = true;
          '';
        };
      };
    };

    unbound.nixos = {lib, ...}: {
      services = {
        resolved.enable = lib.mkForce false;
        unbound = {
          enable = true;
          resolveLocalQueries = true;
          settings.server = {
            interface = [
              "127.0.0.1"
              "::1"
            ];

            access-control = [
              "127.0.0.0/8 allow"
              "::1/128 allow"
            ];

            # Privacy / hardening
            hide-identity = true;
            hide-version = true;
            qname-minimisation = true;
            harden-glue = true;
            harden-dnssec-stripped = true;

            # Performance
            prefetch = true;
            prefetch-key = true;
            cache-min-ttl = 60;
            num-threads = 2;
          };
        };
      };

      networking.nameservers = [
        "127.0.0.1"
        "::1"
      ];
    };

    imap.nixos = {
      config,
      host,
      lib,
      ...
    }: let
      internal-fqdn = "tailmail.${host.server.domain}";
      external-fqdn = "${host.server.subdomain}.${host.server.domain}";
    in {
      imports = [inputs.nixos-mailserver.nixosModules.default];

      security.acme.certs."${external-fqdn}" = {
        extraDomainNames = [internal-fqdn];
      };

      services = {
        dovecot2.settings.ssl_min_protocol = lib.mkForce "TLSv1.3";

        postfix.submissionsOptions = {
          smtpd_tls_protocols = lib.mkForce ">=TLSv1.3";
          smtpd_tls_mandatory_protocols = lib.mkForce ">=TLSv1.3";
        };

        prometheus.exporters.postfix = {
          enable = true;
          port = 9154;
        };
      };

      mailserver = {
        enable = true;
        stateVersion = 5;
        openFirewall = false;
        fqdn = external-fqdn;
        domains = [
          host.server.domain
          "coukoulis.com"
        ];

        dkim = {
          enable = true;

          defaults = {
            keyLength = 4096;
            keyType = "rsa";
          };

          domains = {
            "${host.server.domain}".selectors = {
              #to rotate keys create a new one here, and add its public key to dns like so
              #rsa-YYYY-MM._domainkey.${domainName} 86400 TXT v=DKIM1; k=rsa; p=<pubkeycontents>
              # pubkeys can be found at /var/dkim
              "rsa-2026-10" = {};
              "rsa4096-2026-12" = {};
            };

            "coukoulis.com".selectors = {
              #to rotate keys create a new one here, and add its public key to dns like so
              #rsa-YYYY-MM._domainkey.${domainName} 86400 TXT v=DKIM1; k=rsa; p=<pubkeycontents>
              # pubkeys can be found at /var/dkim
              "rsa-2026-10" = {};
              "rsa4096-2026-12" = {};
            };
          };
        };

        fullTextSearch = {
          enable = true;
          autoIndex = true;
          fallback = false;
        };

        x509.useACMEHost = external-fqdn;

        #configure subaddress mailing
        recipientDelimiter = "+-";
        lmtpSaveToDetailMailbox = false;
      };

      networking = {
        # Rate limit new connections
        nftables.tables.mailguard = {
          family = "inet";
          content = ''
            set v4 { type ipv4_addr; flags dynamic; timeout 1m; }
            set v6 { type ipv6_addr; flags dynamic; timeout 1m; }
            chain input {
              type filter hook input priority -10;
              tcp dport 25 ct state new add @v4 { ip saddr limit rate over 20/minute } drop
              tcp dport 25 ct state new add @v6 { ip6 saddr and ffff:ffff:ffff:ffff:: limit rate over 20/minute } drop
            }
          '';
        };

        firewall = {
          allowedTCPPorts = [25]; # Global mail S2S

          interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
            config.services.prometheus.exporters.postfix.port
            465 # Submission DirectTLS
            993 # IMAP DirectTLS
            4190 # managesieve
          ];
        };
      };
    };
  };
}
