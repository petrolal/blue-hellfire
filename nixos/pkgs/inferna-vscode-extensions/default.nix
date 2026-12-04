# Bundles every extension folder under nixos/vscode-extensions/ (new ones are picked up automatically).
{ stdenvNoCC, lib }:

stdenvNoCC.mkDerivation {
  pname = "inferna-vscode-extensions";
  version = "1.0.0";

  src = lib.fileset.toSource {
    root = ../../vscode-extensions;
    fileset = lib.fileset.fileFilter (f: f.name != "ext.sh" && f.name != ".gitignore" && !(lib.hasSuffix ".vsix" f.name)) ../../vscode-extensions;
  };

  dontBuild = true;
  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/vscode-extensions
    for d in */; do
      [ -f "$d/package.json" ] && cp -r "$d" "$out/share/vscode-extensions/''${d%/}"
    done
    runHook postInstall
  '';
}
