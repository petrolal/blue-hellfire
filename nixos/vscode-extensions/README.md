# VS Code extensions (VS Code, Cursor, VSCodium, Tarot-ide)

One folder per extension: `vscode-extensions/<name>/` with its own `package.json`
(plain JS, no build step required; add one if you need TypeScript).

| Extension | Purpose |
|---|---|
| `inferna-jupyter` | Registers the local on-demand JupyterLab in the kernel picker |

## Workflow (`vscode-extensions/ext.sh`)
    ./ext.sh list                    # extensions + versions
    ./ext.sh new my-ext              # scaffold a new extension
    ./ext.sh package [name|all]      # build .vsix into ./dist (git-ignored)
    ./ext.sh install [name|all] [editor-extensions-dir]   # dev install, default ~/.vscode/extensions

## Nix integration
`pkgs/inferna-vscode-extensions` copies **every** folder here to
`$out/share/vscode-extensions/<name>`, so a new extension is bundled automatically.
Add per-extension installers (like `inferna-jupyter-ctl editor`) as needed.

## Publishing
Set your own `publisher`, `repository` and add a `LICENSE`, then
`npx @vscode/vsce publish` (Marketplace) or `npx ovsx publish dist/<name>.vsix` (Open VSX).
