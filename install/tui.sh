# Sourced by install.sh.

echo "Installing Blue-Hellfire TUI suite, MangoHud, and Qt6 themes..."
place "$here/btop/btop.conf" "$config/btop/btop.conf"
place "$here/btop/themes/blue-hellfire.theme" "$config/btop/themes/blue-hellfire.theme"
place "$here/yazi/yazi.toml" "$config/yazi/yazi.toml"
place "$here/yazi/theme.toml" "$config/yazi/theme.toml"
place "$here/cava/config" "$config/cava/config"
place "$here/bat/config" "$config/bat/config"
place "$here/mangohud/MangoHud.conf" "$config/MangoHud/MangoHud.conf"
place "$here/qt6ct/colors/blue-hellfire.conf" "$config/qt6ct/colors/blue-hellfire.conf"
place "$here/qt6ct/qt6ct.conf" "$config/qt6ct/qt6ct.conf"
place "$here/environment.d/60-blue-hellfire-qt6ct.conf" "$config/environment.d/60-blue-hellfire-qt6ct.conf"
