# Inferna JupyterLab (VS Code / Cursor / VSCodium / Tarot-ide)

Adds **Inferna JupyterLab** to the *Select Kernel → Jupyter Kernel* list. Token is read from
`~/.local/state/inferna-jupyter/token` and the service is started via `inferna-jupyter-ctl url`.

Requires `inferna-jupyter-ctl` in PATH and the Microsoft Jupyter extension.

## Build a .vsix
    npx @vscode/vsce package --no-dependencies
    code --install-extension inferna-jupyter-1.0.0.vsix

## Publish
    npx @vscode/vsce publish      # VS Marketplace
    npx ovsx publish *.vsix       # Open VSX (Tarot-ide, VSCodium)
