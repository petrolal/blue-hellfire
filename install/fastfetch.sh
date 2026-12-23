# Sourced by install.sh.

echo "Installing fastfetch config & branding..."
place "$here/fastfetch/config.jsonc" "$config/fastfetch/config.jsonc"
place "$here/fastfetch/compact.jsonc" "$config/fastfetch/compact.jsonc"
place "$here/branding/about.txt" "$config/fastfetch/about.txt"
# Animated pixel-art logo player (frames are pre-generated in logo/frames/)
place "$here/logo/hellfire-fetch" "$HOME/.local/bin/hellfire-fetch"
