{
  config,
  lib,
  inputs,
  pkgs,
  self',
  ...
}:
let
  cfg = config.my.shell;
  omp = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.omp;
in
{
  options.my.shell.agents = (lib.mkEnableOption "coding agents") // {
    default = true;
  };

  config = lib.mkIf (cfg.enable && cfg.agents) {
    home.packages = [
      (pkgs.symlinkJoin {
        inherit (omp) name;
        paths = [ omp ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram "$out/bin/omp" \
            --set-default PUPPETEER_EXECUTABLE_PATH "${lib.getExe pkgs.chromium}"
        '';
      })
      pkgs.opencode
      pkgs.pi-coding-agent
      self'.packages.tern
    ];
  };
}
