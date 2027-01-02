# Symlinked into ~/.config/fish/conf.d/ by install.sh; finds the repo through its own link.

set -l repo (path dirname (path dirname (path dirname (path resolve (status filename)))))

set -gx BLUE_HELLFIRE $repo
set -gx BLUE_HELLFIRE_THEMES_DIR $repo/gnome/themes

for bin_dir in $HOME/.local/bin $repo/bin $repo/gnome/bin
    test -d $bin_dir; and fish_add_path --path --prepend $bin_dir
end
