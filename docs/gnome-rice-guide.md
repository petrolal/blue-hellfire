# Como Funciona o Rice no GNOME

Este guia explica a estrutura de temas, CSS, papel de parede e extensões do GNOME configurada neste repositório.

---

## Estrutura de Arquivos do Rice

```text
blue-hellfire/
├── assets/
│   └── wallpapers/
│       └── blue-hellfire.jpeg                  # Papel de parede default do tema Blue-Hellfire
├── gnome/
│   ├── apply-theme.sh                    # Helper `blue-hellfire-theme` (aplicar / recarregar / resetar)
│   ├── extensions-dconf.sh               # Helper `blue-hellfire-extensions` (salvar / restaurar dconf)
│   ├── extensions.dconf                  # Snapshot das configurações das extensões já instaladas
│   └── themes/
│       └── Blue-Hellfire/                      # Tema base editável
│           ├── theme.env                 # color-scheme, accent-color, gtk-theme e wallpaper opcional
│           ├── gtk-4.0/gtk.css           # Cores/CSS dos apps GTK4 & Libadwaita
│           ├── gtk-3.0/gtk.css           # Cores/CSS dos apps GTK3 (adw-gtk3-dark)
│           └── gnome-shell/
│               └── gnome-shell.css       # CSS da barra superior, menus, overview, dock e OSD
└── install.sh                            # Instala symlinks em ~/.themes, ~/.config/gtk-* e ~/.local/bin/blue-hellfire-theme
```

Este repositório é puramente dotfiles: ele não instala GNOME, extensões, fontes
nem drivers. Assume que você já tem uma instalação GNOME funcionando com o
que quiser ter instalado (extensões via **Extension Manager**, `adw-gtk3`,
cursores, etc.) — `install.sh` só symlinka configuração sobre isso.

---

## O que `install.sh` faz

- Symlinka todos os temas de `gnome/themes/*` em `~/.themes/`.
- Symlinka o wallpaper default do tema Blue-Hellfire em `~/.local/share/backgrounds/blue-hellfire/`.
- Instala `blue-hellfire-theme` e `blue-hellfire-extensions` em `~/.local/bin/`.
- Aplica o tema `Blue-Hellfire` (CSS + `gsettings`) uma vez, no final da instalação.
- Restaura `gnome/extensions.dconf` nas extensões que você já tiver instalado (se houver uma sessão D-Bus ativa).

---

## Como editar cores, CSS e papel de parede

### 1. Editar cores e CSS dos aplicativos (`GTK4 / Libadwaita` e `GTK3`)
- **Apps GTK4 / Libadwaita** (Nautilus, GNOME Console, Configurações, etc.): edite [`gnome/themes/Blue-Hellfire/gtk-4.0/gtk.css`](../gnome/themes/Blue-Hellfire/gtk-4.0/gtk.css) (variáveis `--accent-bg-color`, `--window-bg-color`, `--headerbar-bg-color`, `--card-bg-color`, etc.).
- **Apps GTK3**: edite [`gnome/themes/Blue-Hellfire/gtk-3.0/gtk.css`](../gnome/themes/Blue-Hellfire/gtk-3.0/gtk.css).
- Para ver o resultado, feche e reabra o aplicativo.

### 2. Editar o CSS do GNOME Shell (barra superior, menus, overview, OSD)
- Edite [`gnome/themes/Blue-Hellfire/gnome-shell/gnome-shell.css`](../gnome/themes/Blue-Hellfire/gnome-shell/gnome-shell.css).
- O arquivo importa primeiro o stylesheet oficial do GNOME Shell (`@import url("resource:///org/gnome/shell/theme/gnome-shell-dark.css");`), então só o que você sobrescrever é alterado — seguro entre atualizações do GNOME.
- **Recarregar ao vivo sem reiniciar a sessão:**
  ```bash
  blue-hellfire-theme Blue-Hellfire
  ```
- **Inspecionar classes CSS do GNOME Shell:** pressione `Alt+F2`, digite `lg` (*Looking Glass*) e use o seletor de elementos.

### 3. Criar novos temas e alternar entre eles
1. Duplique o tema base:
   ```bash
   cp -r ~/blue-hellfire/gnome/themes/Blue-Hellfire ~/blue-hellfire/gnome/themes/MeuTema
   ```
2. Edite `theme.env`, `gtk-4.0/gtk.css`, `gtk-3.0/gtk.css` e `gnome-shell/gnome-shell.css` dentro de `MeuTema/`.
   - Opcional: coloque um arquivo `wallpaper.png` / `.jpg` / `.jpeg` / `.webp` na pasta `MeuTema/` (ou defina `WALLPAPER="..."` em `theme.env`) para o tema trocar o papel de parede automaticamente.
3. Aplique ou liste temas:
   ```bash
   blue-hellfire-theme --list
   blue-hellfire-theme MeuTema
   ```
4. Voltar para os padrões limpos sem CSS customizado:
   ```bash
   blue-hellfire-theme --reset
   ```

### 4. Trocar o papel de parede default
Substitua [`assets/wallpapers/blue-hellfire.jpeg`](../assets/wallpapers/blue-hellfire.jpeg) (é o fallback que `blue-hellfire-theme` usa quando o tema ativo não define o seu próprio `wallpaper.*`), ou prefira o caminho do passo 3: dê ao seu próprio tema um `wallpaper.*`/`WALLPAPER=` em `theme.env`.

---

## Descobrir chaves GSettings e gerenciar extensões

- **Descobrir qualquer chave modificada na interface:**
  ```bash
  dconf watch /
  ```
- **Testar ajustes rápidos:**
  ```bash
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
  gsettings set org.gnome.desktop.interface accent-color 'red'
  gsettings reset org.gnome.desktop.interface accent-color
  ```
- **Instalar extensões:** pelo **Extension Manager** (`gnome-extension-manager`) ou extensions.gnome.org — este repositório não instala nenhuma.
- **Salvar e restaurar os ajustes das extensões:** depois de configurar as extensões já instaladas, rode `blue-hellfire-extensions save` para salvar em `gnome/extensions.dconf` (restaurado automaticamente pelo `./install.sh` ou com `blue-hellfire-extensions load`).
