#!/bin/bash

REAL_USER="${SUDO_USER:-$(whoami)}"
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)

curl -fsSL https://yazi-rs.github.io/builds/yazi-keyring.gpg | sudo tee /usr/share/keyrings/yazi-keyring.gpg >/dev/null
echo 'deb [signed-by=/usr/share/keyrings/yazi-keyring.gpg] https://yazi-rs.github.io/builds/ stable main' | tee /etc/apt/sources.list.d/yazi.list >/dev/null

echo "Updating package reps..."
apt update -y 1> /dev/null && echo "-> Success" || { echo "-> Failed"; exit 1; }
echo "Installing apt packages..."
apt install -y git neovim tmux yazi unzip 'grep' 1> /dev/null && echo "-> Success" || { echo "-> Failed"; exit 1; }
echo "Installing oh-my-posh..."
oh-my-posh --version &> /dev/null
if [[ $_ == "0" ]]; then
	echo "-> Exists. Skipping"
else
	curl -s https://ohmyposh.dev/install.sh | bash -s -- -d /usr/bin && echo "-> Success" || { echo "-> Failed"; exit 1; }
fi

echo "Upgrading packages..."
apt upgrade -y 1> /dev/null && echo "-> Success" || { echo "-> Failed"; exit 1; }

echo "---------------------"
echo "Cloning configs..."
rm -r /tmp/configs &> /dev/null
git clone https://github.com/j0hner/configs /tmp/configs && echo "-> Success" || { echo "-> Failed"; exit 1; }

cd /tmp/configs

echo "Applying nvim configs..."

if [ -d $REAL_HOME/.config/nvim ]; then
	echo "-> Exists"
	echo "   Skipping"
else
	unzip ./nvim.zip $REAL_HOME/.config/nvim && echo "-> Success" || { echo "-> Failed"; exit 1; }
fi

echo "Applying tmux configs..."

mv ./.tmux.conf $REAL_HOME/.tmux.conf

tmux source-file $REAL_HOME/.tmux.conf && echo "-> Success" || { echo "-> Failed"; exit 1; }

echo "Applying oh-my-posh config..."

mv ./J0hner-prompt.json $HOME/.config/ || { echo "-> Failed"; exit 1; }

if [[ $(grep -c $REAL_HOME/.bashrc 'oh-my-posh') -eq 0 ]]; then
	echo '# AUTO GENERATED OH-MY-POSH SETUP' >> $HOME/.bashrc
	echo 'eval $(oh-my-posh init bash -c $HOME/.config/J0hner-prompt.json)' >> $HOME/.bashrc	
	
	echo '-> Added to bashrc'
else
	echo '-> Found in bashrc'
	echo '   Skipping'
fi

echo "Sourcing .bashrc"
source $REAL_HOME/.bashrc
