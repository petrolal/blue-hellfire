# Symlinked into ~/.config/fish/conf.d/ by install.sh and scripts/20-dev-tools.sh.
# Each tool is skipped unless it's installed.

set -gx PYENV_ROOT "$HOME/.pyenv"
if test -d "$PYENV_ROOT/bin"
    fish_add_path --path --prepend "$PYENV_ROOT/bin"
    status is-interactive; and pyenv init - fish | source
end

# SDKMAN and nvm are bash functions, so these wrappers run them through bash.
# Skipped when a fish plugin (e.g. sdkman-for-fish, nvm.fish) already provides the command.
set -gx SDKMAN_DIR "$HOME/.sdkman"
if test -d "$SDKMAN_DIR"
    for candidate_bin in $SDKMAN_DIR/candidates/*/current/bin
        fish_add_path --path --prepend "$candidate_bin"
    end
    if not functions -q sdk
        function sdk --description 'SDKMAN (via bash)'
            bash -c 'source "$SDKMAN_DIR/bin/sdkman-init.sh"; sdk "$@"' sdk $argv
        end
    end
end

set -gx NVM_DIR "$HOME/.nvm"
if test -d "$NVM_DIR/versions/node"
    # Follow nvm's default alias (node, lts/*, 22, ...) to the newest matching install.
    set -l want node
    test -f "$NVM_DIR/alias/default"; and read want <"$NVM_DIR/alias/default"
    for i in 1 2 3 4 5
        test -f "$NVM_DIR/alias/$want"; or break
        read want <"$NVM_DIR/alias/$want"
    end
    set -l dirs $NVM_DIR/versions/node/v*
    set -l installed (path basename $dirs)
    set -l pick $installed
    if not contains -- $want node stable
        set -l v (string replace -r '^v' '' -- $want)
        set pick (string match -- "v$v" $installed) (string match -- "v$v.*" $installed)
    end
    set pick (printf '%s\n' $pick | sort -V | tail -1)
    test -n "$pick"; and fish_add_path --path --prepend "$NVM_DIR/versions/node/$pick/bin"
end
if test -s "$NVM_DIR/nvm.sh"; and status is-interactive; and not functions -q nvm
    function nvm --description 'nvm (via bash)'
        bash -c 'source "$NVM_DIR/nvm.sh"; nvm "$@"' nvm $argv
    end
end
