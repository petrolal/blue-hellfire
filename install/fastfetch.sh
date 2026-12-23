# Sourced by install.sh.

echo "Installing fastfetch config & branding..."
place "$here/fastfetch/config.jsonc" "$config/fastfetch/config.jsonc"
place "$here/fastfetch/compact.jsonc" "$config/fastfetch/compact.jsonc"
place "$here/branding/about.txt" "$config/fastfetch/about.txt"
