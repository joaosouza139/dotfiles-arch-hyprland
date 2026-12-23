#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
[[ $EUID != 0 ]] || { echo 'Execute sem sudo.'; exit 1; }
[[ -f "$root/config/hypr/hyprland.lua" && -f "$root/packages.txt" ]] || { echo 'Exportação incompleta.'; exit 1; }
backup="$HOME/.local/state/rice-backups/$(date +%Y%m%d-%H%M%S)"
read -r -p "Instalar rice e salvar backup em $backup? [s/N] " answer
[[ $answer == [sS] ]] || exit 0
sudo -v
mapfile -t packages < <(tr '[:space:]' '\n' < "$root/packages.txt" | sed '/^$/d')
sudo pacman -Syu --needed "${packages[@]}"
if ! command -v yay >/dev/null; then
 tmp=$(mktemp -d)
 git clone https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
 (cd "$tmp/yay-bin" && makepkg -si)
 rm -rf "$tmp"
fi
mapfile -t aur < "$root/packages-aur.txt"
yay -S --needed "${aur[@]}"
mkdir -p "$backup"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -a "$root/config" "$stage/config"
# Rewrite only text configs; replace all literal monitor declarations with a portable fallback.
python - "$stage/config" "$(<"$root/source-home")" "$HOME" <<'PY'
import pathlib,re,sys
base=pathlib.Path(sys.argv[1]); old,new=sys.argv[2:]
for p in base.rglob('*'):
 if not p.is_file() or p.suffix not in {'.lua','.conf','.sh','.json','.jsonc','.ini','.toml','.rasi','.css','.kvconfig'} and p.name!='kdeglobals': continue
 try: s=p.read_text()
 except UnicodeError: continue
 p.write_text(s.replace(old+'/',new+'/'))
p=base/'hypr/hyprland.lua'; s=p.read_text()
pattern=r'(?m)^[ \t]*hl\.monitor\s*\(\s*\{[^{}]*\}\s*\)'
s,n=re.subn(pattern,'',s)
if not n or re.search(r'\bhl\.monitor\s*\(',s):
 raise SystemExit('Config de monitor não reconhecida: revise hyprland.lua antes de instalar.')
p.write_text('hl.monitor({output = "", mode = "preferred", position = "auto", scale = "1"})\n'+s)
PY
copy_item(){
 local src=$1 dest=$2 rel=$3
 mkdir -p "$(dirname "$dest")" "$(dirname "$backup/$rel")"
 if [[ -e "$dest" || -L "$dest" ]]; then mv -- "$dest" "$backup/$rel"; fi
 cp -a -- "$src" "$dest"
}
shopt -s nullglob dotglob
for src in "$stage/config/"*; do copy_item "$src" "$HOME/.config/${src##*/}" "config/${src##*/}"; done
for kind in themes icons color-schemes; do
 for src in "$root/local/share/$kind/"*; do copy_item "$src" "$HOME/.local/share/$kind/${src##*/}" "local/share/$kind/${src##*/}"; done
done
find "$HOME/.config/hypr" "$HOME/.config/waybar" "$HOME/.config/mako" -type f -name '*.sh' -exec chmod u+x {} +
if [[ -f "$root/shell/zshrc" ]]; then
 [[ -d ~/.oh-my-zsh ]] || git clone https://github.com/ohmyzsh/ohmyzsh.git ~/.oh-my-zsh
 copy_item "$root/shell/zshrc" "$HOME/.zshrc" shell/zshrc
 chsh -s /usr/bin/zsh
fi
mkdir -p ~/.cache/hyprlock-media
if [[ -f "$root/shell/placeholder.jpg" ]]; then cp "$root/shell/placeholder.jpg" ~/.cache/hyprlock-media/placeholder.jpg; elif [[ -f ~/.config/hypr/wallpapers/wallpaper1.jpg ]]; then cp ~/.config/hypr/wallpapers/wallpaper1.jpg ~/.cache/hyprlock-media/placeholder.jpg; fi
# Restore the customized Silent theme and its dedicated configuration.
mkdir -p "$backup/system"
if [[ -d "$root/system/silent" ]]; then
 sudo cp -a /usr/share/sddm/themes/silent "$backup/system/silent"
 sudo cp -a "$root/system/silent/." /usr/share/sddm/themes/silent/
 sudo chown -R root:root /usr/share/sddm/themes/silent
fi
sudo mkdir -p /etc/sddm.conf.d
if [[ -f /etc/sddm.conf.d/10-silent.conf ]]; then sudo cp -a /etc/sddm.conf.d/10-silent.conf "$backup/system/"; fi
if [[ -f "$root/system/10-silent.conf" ]]; then sudo install -m 644 "$root/system/10-silent.conf" /etc/sddm.conf.d/10-silent.conf; else
 sudo tee /etc/sddm.conf.d/10-silent.conf >/dev/null <<'CONF'
[General]
InputMethod=qtvirtualkeyboard
GreeterEnvironment=QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard
[Theme]
Current=silent
CONF
fi
sudo systemctl enable sddm.service
if command -v gsettings >/dev/null; then
 gsettings set org.gnome.desktop.interface color-scheme prefer-dark || true
 gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark || true
fi
fc-cache -f
printf '\nInstalação concluída. Backup: %s\n' "$backup"
printf 'Monitor: resolução e frequência preferidas, escala 1.\n'
printf 'Zen: importe CSS e Stylus manualmente; nenhum perfil privado foi copiado.\n'
printf 'IMPORTANTE: o sistema precisa de um REBOOT para aplicar tudo.\nSalve seus arquivos e execute: sudo reboot\n'
