#!/bin/bash


curl -fsSL https://yazi-rs.github.io/builds/yazi-keyring.gpg | sudo tee /usr/share/keyrings/yazi-keyring.gpg >/dev/null
echo 'deb [signed-by=/usr/share/keyrings/yazi-keyring.gpg] https://yazi-rs.github.io/builds/ stable main' | tee /etc/apt/sources.list.d/yazi.list >/dev/null

echo "Updating package reps..."
apt update -y 1> /dev/null && echo "-> Done" || echo "-> Error"
echo "Installing tools..."
apt install -y git neovim tmux yazi unzip 1> /dev/null && echo "-> Done" || echo "-> Error"
echo "Upgrading packages..."
apt upgrade -y 1> /dev/null && echo "-> Done" || echo "-> Error"

echo "-> Done"

git clone https://github.com/j0hner/configs /tmp/configs

cd /tmp/configs

unzip ./nvim.zip $HOME/.config/nvim
mv ./.tmux.conf $HOME/.tmux.conf

tmux source-file $HOME/.tmux.conf
