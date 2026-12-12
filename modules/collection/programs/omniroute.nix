{
  config,
  lib,
  options,
  pkgs,
  ...
}: let
  inherit (lib.attrsets) optionalAttrs;
  inherit (lib.meta) getExe;
  inherit (lib.modules) mkIf mkMerge;
  inherit (lib.options) literalExpression mkEnableOption mkOption mkPackageOption;
  inherit (lib.types) attrsOf listOf nullOr oneOf package path str;

  cfg = config.rum.programs.omniroute;
in {
  options.rum.programs.omniroute = {
    enable = mkEnableOption "OmniRoute";

    package = mkPackageOption pkgs "omniroute" {nullable = true;};

    environment = mkOption {
      type = attrsOf (nullOr (oneOf [str path package]));
      default = {};
      example = {
        DATA_DIR = "%h/.local/share/omniroute";
        PORT = "20128";
        OMNIROUTE_SERVER_HOST = "127.0.0.1";
        REQUIRE_API_KEY = "true";
        OMNIROUTE_PROVIDER_ENV_KEYS = "true";
      };
      description = ''
        Environment variables passed to the OmniRoute service. Please reference
        [OmniRoute's environment reference] for a full list.

        Values end up in the world-readable Nix store, so secrets belong in
        {option}`rum.programs.omniroute.environmentFiles` instead.

        [OmniRoute's environment reference]: https://github.com/cheaper-inference/OmniRoute/blob/-/docs/reference/ENVIRONMENT.md
      '';
    };

    environmentFiles = mkOption {
      type = listOf str;
      default = [];
      example = [
        "%t/agenix/omniroute.env"
      ];
      description = ''
        Files containing additional environment variables in `KEY=value`
        form, read by systemd when the service starts.
      '';
    };

    integrations.systemd.enable =
      (mkEnableOption "omniroute integration with systemd")
      // {
        default = true;
        defaultText = literalExpression "config.systemd.enable";
        example = false;
      };
  };

  config = mkIf cfg.enable (mkMerge [
    {packages = mkIf (cfg.package != null) [cfg.package];}

    (optionalAttrs (options ? systemd) (mkIf cfg.integrations.systemd.enable {
      assertions = [
        {
          assertion = cfg.package != null;
          message = ''
            `rum.programs.omniroute.package` cannot be null while
            `rum.programs.omniroute.integrations.systemd.enable` is true, as the
            service needs the package to run.
          '';
        }
      ];

      systemd.services.omniroute = {
        description = "OmniRoute AI gateway";
        wantedBy = ["default.target"];

        environment = {OMNIROUTE_SHOW_LOG = "1";} // cfg.environment;

        serviceConfig = {
          Type = "exec";
          ExecStart = "${getExe cfg.package} --no-open";
          Restart = "on-failure";
          EnvironmentFile = cfg.environmentFiles;
        };
      };
    }))
  ]);
}
