# Sourced by install.sh.

echo "Installing Inferna TUI suite, MangoHud, and Qt6 themes..."
place "$here/btop/btop.conf" "$config/btop/btop.conf"
place "$here/btop/themes/inferna.theme" "$config/btop/themes/inferna.theme"
place "$here/yazi/yazi.toml" "$config/yazi/yazi.toml"
place "$here/yazi/theme.toml" "$config/yazi/theme.toml"
place "$here/cava/config" "$config/cava/config"
place "$here/bat/config" "$config/bat/config"
place "$here/mangohud/MangoHud.conf" "$config/MangoHud/MangoHud.conf"
place "$here/qt6ct/colors/inferna.conf" "$config/qt6ct/colors/inferna.conf"
place "$here/qt6ct/qt6ct.conf" "$config/qt6ct/qt6ct.conf"
place "$here/environment.d/60-inferna-qt6ct.conf" "$config/environment.d/60-inferna-qt6ct.conf"
