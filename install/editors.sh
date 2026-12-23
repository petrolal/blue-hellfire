# Sourced by install.sh.

echo "Installing VS Code and Zed editor configs..."
place "$here/vscode/settings.json" "$config/Code/User/settings.json"
place "$here/zed/settings.json" "$config/zed/settings.json"
place "$here/zed/themes/fedora-hellfire.json" "$config/zed/themes/fedora-hellfire.json"
