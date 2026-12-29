<h3 align="center">
	<img width="200" height="200" src="https://github.com/user-attachments/assets/e8cca4c4-19a2-4fc6-b5d8-7cf30931682f" /><br/>
	More Papirus Folders
</h3>

## What is More Papirus Folders?
This is a script to generate extra folders for the color variations of the folder icons in the Papirus icon theme, making it easier to switch between variations and distribute them.

## Usage
```
Options:
  --extra                              Install all Papirus extra color variations (Adwaita, Breeze, Yaru, etc.)
  --catppuccin [palettes]              Install Catppuccin variations (latte, frappe, macchiato, mocha)
                                       If no palette is specified, all palettes will be installed.
  --color <colors...>                  Install specific folder color(s) (e.g., yaru, nordic, cat-frappe-blue)
  --all                                Install both Papirus Extra and all Catppuccin palettes
  --snap                               Build for Snap packaging into $CRAFT_PART_INSTALL/share/icons
  --tar                                Package each variation (Base + Dark + Light) into its own .tar.gz
  --tar-catppuccin-palette [palettes]  Package each Catppuccin palette into its own .tar.gz
  --tar-all                            Package all generated variations into a single .tar.gz
  --path <directory>                   Target icons directory (default: $HOME/.local/share/icons)
  -l, --list                           List all available folder colors and exit
  -h, --help                           Show this help message

Examples:
  ./more-papirus-folders.sh --all --path ~/.local/share/icons
  ./more-papirus-folders.sh --catppuccin frappe mocha
  ./more-papirus-folders.sh --color yaru nordic cat-mocha-lavender
  ./more-papirus-folders.sh --tar-catppuccin-palette latte frappe
```

## To ensure Papirus is recognized in Snap apps when using variations of Papirus' own folder icons, install:
```
sudo snap install icon-theme-papirus && sudo snap install papirus-extra-folders
```

## To ensure Papirus is recognized in Snap apps when using variations of Catppuccin's folder icons, install:
```
sudo snap install icon-theme-papirus && sudo snap install icon-theme-cat
```
