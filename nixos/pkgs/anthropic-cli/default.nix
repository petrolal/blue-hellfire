{
  lib,
  stdenvNoCC,
  fetchurl,
  installShellFiles,
}:

let
  version = "2.16.0";

  sources = {
    x86_64-linux = {
      arch = "amd64";
      hash = "sha256-p7UZpgOdxNKljbJSX09+jQB36tHF7atzh4Vs6fP/fNY=";
    };
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-v7oCse7h/UisDegdE67yM7+VYaXidgkDY0l5QMfj+y4=";
    };
  };

  srcInfo =
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "anthropic-cli: unsupported platform ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation {
  pname = "anthropic-cli";
  inherit version;

  src = fetchurl {
    url = "https://github.com/anthropics/anthropic-cli/releases/download/v${version}/ant_${version}_linux_${srcInfo.arch}.tar.gz";
    inherit (srcInfo) hash;
  };

  sourceRoot = ".";

  nativeBuildInputs = [ installShellFiles ];

  installPhase = ''
    runHook preInstall

    install -Dm755 ant "$out/bin/ant"
    installManPage man/man1/ant.1.gz
    installShellCompletion --cmd ant \
      --bash completions/ant.bash \
      --fish completions/ant.fish \
      --zsh completions/ant.zsh

    runHook postInstall
  '';

  meta = {
    description = "Official Anthropic CLI (`ant`) for the Claude API and platform";
    homepage = "https://github.com/anthropics/anthropic-cli";
    license = lib.licenses.mit;
    mainProgram = "ant";
    platforms = builtins.attrNames sources;
  };
}
