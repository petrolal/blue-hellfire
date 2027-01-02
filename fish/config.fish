# Blue-Hellfire Fish configuration: the defaults every install gets (managed by blue-hellfire).
#
# Personal config is loaded FIRST, so anything set there wins and these defaults
# only fill in what it left alone:
#   <repo>/fish/users/$USER.fish      per-user, tracked in git (./install.sh creates it)
#   ~/.config/fish/user-fish.fish     this machine only, never tracked
# Set any of these to 0 in a personal file to turn that default off:
#   blue_hellfire_colors  blue_hellfire_aliases  blue_hellfire_prompt  blue_hellfire_startup_fetch
# blue_hellfire_logo_seconds: how long the startup logo animates in non-Kitty terminals (default 3, 0 = still).

set -l blue_hellfire_fish_dir (path dirname (path resolve (status filename)))

set -l blue_hellfire_palette \
    "fish_color_normal e6edf3" \
    "fish_color_command 58c4ff" \
    "fish_color_keyword b193c8" \
    "fish_color_quote aad0ee" \
    "fish_color_redirection 51a2da" \
    "fish_color_end 9baec8" \
    "fish_color_error db3279" \
    "fish_color_param e6edf3" \
    "fish_color_valid_path --underline" \
    "fish_color_option aad0ee" \
    "fish_color_comment 5c708a" \
    "fish_color_selection --background=1a2330" \
    "fish_color_search_match --background=1a2330" \
    "fish_color_operator 3c6eb4" \
    "fish_color_escape 51a2da" \
    "fish_color_autosuggestion 5c708a" \
    "fish_pager_color_progress 9baec8" \
    "fish_pager_color_prefix 58c4ff --bold" \
    "fish_pager_color_completion e6edf3" \
    "fish_pager_color_description 9baec8" \
    "fish_pager_color_selected_background --background=1a2330"

# Variables the defaults manage; any a personal file changes are left alone.
set -l blue_hellfire_managed (string replace -r ' .*' '' -- $blue_hellfire_palette) FZF_DEFAULT_OPTS EZA_COLORS
set -l blue_hellfire_before
for name in $blue_hellfire_managed
    set -l val (string join \x1e -- $$name)
    set -a blue_hellfire_before "$val"
end

for personal in "$blue_hellfire_fish_dir/users/$USER.fish" "$HOME/.config/fish/user-fish.fish"
    test -f "$personal"; and source "$personal"
end

set -l blue_hellfire_user_set
for i in (seq (count $blue_hellfire_managed))
    set -l name $blue_hellfire_managed[$i]
    set -l cur (string join \x1e -- $$name)
    test "$cur" = "$blue_hellfire_before[$i]"; or set -a blue_hellfire_user_set $name
end

function __blue_hellfire_on -a name
    not set -q $name; or test "$$name" != 0
end

# True unless a personal file (or ~/.config/fish/functions/) already defines it.
function __blue_hellfire_free -a name
    set -l where (functions --details $name)
    test "$where" = n/a
    or string match -q 'embedded:*' -- $where
    or string match -q -- "$__fish_data_dir/*" $where
end

