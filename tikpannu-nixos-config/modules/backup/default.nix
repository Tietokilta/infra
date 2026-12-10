{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.tik-backup;

  stagingDirs = [ cfg.stagingDir ] ++ map (def: "${cfg.stagingDir}/${def.subdir}") cfg.stagingSubdirs;

  stagingDirsScript = pkgs.writeShellApplication {
    name = "tik-backup-staging-dirs";
    text = ''
      set -euo pipefail
      dirs=(${lib.escapeShellArgs stagingDirs})
      mkdir -p "''${dirs[@]}"
      chown "backup:backup" "''${dirs[@]}"
    '';
  };

  stagingServices = lib.unique cfg.stagingServices;

  # Order staging services sequentially via After= (without Requires=) so only
  # one runs at a time to bound peak memory usage, while allowing later jobs
  # to proceed if an earlier one fails.
  sequentialStagingServices = lib.optionalAttrs (builtins.length stagingServices > 1) (
    lib.listToAttrs (
      lib.zipListsWith (prev: next: {
        name = lib.removeSuffix ".service" next;
        value.after = [ prev ];
      }) (lib.init stagingServices) (lib.tail stagingServices)
    )
  );
in
{
  imports = [
    ./azure
    ./mongodb.nix
    ./configuration.nix
    ./storagebox.nix
    ./secrets.nix
    ./restic.nix
  ];

  options.services.tik-backup = {
    enable = lib.mkEnableOption "backup services";

    stagingDir = lib.mkOption {
      description = ''
        Staging directory to put backups in before moving to the restic repo.

        NOTE: this directory is cleaned up pre and post backing up to the restic
        repo via `rm -rf`. This option should not be set to a directory with
        data that cannot be deleted.
      '';
      type = lib.types.path;
      default = "/var/lib/backup";
    };

    stagingServices = lib.mkOption {
      description = ''
        Systemd services that stage backups into the staging directory for
        restic to backup to the SMB mount. These are run sequentially in list
        order before the restic backup happens.
      '';
      type = with lib.types; listOf str;
      default = [ ];
      example = [
        "discourse-stage-backup.service"
        "postgresql-stage-backup.service"
      ];
    };

    stagingSubdirs = lib.mkOption {
      description = ''
        Directories that should be created inside
        `config.services.tik-backup.stagingDir` for staging files to
      '';
      type = lib.types.listOf (
        lib.types.submodule {
          options.subdir = lib.mkOption {
            description = "Subdirectory name";
            type = lib.types.str;
            example = "discourse";
          };
          options.clean = lib.mkOption {
            description = "Whether to clean the directory after each backup";
            type = lib.types.bool;
            default = true;
          };
        }
      );
      default = [ ];
      example = [
        {
          subdir = "discourse";
          clean = true;
        }
      ];
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = map (service: {
      assertion = lib.hasSuffix ".service" service;
      message = "`services.tik-backup.stagingServices` entry `${service}` must end with `.service`";
    }) cfg.stagingServices;

    systemd.services = lib.mkMerge [
      {
        tik-backup-staging-dirs = {
          description = "Create backup staging directories";
          requiredBy = cfg.stagingServices;
          before = cfg.stagingServices;
          unitConfig.RequiresMountsFor = [ cfg.stagingDir ];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = lib.getExe stagingDirsScript;
          };
        };
      }
      sequentialStagingServices
    ];
  };
}
