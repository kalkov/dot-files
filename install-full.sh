#!/usr/bin/env bash

./install-essential.sh

echo "Installing zsh"
sudo apt install zsh
chsh -s $(which zsh)

echo "Installing antigen"
curl -L git.io/antigen > ~/antigen.zsh


echo "Installing krew"

(
  set -x; cd "$(mktemp -d)" &&
  OS="$(uname | tr '[:upper:]' '[:lower:]')" &&
  ARCH="$(uname -m | sed -e 's/x86_64/amd64/' -e 's/\(arm\)\(64\)\?.*/\1\2/' -e 's/aarch64$/arm64/')" &&
  KREW="krew-${OS}_${ARCH}" &&
  curl -fsSLO "https://github.com/kubernetes-sigs/krew/releases/latest/download/${KREW}.tar.gz" &&
  tar zxvf "${KREW}.tar.gz" &&
  ./"${KREW}" install krew
)

echo "Installing kubectx"
kubectl krew install ctx

echo "Installing kubens"
kubectl krew install ns

echo "Installing RVM"
gpg --keyserver keyserver.ubuntu.com --recv-keys 409B6B1796C275462A1703113804BB82D39DC0E3 7D2BAF1CF37B13E2069D6956105BD0E739499BDB
sudo apt-add-repository -y ppa:rael-gc/rvm
sudo apt update
sudo apt install rvm
sudo usermod -a -G rvm $USER  

dotfiles_dir=~/dot-files/full

echo "Creating full symlinks..."

shopt -s dotglob
for source in $dotfiles_dir/*; do
    [[ "$(basename $source)" == "bin" ]] && continue
    [[ "$(basename $source)" == ".kube" ]] && continue
    [[ "$(basename $source)" == ".config" ]] && continue
    [[ "$(basename $source)" == ".claude" ]] && continue
    [[ "$(basename $source)" == ".codex" ]] && continue
    dest=~/${source##*/}
    echo "Symlinking: $source to: $dest"
    ln -sf $source $dest
done

echo "Installing bin scripts to ~/.local/bin..."
mkdir -p ~/.local/bin
for source in $dotfiles_dir/bin/*; do
    dest=~/.local/bin/$(basename $source)
    echo "Symlinking: $source to: $dest"
    ln -sf $source $dest
    chmod +x $source
done

echo "Installing kube load script..."
mkdir -p ~/.kube/config-files
ln -sf $dotfiles_dir/.kube/load-kube-configs.sh ~/.kube/load-kube-configs.sh
chmod +x $dotfiles_dir/.kube/load-kube-configs.sh
echo "Symlinked: $dotfiles_dir/.kube/load-kube-configs.sh to: ~/.kube/load-kube-configs.sh"

echo "Installing gh config..."
mkdir -p ~/.config/gh
ln -sf $dotfiles_dir/.config/gh/config.yml ~/.config/gh/config.yml
echo "Symlinked: $dotfiles_dir/.config/gh/config.yml to: ~/.config/gh/config.yml"

echo "Installing ghostty config..."
mkdir -p ~/.config/ghostty
ln -sf $dotfiles_dir/.config/ghostty/config ~/.config/ghostty/config
echo "Symlinked: $dotfiles_dir/.config/ghostty/config to: ~/.config/ghostty/config"

echo "Installing k9s config..."
mkdir -p ~/.config/k9s
ln -sf $dotfiles_dir/.config/k9s/config.yaml ~/.config/k9s/config.yaml
echo "Symlinked: $dotfiles_dir/.config/k9s/config.yaml to: ~/.config/k9s/config.yaml"

echo "Installing Claude Code settings..."
mkdir -p ~/.claude
ln -sf $dotfiles_dir/.claude/settings.json ~/.claude/settings.json
echo "Symlinked: $dotfiles_dir/.claude/settings.json to: ~/.claude/settings.json"
ln -sf $dotfiles_dir/.claude/statusline.sh ~/.claude/statusline.sh
chmod +x $dotfiles_dir/.claude/statusline.sh
echo "Symlinked: $dotfiles_dir/.claude/statusline.sh to: ~/.claude/statusline.sh"

if command -v codex >/dev/null; then
    "$(dirname -- "${BASH_SOURCE[0]}")/install-codex-statusline.sh" || exit 1
fi

echo "Installing AWS config..."
mkdir -p ~/.aws
chmod 700 ~/.aws
ln -sf $dotfiles_dir/.aws/config ~/.aws/config
echo "Symlinked: $dotfiles_dir/.aws/config to: ~/.aws/config"

echo "Done"
