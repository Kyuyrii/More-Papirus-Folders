#!/bin/bash

set -e

# Default values
ICONS_DIR="$HOME/.local/share/icons"
INSTALL_EXTRA=false
INSTALL_CAT=false
LIST_COLORS=false
SNAP_MODE=false
TAR_MODE=""      # "each", "palette", or "all"
CREATED_THEMES=()
CAT_PALETTES=()
SPECIFIC_COLORS=()
TEMP_DIR=""

# Supported Papirus extra colors
EXTRA_COLORS=(
    "adwaita" "black" "bluegrey" "breeze" "brown" "carmine" "cyan"
    "darkcyan" "deeporange" "green" "grey" "indigo" "magenta"
    "nordic" "orange" "palebrown" "paleorange" "pink" "red" "teal"
    "violet" "white" "yaru" "yellow"
)

# Clean up temporary files on exit
cleanup() {
    if [ -n "$TEMP_DIR" ] && [ -d "$TEMP_DIR" ]; then
        rm -rf "$TEMP_DIR"
    fi
}
trap cleanup EXIT

usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  --extra                              Install all Papirus extra color variations (Adwaita, Breeze, Yaru, etc.)"
    echo "  --catppuccin [palettes]              Install Catppuccin variations (latte, frappe, macchiato, mocha)"
    echo "                                       If no palette is specified, all palettes will be installed."
    echo "  --color <colors...>                  Install specific folder color(s) (e.g., yaru, nordic, cat-frappe-blue)"
    echo "  --all                                Install both Papirus Extra and all Catppuccin palettes"
    echo "  --snap                               Build for Snap packaging into \$CRAFT_PART_INSTALL/share/icons"
    echo "  --tar                                Package each variation (Base + Dark + Light) into its own .tar.gz"
    echo "  --tar-catppuccin-palette [palettes]  Package each Catppuccin palette into its own .tar.gz"
    echo "  --tar-all                            Package all generated variations into a single .tar.gz"
    echo "  --path <directory>                   Target icons directory (default: $HOME/.local/share/icons)"
    echo "  -l, --list                           List all available folder colors and exit"
    echo "  -h, --help                           Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 --all --path ~/.local/share/icons"
    echo "  $0 --catppuccin frappe mocha"
    echo "  $0 --color yaru nordic cat-mocha-lavender"
    echo "  $0 --tar-catppuccin-palette latte frappe"
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --path)
            ICONS_DIR="${2%/}" # Remove trailing slash if present
            shift 2
            ;;
        --extra)
            INSTALL_EXTRA=true
            shift
            ;;
        --catppuccin)
            INSTALL_CAT=true
            shift
            while [[ $# -gt 0 ]] && [[ "$1" =~ ^(latte|frappe|macchiato|mocha)$ ]]; do
                CAT_PALETTES+=("${1^}") # Capitalize (e.g., frappe -> Frappe)
                shift
            done
            ;;
        --color|-c)
            shift
            if [[ $# -eq 0 ]] || [[ "$1" == -* ]]; then
                echo "Error: --color requires at least one color name."
                usage
                exit 1
            fi
            while [[ $# -gt 0 ]] && [[ "$1" != -* ]]; do
                SPECIFIC_COLORS+=("${1,,}") # Convert to lowercase
                shift
            done
            ;;
        --all)
            INSTALL_EXTRA=true
            INSTALL_CAT=true
            shift
            ;;
        --snap)
            SNAP_MODE=true
            ICONS_DIR="${CRAFT_PART_INSTALL:?Error: CRAFT_PART_INSTALL is not set}/share/icons"
            shift
            ;;
        --tar|--tar-catppuccin-palette|--tar-all)
            if [ "$1" = "--tar" ]; then
                TAR_MODE="each"
                shift
            elif [ "$1" = "--tar-catppuccin-palette" ]; then
                TAR_MODE="palette"
                shift
                while [[ $# -gt 0 ]] && [[ "$1" =~ ^(latte|frappe|macchiato|mocha)$ ]]; do
                    INSTALL_CAT=true
                    CAT_PALETTES+=("${1^}")
                    shift
                done
            else
                TAR_MODE="all"
                shift
            fi
            ;;
        -l|--list)
            LIST_COLORS=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1"
            usage
            exit 1
            ;;
    esac
done

# Default to Catppuccin when --tar-catppuccin-palette is used without specifying a theme flag
if [ "$TAR_MODE" = "palette" ] && [ "$INSTALL_EXTRA" = false ] && [ "$INSTALL_CAT" = false ] && [ ${#SPECIFIC_COLORS[@]} -eq 0 ]; then
    INSTALL_CAT=true
fi

# Configure temporary build directory and archive output directory when TAR_MODE is active
if [ -n "$TAR_MODE" ]; then
    TAR_OUT_DIR="$(pwd)/archives"
    TEMP_DIR=$(mktemp -d)
    ICONS_DIR="$TEMP_DIR/icons"
fi

# Show help if no action option was selected
if [ "$INSTALL_EXTRA" = false ] && [ "$INSTALL_CAT" = false ] && [ ${#SPECIFIC_COLORS[@]} -eq 0 ] && [ "$LIST_COLORS" = false ]; then
    usage
    exit 1
fi

# Use all Catppuccin palettes if none were specified
if [ "$INSTALL_CAT" = true ] && [ ${#CAT_PALETTES[@]} -eq 0 ]; then
    CAT_PALETTES=("Latte" "Frappe" "Macchiato" "Mocha")
fi

# Determine if sudo is needed
if [[ "$ICONS_DIR" == /usr/share/icons* ]] && [[ $EUID -ne 0 ]]; then
    SUDO="sudo"
else
    SUDO=""
fi

# Check if base Papirus exists; reuse local installation if found, otherwise download it
if [ "$LIST_COLORS" = false ] && [ ! -d "$ICONS_DIR/Papirus" ]; then
    EXISTING_PAPIRUS_DIR=""
    for candidate_dir in "$HOME/.local/share/icons" "/usr/share/icons"; do
        if [ -d "$candidate_dir/Papirus" ]; then
            EXISTING_PAPIRUS_DIR="$candidate_dir"
            break
        fi
    done

    if [ -n "$EXISTING_PAPIRUS_DIR" ]; then
        echo "Copying existing 'Papirus' from $EXISTING_PAPIRUS_DIR..."
        $SUDO mkdir -p "$ICONS_DIR"
        for variant in "Papirus" "Papirus-Dark" "Papirus-Light"; do
            [ -d "$EXISTING_PAPIRUS_DIR/$variant" ] && $SUDO cp -a "$EXISTING_PAPIRUS_DIR/$variant" "$ICONS_DIR/"
        done
    else
        echo "Base 'Papirus' icon theme not found."
        echo "Downloading and installing Papirus icon theme..."
        $SUDO mkdir -p "$ICONS_DIR"
        wget -qO- "https://git.io/papirus-icon-theme-install" | env DESTDIR="$ICONS_DIR" sh
    fi
fi


# Check or download required dependencies
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CAT_SRC_DIR="$SCRIPT_DIR/src"

ensure_dependencies() {
    local needs_cat=false
    [ "$INSTALL_CAT" = true ] && needs_cat=true
    for c in "${SPECIFIC_COLORS[@]}"; do
        [[ "$c" == cat-* ]] && needs_cat=true
    done

    if [ "$needs_cat" = true ] && [ ! -d "$CAT_SRC_DIR" ]; then
        [ -z "$TEMP_DIR" ] && TEMP_DIR=$(mktemp -d)
        echo "Downloading Catppuccin base SVG icons..."
        git clone --depth 1 -q "https://github.com/catppuccin/papirus-folders.git" "$TEMP_DIR/catppuccin-repo"
        CAT_SRC_DIR="$TEMP_DIR/catppuccin-repo/src"
    fi

}

# Dynamically generate index.theme from installed Papirus
generate_index_theme() {
    local target_dir="$1"
    local theme_name="$2"
    local variant="$3" # "", "-Dark", or "-Light"

    local papirus_ref="Papirus${variant}"
    local source_index="$ICONS_DIR/$papirus_ref/index.theme"

    # Fallback to standard Papirus if Papirus-Dark or Papirus-Light is missing
    if [ ! -f "$source_index" ]; then
        source_index="$ICONS_DIR/Papirus/index.theme"
        papirus_ref="Papirus"
    fi

    $SUDO mkdir -p "$target_dir"

    sed -e "s/^Name=.*/Name=${theme_name}/" \
        -e "s/^Comment=.*/Comment=${theme_name} icon theme/" \
        -e "s/^Inherits=/Inherits=${papirus_ref},/" \
        "$source_index" | $SUDO tee "$target_dir/index.theme" > /dev/null
}

# Create -Dark and -Light versions linked to the newly created base theme
create_dark_light_version() {
    local base_theme="$1"
    local suffix="$2" # "-Dark" or "-Light"
    local base_path="$ICONS_DIR/$base_theme"
    local suffix_theme="${base_theme}${suffix}"
    local suffix_path="$ICONS_DIR/$suffix_theme"

    local papirus_base="Papirus${suffix}"
    [ ! -d "$ICONS_DIR/$papirus_base" ] && papirus_base="Papirus"

    generate_index_theme "$suffix_path" "$suffix_theme" "$suffix"

    for item in "$base_path"/*; do
        [ ! -e "$item" ] && continue
        local item_name=$(basename "$item")
        [ "$item_name" = "index.theme" ] && continue

        if [[ "$item_name" =~ ^(22x22|24x24|32x32|48x48|64x64)$ ]] && [ -d "$item/places" ]; then
            $SUDO mkdir -p "$suffix_path/$item_name"
            $SUDO ln -sfn "../../$base_theme/$item_name/places" "$suffix_path/$item_name/places"

            for subdir in "$ICONS_DIR/$papirus_base/$item_name"/*/; do
                [ ! -d "$subdir" ] && continue
                local subname=$(basename "$subdir")
                if [ "$subname" != "places" ]; then
                    $SUDO ln -sfn "../../$papirus_base/$item_name/$subname" "$suffix_path/$item_name/$subname"
                fi
            done

        elif [ "$item_name" = "96x96" ] || [ "$item_name" = "128x128" ]; then
            local ref_size="48x48"
            [ "$item_name" = "128x128" ] && ref_size="64x64"

            $SUDO mkdir -p "$suffix_path/$item_name"
            $SUDO ln -sfn "../../$base_theme/$ref_size/places" "$suffix_path/$item_name/places"

            if [ -d "$ICONS_DIR/$papirus_base/$item_name" ]; then
                for subdir in "$ICONS_DIR/$papirus_base/$item_name"/*/; do
                    [ ! -d "$subdir" ] && continue
                    local subname=$(basename "$subdir")
                    if [ "$subname" != "places" ]; then
                        $SUDO ln -sfn "../../$papirus_base/$item_name/$subname" "$suffix_path/$item_name/$subname"
                    fi
                done
            fi

        elif [ -L "$item" ]; then
            local link_target=$(readlink "$item")
            local target_name=$(basename "$link_target")
            if [ -e "$ICONS_DIR/$papirus_base/$target_name" ]; then
                $SUDO ln -sfn "../$papirus_base/$target_name" "$suffix_path/$item_name"
            elif [ -e "$ICONS_DIR/$papirus_base/$item_name" ]; then
                $SUDO ln -sfn "../$papirus_base/$item_name" "$suffix_path/$item_name"
            fi

        elif [ -d "$item" ]; then
            if [ -d "$ICONS_DIR/$papirus_base/$item_name" ]; then
                $SUDO ln -sfn "../$papirus_base/$item_name" "$suffix_path/$item_name"
            elif [ -d "$ICONS_DIR/Papirus/$item_name" ]; then
                $SUDO ln -sfn "../Papirus/$item_name" "$suffix_path/$item_name"
            fi
        fi
    done

    # Create @2x links
    if [ -d "$ICONS_DIR/$papirus_base" ]; then
        for size_dir in "$ICONS_DIR/$papirus_base"/*@2x; do
            [ ! -d "$size_dir" ] && continue
            local size_name=$(basename "$size_dir")
            if [ ! -e "$suffix_path/$size_name" ]; then
                $SUDO ln -sfn "../$papirus_base/$size_name" "$suffix_path/$size_name"
            fi
        done
    fi
}

# Build a complete icon theme (Base + Dark + Light + Apply Color)
build_theme() {
    local theme="$1"         # e.g., Papirus-Adwaita or Cat-Frappe-Blue
    local color_arg="$2"     # e.g., adwaita or cat-frappe-blue
    local is_catppuccin="$3" # true or false
    local theme_path="$ICONS_DIR/$theme"

    echo "Setting up: $theme..."

    # Clean up previous installation if present
    [ -d "$theme_path" ] && $SUDO rm -rf "$theme_path" "${theme_path}-Dark" "${theme_path}-Light"

    generate_index_theme "$theme_path" "$theme" ""

    # Copy places/ for main icon sizes
    for size in 22x22 24x24 32x32 48x48 64x64; do
        local size_path="$theme_path/$size"
        if [ -d "$ICONS_DIR/Papirus/$size/places" ]; then
            $SUDO mkdir -p "$size_path"
            $SUDO cp -r "$ICONS_DIR/Papirus/$size/places" "$size_path/"

            # Copy Catppuccin custom SVGs from src/ if applicable
            if [ "$is_catppuccin" = true ] && [ -d "$CAT_SRC_DIR/$size/places" ]; then
                find "$CAT_SRC_DIR/$size/places" -name "*${color_arg#cat-}*" -type f -exec $SUDO cp {} "$size_path/places/" \;
            fi

            for subdir in "$ICONS_DIR/Papirus/$size"/*/; do
                [ ! -d "$subdir" ] && continue
                local subname=$(basename "$subdir")
                [ "$subname" != "places" ] && $SUDO ln -sfn "../../Papirus/$size/$subname" "$size_path/$subname"
            done

            $SUDO ln -sfn "$size" "$theme_path/${size}@2x"
        fi
    done

    # Create 96x96 and 128x128 directories
    for size in 96x96 128x128; do
        local ref_size="48x48"
        [ "$size" = "128x128" ] && ref_size="64x64"
        if [ -d "$ICONS_DIR/Papirus/$size" ]; then
            $SUDO mkdir -p "$theme_path/$size"
            $SUDO ln -sfn "../$ref_size/places" "$theme_path/$size/places"
            for subdir in "$ICONS_DIR/Papirus/$size"/*/; do
                [ ! -d "$subdir" ] && continue
                local subname=$(basename "$subdir")
                [ "$subname" != "places" ] && $SUDO ln -sfn "../../Papirus/$size/$subname" "$theme_path/$size/$subname"
            done
        fi
    done

    # Link remaining directories (16x16, symbolic, etc.)
    for item in "$ICONS_DIR/Papirus"/*; do
        [ ! -d "$item" ] && continue
        local item_name=$(basename "$item")
        [[ "$item_name" =~ ^(22x22|24x24|32x32|48x48|64x64|96x96|128x128)(@2x)?$ ]] && continue

        $SUDO ln -sfn "../Papirus/$item_name" "$theme_path/$item_name"
        if [[ "$item_name" =~ ^[0-9]+x[0-9]+$ ]] && [ -d "$ICONS_DIR/Papirus/${item_name}@2x" ]; then
            $SUDO ln -sfn "../Papirus/${item_name}@2x" "$theme_path/${item_name}@2x"
        fi
    done

    # Create -Dark and -Light variants
    create_dark_light_version "$theme" "-Dark"
    create_dark_light_version "$theme" "-Light"

    CREATED_THEMES+=("$theme")

    # Apply folder colors directly via symlinks in places/ and clean up unused color SVGs
    for size in 22x22 24x24 32x32 48x48 64x64; do
        local places_dir="$theme_path/$size/places"
        [ -d "$places_dir" ] || continue

        # Link active color SVGs (including internal color symlinks like folder-yaru-public.svg)
        for prefix in "folder-$color_arg" "user-$color_arg"; do
            for file_path in "$places_dir/$prefix"{-*,}.svg; do
                [ -e "$file_path" ] || continue
                local file_name="${file_path##*/}"
                local symlink_path="${file_path/-$color_arg/}"
                [ "$file_path" = "$symlink_path" ] && continue
                $SUDO ln -sf "$file_name" "$symlink_path"
            done
        done

        # Detect all color names present in this places/ folder (e.g., blue, adwaita, red, yaru, cat-*)
        local folder_colors=()
        for ref_file in "$places_dir/folder-"*"-documents.svg"; do
            [ -e "$ref_file" ] || continue
            local c_name="${ref_file##*/folder-}"
            c_name="${c_name%-documents.svg}"
            [ "$c_name" != "$color_arg" ] && folder_colors+=("$c_name")
        done

        # Remove symlinks belonging to other colors
        local symlinks_to_remove=()
        for other_color in "${folder_colors[@]}"; do
            for link in "$places_dir/folder-${other_color}"{-*,}.svg "$places_dir/user-${other_color}"{-*,}.svg; do
                [ -L "$link" ] && symlinks_to_remove+=("$link")
            done
        done
        if [ ${#symlinks_to_remove[@]} -gt 0 ]; then
            $SUDO rm -f "${symlinks_to_remove[@]}"
        fi

        # Map remaining local symlink targets in memory (e.g., folder-root.svg -> folder-red.svg)
        declare -A protected_targets=()
        while IFS= read -r target; do
            [ -n "$target" ] && protected_targets["${target##*/}"]=1
        done < <(find "$places_dir" -maxdepth 1 -type l -printf "%l\n")

        # Remove unused color SVG files unless referenced by a local symlink (preserving neutral icons like user-trash-full.svg)
        local files_to_remove=()
        for other_color in "${folder_colors[@]}"; do
            for candidate in "$places_dir/folder-${other_color}"{-*,}.svg "$places_dir/user-${other_color}"{-*,}.svg; do
                [ -f "$candidate" ] || continue
                [ -L "$candidate" ] && continue
                local cand_name="${candidate##*/}"
                if [ -z "${protected_targets[$cand_name]+x}" ]; then
                    files_to_remove+=("$candidate")
                fi
            done
        done

        if [ ${#files_to_remove[@]} -gt 0 ]; then
            $SUDO rm -f "${files_to_remove[@]}"
        fi
        unset protected_targets
    done

    # Update icon cache if available
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        $SUDO gtk-update-icon-cache -f -t "$theme_path" >/dev/null 2>&1 || true
        $SUDO gtk-update-icon-cache -f -t "${theme_path}-Dark" >/dev/null 2>&1 || true
        $SUDO gtk-update-icon-cache -f -t "${theme_path}-Light" >/dev/null 2>&1 || true
    fi
    rm -f "$HOME/.cache/icon-cache.kcache" 2>/dev/null || true
}

# --- MAIN EXECUTION ---
ensure_dependencies

if [ "$LIST_COLORS" = true ]; then
    echo "=== Papirus Extra Colors ==="
    for color in "${EXTRA_COLORS[@]}"; do
        echo "  $color"
    done

    echo ""
    echo "=== Catppuccin Colors ==="
    CAT_ACCENTS=("rosewater" "flamingo" "pink" "mauve" "red" "maroon" "peach" "yellow" "green" "teal" "sky" "sapphire" "blue" "lavender")
    for palette in latte frappe macchiato mocha; do
        for accent in "${CAT_ACCENTS[@]}"; do
            echo "  cat-${palette}-${accent}"
        done
    done
    exit 0
fi

if [ "$INSTALL_EXTRA" = true ]; then
    echo "=== Installing Papirus Extra Folders ==="
    for color in "${EXTRA_COLORS[@]}"; do
        formatted_name="${color^}"
        build_theme "Papirus-${formatted_name}" "$color" false
    done
fi

if [ "$INSTALL_CAT" = true ]; then
    echo "=== Installing Catppuccin Full Folders (${CAT_PALETTES[*]}) ==="
    CAT_ACCENTS=("Rosewater" "Flamingo" "Pink" "Mauve" "Red" "Maroon" "Peach" "Yellow" "Green" "Teal" "Sky" "Sapphire" "Blue" "Lavender")
    for palette in "${CAT_PALETTES[@]}"; do
        for accent in "${CAT_ACCENTS[@]}"; do
            theme_name="Cat-${palette}-${accent}"
            color_arg="cat-${palette,,}-${accent,,}"
            build_theme "$theme_name" "$color_arg" true
        done
    done
fi

if [ ${#SPECIFIC_COLORS[@]} -gt 0 ]; then
    echo "=== Installing Specific Folder Colors ==="
    for color in "${SPECIFIC_COLORS[@]}"; do
        if [[ "$color" == cat-* ]]; then
            # Format: cat-frappe-blue -> Cat-Frappe-Blue
            formatted_name=$(echo "$color" | sed -E 's/(^|-)([a-z])/\1\u\2/g')
            build_theme "$formatted_name" "$color" true
        else
            # Check if color is in EXTRA_COLORS
            if [[ " ${EXTRA_COLORS[*]} " == *" $color "* ]]; then
                formatted_name="${color^}"
                build_theme "Papirus-${formatted_name}" "$color" false
            else
                echo "Warning: Color '$color' is not supported by Papirus. Skipping..."
            fi
        fi
    done
fi

if [ -n "$TAR_MODE" ] && [ ${#CREATED_THEMES[@]} -gt 0 ]; then
    mkdir -p "$TAR_OUT_DIR"
    echo "=== Packaging themes into .tar.gz ==="

    if [ "$TAR_MODE" = "each" ]; then
        for theme in "${CREATED_THEMES[@]}"; do
            echo "Creating ${theme}.tar.gz..."
            tar -czf "$TAR_OUT_DIR/${theme}.tar.gz" -C "$ICONS_DIR" "$theme" "${theme}-Dark" "${theme}-Light"
        done
    elif [ "$TAR_MODE" = "palette" ]; then
        for palette in "${CAT_PALETTES[@]}"; do
            PALETTE_FOLDERS=()
            for theme in "${CREATED_THEMES[@]}"; do
                if [[ "$theme" == Cat-${palette}-* ]]; then
                    PALETTE_FOLDERS+=("$theme" "${theme}-Dark" "${theme}-Light")
                fi
            done
            if [ ${#PALETTE_FOLDERS[@]} -gt 0 ]; then
                echo "Creating Papirus-Catppuccin-${palette}.tar.gz..."
                tar -czf "$TAR_OUT_DIR/Papirus-Catppuccin-${palette}.tar.gz" -C "$ICONS_DIR" "${PALETTE_FOLDERS[@]}"
            fi
        done
    elif [ "$TAR_MODE" = "all" ]; then
        if [ "$INSTALL_EXTRA" = true ] && [ "$INSTALL_CAT" = true ]; then
            TAR_FILENAME="Papirus-All-Folders.tar.gz"
        elif [ "$INSTALL_EXTRA" = true ]; then
            TAR_FILENAME="Papirus-Extra-Folders.tar.gz"
        elif [ "$INSTALL_CAT" = true ]; then
            TAR_FILENAME="Papirus-Catppuccin-Folders.tar.gz"
        else
            TAR_FILENAME="Papirus-Custom-Folders.tar.gz"
        fi

        echo "Creating ${TAR_FILENAME}..."
        ALL_FOLDERS=()
        for theme in "${CREATED_THEMES[@]}"; do
            ALL_FOLDERS+=("$theme" "${theme}-Dark" "${theme}-Light")
        done
        tar -czf "$TAR_OUT_DIR/${TAR_FILENAME}" -C "$ICONS_DIR" "${ALL_FOLDERS[@]}"
    fi

    echo "Done! Archives saved in $TAR_OUT_DIR"
else
    echo "Done! Themes successfully installed in $ICONS_DIR"
fi
