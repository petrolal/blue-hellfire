# Inferna Menu — especificação de design

Menu de instalação e gerenciamento no estilo Omarchy, projetado para **GNOME (Wayland) + NixOS**.
**Status:** decisões fechadas na documentação; pronto para implementação.

## Objetivos

- Menu hierárquico e pesquisável (categoria → item → ação) acessível por **atalho de teclado** e por **ícone na barra superior**.
- **Três modos de instalação**, escolhidos por item — nenhum deles exige `git commit` nem suja o repositório de dotfiles:
  1. **Definitiva (NixOS, local da máquina):** grava em `/etc/nixos/local-menu.nix` (fora do git de `inferna-dotfiles`) e roda `inferna-rebuild`. Persiste nessa máquina entre rebuilds sem ficar atrelada ao código-fonte.
  2. **Flatpak (Flathub, local da máquina):** `flatpak install --user flathub <id>`. Instalação permanente por usuário, sem rebuild e sem tocar no git.
  3. **Temporária:** `nix shell nixpkgs#<pkg>` ou `nix run nixpkgs#<pkg>` em um Ghostty; some ao fechar.
- Catálogo orientado a dados (`nixos/menu/<categoria>.toml`), fácil de editar sem mexer em código.

## Decisões tomadas

### 1. Launcher: GTK4 + Libadwaita (em vez de Fuzzel ou Walker)

- **Por que não Fuzzel/Walker:** o compositor do GNOME (**Mutter**) não implementa o protocolo `wlr-layer-shell`. O **Fuzzel** depende exclusivamente dele e não abre no GNOME Wayland; o **Walker** usa `gtk4-layer-shell`, ficando instável/sem overlay nativo no GNOME.
- **Escolha:** um app leve e nativo em **GTK4 + Libadwaita** (Python + PyGObject), estilizado automaticamente pelo tema do GNOME (claro/escuro, cor de destaque, cantos arredondados, navegação 100% por teclado com busca instantânea, setas, `Enter` e `Esc`).
- **Complemento:** ícone na barra superior (extensão GNOME nativa com `PopupMenu`) que abre o mesmo menu ou ações rápidas.

### 2. Persistência por máquina sem commit

- O flake do host em `/etc/nixos/flake.nix` já é gerado por máquina (fora do git do `inferna-dotfiles`).
- O `inferna-menu` gerencia um arquivo local `/etc/nixos/local-menu.nix` (importado em `extraModules` do `/etc/nixos/flake.nix`):

```nix
# Gerenciado automaticamente por inferna-menu (não versionado no inferna-dotfiles)
{ pkgs, ... }:
{
  dotfiles.gaming.enable = true;
  environment.systemPackages = with pkgs; [
    obsidian
    dbeaver-bin
  ];
}
```

- **Instalar definitivo:** atualiza `/etc/nixos/local-menu.nix` e executa `inferna-rebuild` (em Ghostty).
- **Remover definitivo:** remove a opção/pacote de `/etc/nixos/local-menu.nix` e executa `inferna-rebuild`.
- **Dotfiles limpo:** o `git status` do `inferna-dotfiles` nunca fica sujo.

### 3. Flatpak integrado

- Um módulo leve `nixos/modules/flatpak.nix` habilita `services.flatpak.enable = true` e garante o remoto `flathub` (via `systemd.user.services` ou script de ativação).
- Apps que não existem no nixpkgs ou funcionam melhor sandboxed (ex.: Spotify, Discord, Bottles, ProtonUp-Qt, apps proprietários) podem oferecer opção **Flatpak** diretamente no menu.

## Arquitetura

```mermaid
flowchart LR
    K["Atalho Super+Alt+Espaço"] --> M["inferna-menu (GTK4 / Libadwaita)"]
    B["Ícone na barra (extensão GNOME)"] --> M
    M --> C["catálogo: nixos/menu/*.toml"]
    C -->|definitiva NixOS| D["edita /etc/nixos/local-menu.nix + inferna-rebuild"]
    C -->|Flatpak| F["flatpak install --user flathub <id>"]
    C -->|temporária| T["ghostty -e nix shell nixpkgs#pkg"]
    C -->|remover| R["remove de local-menu.nix + rebuild / flatpak uninstall"]
```

| Peça | Escolha | Observação |
|---|---|---|
| Interface principal | App GTK4 + Libadwaita (Python/PyGObject) | Estável no Wayland/Mutter, visual 100% nativo do GNOME |
| Catálogo | `nixos/menu/<categoria>.toml` | 1 arquivo por categoria |
| Estado da máquina (NixOS) | `/etc/nixos/local-menu.nix` | Fora do git, sem commit |
| Estado da máquina (Flatpak) | `~/.local/share/flatpak` | Por usuário, sem rebuild |
| Ícone na barra | Extensão GNOME (`inferna-menu@inferna`) | Mesmo padrão nativo do widget do Jupyter |
| Atalhos | `dconf` declarativo em `gnome.nix` | — |
| Execução de comandos | Janela Ghostty com log ao vivo e confirmação | — |

### Formato de um item do catálogo (exemplo)

```toml
[[item]]
id       = "steam"
name     = "Steam"
desc     = "Loja e launcher de jogos"
category = "games"
persist  = { option = "dotfiles.gaming.enable" }   # definitiva (módulo NixOS)
flatpak  = "com.valvesoftware.Steam"               # definitiva (Flatpak, opcional)
temp     = { pkg = "nixpkgs#steam-run" }           # temporária (opcional)

[[item]]
id       = "obsidian"
name     = "Obsidian"
desc     = "Base de conhecimento em Markdown"
category = "productivity"
persist  = { pkg = "obsidian" }                    # definitiva (pacote em local-menu.nix)
flatpak  = "md.obsidian.Obsidian"
temp     = { pkg = "nixpkgs#obsidian", cmd = "obsidian" }
```

