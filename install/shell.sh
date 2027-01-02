# Sourced by install.sh.

echo "Installing Fish config, conf.d snippets, and Starship prompt..."
place "$here/fish/config.fish" "$config/fish/config.fish"
for snippet in "$here/fish/conf.d"/*.fish; do
  place "$snippet" "$config/fish/conf.d/$(basename "$snippet")"
done
place "$here/starship/starship.toml" "$config/starship.toml"

# Personal files are yours to edit, so they're real files, not links.
# fish/users/$USER.fish is read straight from the repo by config.fish.
user_name="${USER:-$(id -un)}"
for personal in "$here/fish/users/$user_name.fish" "$config/fish/user-fish.fish"; do
  if [[ ! -e "$personal" ]]; then
    mkdir -p "$(dirname "$personal")"
    cp "$here/fish/user-fish.fish.example" "$personal"
    echo "Created personal Fish config at $personal"
  else
    echo "Keeping existing personal Fish config at $personal"
  fi
done