if status is-interactive
    set -g fish_greeting

    if __blue_hellfire_on blue_hellfire_colors
        for entry in $blue_hellfire_palette
            set -l parts (string split ' ' -- $entry)
            contains -- $parts[1] $blue_hellfire_user_set; or set -g $parts[1] $parts[2..]
        end
    end

    # Starship prompt (configured via ~/.config/starship.toml)
    if __blue_hellfire_on blue_hellfire_prompt; and command -q starship
        starship init fish | source
    end

    if command -q zoxide
        zoxide init fish | source
    end

    if command -q mise
        mise activate fish | source
    end

    # Blue-Hellfire FZF theme ("Fedora Blue Hellfire": fedora blue, crimson border, cyan highlights)
    contains FZF_DEFAULT_OPTS $blue_hellfire_user_set; or set -gx FZF_DEFAULT_OPTS "\
--color=bg+:#1a2330,fg:#e6edf3,fg+:#e6edf3,hl:#51a2da,hl+:#58c4ff \
--color=border:#db3279,prompt:#51a2da,pointer:#51a2da,marker:#58c4ff \
--color=spinner:#58c4ff,header:#5c708a,info:#f5a326,gutter:#0d1117 \
--border=rounded --height=45% --layout=reverse \
--prompt='󰈸 ' --pointer='❯' --marker='◆'"

    if __blue_hellfire_on blue_hellfire_aliases
        if command -q eza
            contains EZA_COLORS $blue_hellfire_user_set; or set -gx EZA_COLORS "di=1;38;2;88;196;255:ln=38;2;235;116;52:ex=1;38;2;170;208;238:da=38;2;92;112;138:uu=38;2;245;163;38:gu=38;2;177;147;200:sn=38;2;81;162;218:sb=38;2;92;112;138:ga=38;2;88;196;255:gm=38;2;81;162;218:gd=38;2;60;110;180"
            __blue_hellfire_free ls; and alias ls "eza --icons=auto --group-directories-first"
            __blue_hellfire_free ll; and alias ll "eza -la --icons=auto --group-directories-first --git"
            __blue_hellfire_free la; and alias la "eza -a --icons=auto --group-directories-first"
            __blue_hellfire_free lt; and alias lt "eza --tree --level=2 --icons=auto --group-directories-first"
        end

        if command -q bat
            __blue_hellfire_free cat; and alias cat "bat --paging=never"
        end
    end

    # Yazi wrapper: press 'y' to browse files with Kitty image preview and cd on exit
    if command -q yazi; and __blue_hellfire_free y
        function y
            set -l tmp (mktemp -t "yazi-cwd.XXXXXX")
            yazi $argv --cwd-file="$tmp"
            if set -l cwd (command cat -- "$tmp"); and [ -n "$cwd" ]; and [ "$cwd" != "$PWD" ]
                builtin cd -- "$cwd"
            end
            rm -f -- "$tmp"
        end
    end

    # Full dashboard, and the pixel-art logo animating until a key is pressed.
    set -l hellfire_fetch (path dirname $blue_hellfire_fish_dir)/logo/hellfire-fetch
    __blue_hellfire_free dash; and alias dash "fastfetch"
    if __blue_hellfire_free hellfire; and test -x $hellfire_fetch
        alias hellfire "$hellfire_fetch --loop -- --config $HOME/.config/fastfetch/compact.jsonc"
    end

    # Quick system info on each new interactive shell (skip in nested panes/editors), with the
    # pixel-art sprite (logo/frames/) beside it, scaled to fastfetch's height. In Kitty-graphics
    # terminals (Ghostty, Kitty, WezTerm) the terminal loops it forever and the prompt is free
    # at once (the old 3D ring's method). Terminals without Kitty graphics (e.g. Ptyxis/VTE) get it
    # redrawn as text for blue_hellfire_logo_seconds (default 3; 0 = still); any key stops it early.
    if __blue_hellfire_on blue_hellfire_startup_fetch
        and test "$SHLVL" -le 1
        and not set -q INSIDE_EMACS
        and not set -q NVIM
        and not set -q TMUX
        and command -q fastfetch
        and test -f "$HOME/.config/fastfetch/compact.jsonc"
        if test -x $hellfire_fetch; and command -q python3
            set -q blue_hellfire_logo_seconds; or set -l blue_hellfire_logo_seconds 3
            $hellfire_fetch --seconds $blue_hellfire_logo_seconds -- --config "$HOME/.config/fastfetch/compact.jsonc"
        else
            fastfetch --config "$HOME/.config/fastfetch/compact.jsonc"
        end
    end
end

functions --erase __blue_hellfire_on __blue_hellfire_free
