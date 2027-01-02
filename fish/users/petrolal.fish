# Personal Fish configuration, loaded BEFORE the Blue-Hellfire defaults in config.fish:
# anything you set here wins, and the defaults only fill in what you leave alone.
#
# Two files use this template:
#   <repo>/fish/users/<username>.fish   tracked in git, follows you to every machine
#   ~/.config/fish/user-fish.fish       this machine only, never tracked
# ./install.sh creates each one if it's missing and never overwrites it.

# --- Turn Blue-Hellfire defaults off (uncomment) ---------------------------------
# set -g blue_hellfire_colors 0            # keep fish's stock colors
# set -g blue_hellfire_aliases 0           # no eza ls/ll/la/lt or bat cat
# set -g blue_hellfire_prompt 0            # don't start Starship
# set -g blue_hellfire_startup_fetch 0     # no fastfetch / 3D ring on new shells

# --- Environment -------------------------------------------------------------
# set -gx EDITOR nvim
# set -gx VISUAL $EDITOR
# set -gx BROWSER firefox

# --- PATH --------------------------------------------------------------------
# fish_add_path --path "$HOME/go/bin"
# fish_add_path --path "$HOME/.cargo/bin"

if status is-interactive
    # --- Aliases (yours replace the Blue-Hellfire ones of the same name) -----------
    # alias ll "ls -lah"
    # alias g git

    # --- Abbreviations (expand as you type) -----------------------------------
    # abbr -a gs git status
    # abbr -a gc git commit
    # abbr -a dnfu "sudo dnf upgrade --refresh"

    # --- Colors (override single Blue-Hellfire colors) ------------------------------
    # set -g fish_color_command ff8800
end

# --- Functions ---------------------------------------------------------------
# function mkcd --description 'Make a directory and cd into it'
#     mkdir -p $argv[1]; and cd $argv[1]
# end
