{
  inputs,
  server,
  ...
}: let
  proxyPassConfig = ''
    proxy_http_version 1.1;
    proxy_set_header Connection "Upgrade";
    proxy_set_header Upgrade $http_upgrade;

    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_read_timeout 900s;
  '';
in {
  # TODO: Convert to server.web
  server.coturn.nixos = {
    config,
    host,
    ...
  }: let
    sslCertDir = config.security.acme.certs."turn.${host.server.domain}".directory;
  in {
    services.coturn = {
      # https://prosody.im/doc/coturn
      enable = true;
      listening-port = 3478;
      pkey = "${sslCertDir}/key.pem";
      cert = "${sslCertDir}/fullchain.pem";
      realm = "turn.${host.server.domain}";
      static-auth-secret-file = config.sops.secrets."api/turn-key".path;
      use-auth-secret = true;
    };

    sops.secrets."api/turn-key" = {
      sopsFile = "${inputs.self}/secrets/coturn.yaml";
      owner = "turnserver";
      group = "turnserver";
      mode = "0440";
    };

    security.acme = {
      acceptTerms = true;

      defaults = {
        email = "alex@coukoulis.com";
        webroot = "/var/lib/acme/acme-challenge/";
      };

      certs = {
        "turn.${host.server.domain}" = {
          group = config.services.nginx.group;
        };
      };
    };

    services.nginx = {
      enable = true;
      sslProtocols = "TLSv1.3";

      virtualHosts."turn.${host.server.domain}" = {
        forceSSL = true;
        useACMEHost = "turn.${host.server.domain}";
        locations."/.well-known/".root = "/var/lib/acme/acme-challenge/";
      };
    };

    networking.firewall = {
      allowedTCPPorts = [
        80
        443
        3478 # STUN/TURN
        3479 # STUN/TURN Alt
        5349 # STUN/TURN TLS
        5350 # STUN/TURN TLS Alt
      ];

      allowedUDPPorts = [
        3478 # STUN/TURN
        3479 # STUN/TURN Alt
        5349 # STUN/TURN TLS
        5350 # STUN/TURN TLS Alt
      ];

      allowedUDPPortRanges = [
        {
          from = 49152; # WebRTC Ports
          to = 65535;
        }
      ];
    };
  };

  server.xmpp = {
    includes = with server.xmpp; [
      converse
      prosody
      prosody.coturn
      prosody.invite
      prosody.fail2ban
      prosody.upload
    ];

    converse.nixos = {host, ...}: {
      services.nginx = {
        enable = true;
        sslProtocols = "TLSv1.3";

        virtualHosts.${host.server.domain}.locations = {
          "/xmpp-websocket" = {
            proxyPass = "http://localhost:5280/xmpp-websocket";
            extraConfig = proxyPassConfig;
          };

          "/conversejs/" = {
            proxyPass = "http://localhost:5280/conversejs/";
            extraConfig = proxyPassConfig;
          };
        };
      };

      networking.firewall.allowedTCPPorts = [
        80 # HTTP
        443 # HTTPS
      ];
    };

    prosody = {
      coturn.nixos = {
        config,
        host,
        ...
      }: {
        sops.secrets."api/turn-key" = {
          sopsFile = "${inputs.self}/secrets/coturn.yaml";
          owner = "prosody";
          group = "prosody";
          mode = "0440";
        };

        services.prosody.virtualHosts."${host.server.domain}".extraConfig = ''
          local function read_secret(path)
            local f = Lua.io.open(path, "r")
            if not f then
              if Lua.prosody and Lua.prosody.process_type == "prosody" then
                error("cannot read secret file: " .. path)
              end
              return "placeholder-for-config-check"
            end
            local s = f:read("*l")
            f:close()
            return s
          end

          turn_external_host = "turn.${host.server.domain}"
          turn_external_secret = read_secret("${config.sops.secrets."api/turn-key".path}")
        '';
      };

      invite.nixos = {
        lib,
        host,
        pkgs,
        ...
      }: let
        # This installs jsquery @ https://${host.server.domain}/share
        bootstrap4 = pkgs.fetchzip {
          url = "https://github.com/twbs/bootstrap/releases/download/v4.6.2/bootstrap-4.6.2-dist.zip";
          hash = "sha256-RfZgtHnhTDCWdNuVDnQfF5VsXrSqyCqPoLN+5hzpBhI=";
        };

        jquery = pkgs.fetchzip {
          url = "https://github.com/jquery/jquery/archive/refs/tags/3.7.1.zip";
          hash = "sha256-U96UOF1HQ5NgMuIDFIwcGUSFOuuJ8Wrs8PuqMbxh30M=";
        };

        # Same layout as Debian's /usr/share/javascript
        prosodyLibjs = pkgs.runCommand "prosody-invites-libjs" {} ''
          mkdir -p $out
          cp -r ${bootstrap4} $out/bootstrap4
          cp -r ${jquery}/dist $out/jquery
        '';
      in {
        services = {
          prosody = {
            allowRegistration = lib.mkForce true;
            virtualHosts."${host.server.domain}".extraConfig = "registration_invite_only = true";

            extraModules = [
              "invites"
              "invites_adhoc"
              "invites_register"
              "invites_page"
              "invites_register_web"
              "password_policy"
              "register_apps"
            ];

            extraConfig = ''
              invites_page = "https://${host.server.domain}/invite?{invite.token}"

              http_paths = {
                invites_page = "/invite";
                invites_register_web = "/register";
              }
            '';
          };

          nginx.virtualHosts.${host.server.domain}.locations = {
            "/share/".alias = "${prosodyLibjs}/";

            "/invite" = {
              proxyPass = "http://localhost:5280/invite";
              extraConfig = proxyPassConfig;
            };

            "/register" = {
              proxyPass = "http://localhost:5280/register";
              extraConfig = proxyPassConfig;
            };
          };
        };

        networking.firewall.allowedTCPPorts = [
          80 # HTTP
          443 # HTTPS
        ];
      };

      fail2ban.nixos = {
        services.fail2ban = {
          enable = true;

          jails.prosody = {
            settings = {
              enabled = true;
              backend = "systemd";
              journalmatch = "_SYSTEMD_UNIT=prosody.service";
              maxretry = 6;
              findtime = "10m";
              bantime = "1h";
            };

            filter.Definition = {
              failregex = ''Failed authentication attempt \(not-authorized\) for user .* from IP: <HOST>'';
              ignoreregex = "";
            };
          };
        };
      };

      upload.nixos = {
        lib,
        host,
        ...
      }: {
        services = {
          prosody = {
            httpFileShare = null;
            xmppComplianceSuite = false;
            extraConfig = lib.mkAfter ''
              Component "upload.${host.server.domain}" "http_file_share"
                http_external_url = "https://upload.${host.server.domain}/"
                http_file_share_size_limit = 10 * 1024 * 1024
                http_file_share_expires_after = "1 week"
                http_file_share_daily_quota = 100 * 1024 * 1024
            '';
          };

          nginx.virtualHosts."upload.${host.server.domain}".locations."/" = {
            proxyPass = "http://localhost:5280/";
            extraConfig = proxyPassConfig;
          };
        };

        networking.firewall.allowedTCPPorts = [
          80 # HTTP
          443 # HTTPS
        ];
      };

      nixos = {
        config,
        host,
        lib,
        pkgs,
        ...
      }: let
        sslCertDir = config.security.acme.certs."${host.server.domain}".directory;
      in {
        users.users.prosody.extraGroups = ["nginx"];

        services.prosody = {
          enable = true;
          admins = ["deagledsmeagol@${host.server.domain}"];
          allowRegistration = lib.mkDefault false;
          authentication = "internal_plain";
          s2sSecureAuth = true;
          c2sRequireEncryption = true;
          package = pkgs.prosody.override {
            withCommunityModules = [
              "groups_internal"
              "log_auth"

              "conversejs"

              "invites_page"
              "invites_register_web"
              "password_policy"
              "register_apps"
            ];
          };

          modules = {
            admin_adhoc = true;
            bosh = true;
            cloud_notify = true;
            csi = true;
            pep = true;
            blocklist = true;
            bookmarks = true;
            dialback = false;
            ping = true;
            private = true;
            register = true;
            vcard_legacy = true;
            websocket = true;
          };

          extraModules = [
            "turn_external"
            "csi_simple"
            "log_auth"
          ];

          extraConfig = ''
            storage = "sql"
            sql = {
              driver = "SQLite3";
              database = "prosody.sqlite"; -- The database name to use. For SQLite3 this the database filename (relative to the data storage directory).
            };

            c2s_direct_tls_ports = { 5223 }
            s2s_direct_tls_ports = { 5270 }

            http_external_url = "https://${host.server.domain}"

            conversejs_version = "13.0.1"
          '';

          muc = [
            {
              domain = "conference.${host.server.domain}";
              restrictRoomCreation = "local";

              tombstones = true;
              tombstoneExpiry = 2678400;

              maxHistoryMessages = 500;
              roomDefaultLanguage = "en";
              roomDefaultPublicJids = true;
              roomDefaultHistoryLength = 500;
            }
          ];

          ssl = {
            cert = "${sslCertDir}/fullchain.pem";
            key = "${sslCertDir}/key.pem";
          };

          virtualHosts = {
            "${host.server.domain}" = {
              domain = "${host.server.domain}";
              enabled = true;
            };
          };
        };

        networking.firewall.allowedTCPPorts = [
          5222 # C2S Port StartTLS
          5223 # C2S PORT DirectTLS
          5269 # S2S Port StartTLS
          5270 # S2S Port DirectTLS
        ];

        security.acme = {
          acceptTerms = true;

          defaults = {
            email = "alex@coukoulis.com";
            webroot = "/var/lib/acme/acme-challenge/";
          };

          certs = {
            "${host.server.domain}" = {
              group = config.services.nginx.group;

              extraDomainNames = [
                "conference.${host.server.domain}"
                "upload.${host.server.domain}"
              ];
            };
          };
        };

        services.nginx = {
          enable = true;
          clientMaxBodySize = "50m";
          sslProtocols = "TLSv1.3";

          virtualHosts = {
            ${host.server.domain} = {
              forceSSL = true;
              useACMEHost = host.server.domain;
              locations."/.well-known/".root = "/var/lib/acme/acme-challenge/";
            };

            "upload.${host.server.domain}" = {
              forceSSL = true;
              useACMEHost = host.server.domain;
              locations."/.well-known/".root = "/var/lib/acme/acme-challenge/";
            };
          };
        };
      };
    };
  };
}
