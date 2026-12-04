{
  stdenvNoCC,
  python3,
  systemd,
  xdg-utils,
  makeWrapper,
  inferna-vscode-extensions,
}:

stdenvNoCC.mkDerivation {
  pname = "inferna-jupyter";
  version = "1.0.0";

  src = ./.;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin
    install -m 755 inferna-jupyter-ctl.py $out/bin/inferna-jupyter-ctl
    patchShebangs $out/bin/inferna-jupyter-ctl
    wrapProgram $out/bin/inferna-jupyter-ctl \
      --set INFERNA_JUPYTER_VSCODE_EXT "${inferna-vscode-extensions}/share/vscode-extensions/inferna-jupyter" \
      --prefix PATH : "${python3}/bin:${systemd}/bin:${xdg-utils}/bin"

    extDir="$out/share/gnome-shell/extensions/jupyter@inferna"
    mkdir -p "$extDir"
    cp extension/metadata.json "$extDir/"
    cp extension/extension.js "$extDir/"
    cp extension/stylesheet.css "$extDir/"
    cp extension/inferna-jupyter-symbolic.svg "$extDir/"

    runHook postInstall
  '';
}
