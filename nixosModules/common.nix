{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.my.common;
in
{
  options.my.common.enable = (lib.mkEnableOption "general system configuration") // {
    default = true;
  };

  config = lib.mkIf cfg.enable {
    boot = {
      # Use the systemd-boot EFI boot loader.
      loader.systemd-boot.enable = true;
      loader.efi.canTouchEfiVariables = true;

      # Use latest kernel.
      kernelPackages = pkgs.linuxPackages_latest;

      tmp.cleanOnBoot = true;
    };

    # Set your time zone.
    time.timeZone = "America/Chicago";

    # Select internationalisation properties.
    i18n.defaultLocale = "en_US.UTF-8";

    networking.networkmanager.enable = true;

    services.tailscale.enable = true;

    hardware.bluetooth.enable = true;

    environment.systemPackages = with pkgs; [
      binutils
      file
      jq
      python3
      unzip
      vim
      wget
    ];

    users = {
      defaultUserShell = pkgs.zsh;
      users."${config.my.userName}" = {
        isNormalUser = true;
        description = "August Deer";
        extraGroups = [
          "networkmanager"
          "wheel"
          "video"
          "render"
        ];
      };
    };

    programs = {
      zsh.enable = true;
      gnupg.agent.enable = true;
      nix-ld.enable = true;
    };

    nix.channel.enable = false;
    nix.settings = {
      substituters = [
        "https://nix-community.cachix.org"
        "https://cache.numtide.com"
      ];

      trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      ];

      experimental-features = [
        "flakes"
        "nix-command"
      ];
    };
  };
}
