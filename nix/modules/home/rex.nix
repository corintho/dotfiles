{
  config,
  files,
  inputs,
  pkgs,
  ...
}:

{
  # Rex (terminal multiplexer) config. init.lua is an out-of-store symlink to
  # files/rex so edits apply without a rebuild.
  xdg.configFile."rex/init.lua".source = config.lib.file.mkOutOfStoreSymlink "${files}/rex/init.lua";

  # Rex Program Resume: omp reports its own nix store path (bin package and
  # wrapper) as the program, and Rex has no glob for it. Generate the list so
  # it tracks omp updates; init.lua dofile()s this fragment.
  xdg.configFile."rex/omp-resume.lua".text = ''
    return {
      "omp",
      "${inputs.omp-nix.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/omp",
      "${config.programs.omp.package}/bin/omp",
    }
  '';
}
