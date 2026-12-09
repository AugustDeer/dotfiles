{
  config,
  lib,
  inputs',
  pkgs,
  ...
}:
let
  cfg = config.my.shell;
  inherit (inputs'.llm-agents.packages) omp;
in
{
  options.my.shell.agents = (lib.mkEnableOption "coding agents") // {
    default = true;
  };

  config = lib.mkIf (cfg.enable && cfg.agents) {
    home.packages = [
      (pkgs.symlinkJoin {
        pname = "omp-wrapped";
        inherit (omp) version;
        paths = [ omp ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram "$out/bin/omp" \
            --set-default PUPPETEER_EXECUTABLE_PATH "${lib.getExe pkgs.chromium}"
        '';
      })
      pkgs.opencode
      pkgs.pi-coding-agent
    ];
  };
}