### Fluxos

- **Instalar (NixOS definitivo):** confirma → atualiza `/etc/nixos/local-menu.nix` → `inferna-rebuild` no Ghostty → notifica.
- **Instalar (Flatpak):** confirma → `flatpak install -y --user flathub <id>` no Ghostty → notifica.
- **Experimentar (temporário):** abre Ghostty com `nix shell nixpkgs#<pkg>` (ou `nix run`); some ao fechar.
- **Remover:** detecta automaticamente se o item está em `local-menu.nix` ou em `flatpak list` e remove da forma correspondente.
- **Atualizar:** `git pull` + `inferna-rebuild`, `nix flake update`, `flatpak update`, limpeza de gerações (`nh clean`).
- **Ações de sistema:** gerações anteriores (rollback), logs, informações de hardware.

## Categorias aprovadas (v1)

🧩 = já existe módulo no repositório.

### 🎮 Games
Steam 🧩, Heroic (Epic/GOG) 🧩, Lutris 🧩, RetroArch 🧩, GameMode 🧩, MangoHud, Prism Launcher (Minecraft), Bottles (Flatpak), ProtonUp-Qt (Flatpak), emuladores (PCSX2, RPCS3, Dolphin, Ryujinx), Discord, OBS (captura).

### 💻 Desenvolvimento — linguagens
Python (uv), Node (fnm/pnpm/bun), Go, Rust (rustup), Java (JDK 17/21), .NET, Zig, PHP, Ruby, Elixir, C/C++ (gcc, clang, cmake).

### 🛠️ Desenvolvimento — ferramentas
Docker 🧩, Podman, kubectl/k9s/lazydocker, Terraform, Ansible, Git extras (lazygit, gh, delta), direnv, devenv, Postman/Bruno, DBeaver, bancos locais (PostgreSQL, Redis, MySQL, MongoDB).

### ✍️ Editores / IDEs
VS Code, Cursor, Tarot IDE, Zed, Neovim, Helix, JetBrains (IDEA, PyCharm, GoLand), Sublime.

### 🤖 IA e Dados
Ollama 🧩, Jupyter 🧩, Claude Code, Gemini CLI, LM Studio, llama.cpp, ComfyUI, extensões de kernel (CUDA, PyTorch).

### 🌐 Navegadores
Chrome, Firefox, Brave, Zen (Flatpak), Chromium, LibreWolf.

### 💬 Comunicação
Discord, Telegram, Slack, WhatsApp (web app), Signal, Teams (web app), Zoom.

### 🎬 Mídia e criatividade
VLC, mpv, Spotify, OBS Studio, Kdenlive, GIMP, Inkscape, Krita, Blender, Audacity, HandBrake.

### 🧰 Produtividade
LibreOffice, Obsidian, Notion (web app), Bitwarden, 1Password, Thunderbird, Zotero, calibre.

### 🖥️ Terminal e shell
Ghostty 🧩, Fish 🧩, Starship 🧩, bat 🧩, btop 🧩, fastfetch 🧩, yazi 🧩, tmux, zellij, eza, ripgrep, fzf, zoxide.

### 🔒 Segurança e rede
Tailscale, WireGuard, ProtonVPN, Wireshark, nmap, GnuPG, YubiKey tools, firewall.

### 🎨 Aparência (rice)
Temas GTK/Shell, ícones, fontes 🧩, papéis de parede, extensões GNOME, Plymouth 🧩, cursores.

### ⚙️ Sistema e hardware
Driver NVIDIA 🧩, modo GPU híbrida, bluetooth, impressoras (CUPS), Flatpak/Flathub, firmware (fwupd), bateria/energia, backups (restic, Timeshift).

### 🔄 Manutenção
Atualizar sistema, atualizar Flatpaks, trocar de geração (rollback), limpar gerações antigas, ver logs do rebuild, reinstalar o bootstrap.

## Estrutura do menu (nível 1)

```
Inferna
├── Instalar        → Games · Dev · Editores · IA · Navegadores · Mídia · ...
│                     (escolhe entre NixOS local ou Flatpak quando ambos existem)
├── Experimentar    → (mesmas categorias, modo temporário com nix shell/run)
├── Remover         → lista apenas o que foi instalado via menu (NixOS local + Flatpak)
├── Atualizar       → sistema · flake · flatpaks · limpeza
├── Configurar      → aparência · hardware · atalhos
└── Sobre / Logs
```

## Atalhos (GNOME)

| Atalho | Ação |
|---|---|
| `Super+Alt+Espaço` | Menu principal |
| `Super+Alt+I` | Instalar |
| `Super+Alt+E` | Experimentar (temporário) |
| `Super+Alt+U` | Atualizar |

## Fases de implementação

1. **Base declarativa:** módulo `nixos/modules/flatpak.nix` + suporte a `/etc/nixos/local-menu.nix` no `bootstrap.sh` e no host atual.
2. **Catálogo + backend (`inferna-menu-ctl`):** leitura de `nixos/menu/*.toml`, edição segura de `/etc/nixos/local-menu.nix`, ações NixOS/Flatpak/temporárias no Ghostty.
3. **Interface gráfica GTK4/Libadwaita (`inferna-menu`):** busca instantânea, navegação por teclado, indicadores de instalado/modo + atalhos via `dconf` em `gnome.nix`.
4. **Ícone na barra (extensão GNOME):** botão nativo na barra superior abrindo o menu e ações rápidas.
5. **Extras:** busca livre no nixpkgs/Flathub, favoritos, histórico local.
