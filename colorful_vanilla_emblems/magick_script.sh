SRC=$1
echo "Folder set to" $SRC
DEST="./flags"

# THIS SCRIPT REQUIRES IMAGE MAGICK INSTALLED
# USAGE: magick_script.sh stellaris_flag_folder

# WHAT IT DOES:
# 1. COPIES BASE GAME EMBLEMS AS png TO LOCAL FLAGS SUBFOLDER INCLUDING usage.txt FILE
# 2. COLORIZES THE EMBLEMS AND PUTS EACH COLOR IN A SEPARATE FOLDER
# 3. GENERATES LOCALISATION FILES

# DEFINE IMAGE MAGICK COLORS
colors=("aqua" "black" "blue" "chocolate4" "green" "peru" "pink" "purple" "red" "white" "yellow")

if [[ ! -d "$SRC" ]]; then
    echo "Error: '$SRC' does not exist"
    echo "Usage: magick_script.sh stellaris_flag_folder"
    exit 1
fi

languages=("braz_por" "english" "french" "german" "polish" "russian" "spanish" "simp_chinese" "japanese" "korean")

# CREATE LOCALISATION FILES AND FOLDER
mkdir -p "./localisation"

for language in "${languages[@]}"; do
    LOCALISATION_FILE="./localisation/colorful_vanilla_emblems_l_${language}.yml"
    touch $LOCALISATION_FILE
    # CLEAR LOCALISATION FILE
    truncate -s 0 $LOCALISATION_FILE
    # SET TO UTF-BOM
    printf '\xEF\xBB\xBF' >> "${LOCALISATION_FILE}"
    
    echo "l_${language}:" >> "${LOCALISATION_FILE}"
done

# COPY BASE GAME EMBLEMS AND CONVERT THEM TO PNG
for dir in "$SRC"/*/; do
    usage_file="${dir}usage.txt"
    dir_name=$(basename "${dir}")

    # SKIP EMBLEMS THAT THE PLAYER CAN'T USE
    if [[ -f "$usage_file" ]]; then
        if grep -Eq 'show_in_designer\s*=\s*no' "$usage_file"; then
            echo "Skipping $dir_name"
            continue
        fi
    fi

    # SKIP BACKGROUNDS
    if [[ "${dir_name}" == "backgrounds" ]]; then
        echo "Skipping $dir_name"
        continue
    fi

    mkdir -p "${DEST}/${dir_name}"
    mkdir -p "${DEST}/${dir_name}/small"
    mkdir -p "${DEST}/${dir_name}/map"
    
    if [[ -f "$usage_file" ]]; then
        cp "$usage_file" "${DEST}/${dir_name}/"
    fi
    cp "${dir}map/"*.dds "${DEST}/${dir_name}/map/"
    for file in "${dir}"*.dds; do
        [ -e "$file" ] || continue
        base=$(basename "$file" .dds)
        magick "$file" "${DEST}/${dir_name}/${base}.png"
    done
    for file in "${dir}small/"*.dds; do
        [ -e "$file" ] || continue
        base=$(basename "$file" .dds)
        magick "$file" "${DEST}/${dir_name}/small/${base}.png"
    done
    
    echo "Done copying [${dir_name}]!"
    
    # YOU CAN STOP AFTER THE FIRST FOLDER (AQUATIC) FOR TESTING (UNCOMMENT BREAK)
    #break
done

# A SIMPLE FUNCTION TO FORMAT COLOR NAMES IN LOCALISATION FILES
format_color() {
    local s="${1//[0-9]/}"
    echo "$(tr '[:lower:]' '[:upper:]' <<< "${s:0:1}")${s:1}"
}

# COLOR THE EMBLEMS - MAIN LOOP
for dir in "$DEST"/*/; do
    if [[ "${dir}" == *colored* ]]; then
        continue
    fi
    dir_name=$(basename "${dir}")
    for color in "${colors[@]}"; do
        mkdir -p "${DEST}/${dir_name}_colored_${color}/small"
        mkdir -p "${DEST}/${dir_name}_colored_${color}/map"
    done

    # MAIN FOLDER
    for file in "${dir}"*.png; do
        # SKIP MODIFIED FOLDERS
        if [[ "${file}" == *colored* ]]; then
            continue
        fi

        base=$(basename "${file}" .png)
        
        # DESATURATE BASE & BOOST CONTRAST
        magick "${file}" -level 20%,90% -modulate 100,0,120 "${file}"
        
        # REMOVE SHADOW FROM BASE
        magick "${file}" \( +clone -alpha extract -threshold 75% -blur 0x1 -level 5x100% \) -alpha off -compose copy_opacity -composite "${file}"
        
        # MAKE COLORFUL EMBLEMS
        for color in "${colors[@]}"; do
            COLORED_FILE="${DEST}/${dir_name}_colored_${color}/${base}_colored_${color}.png"
            
            # A SLIGHT BLUR EFFECT
            magick "${file}" -channel RGB -blur 0x0.2 +channel "${COLORED_FILE}"
            
            # COLORIZE - USE TINT FOR A METALLIC FEEL AND COLORIZE FOR A PLASTIC FEEL
            magick "${file}" -fill ${color} -tint 50 -colorize 60 "${COLORED_FILE}"
            
            # ADD A FAINT GLOW FOR LOW LUMINOSITY COLOURS AND A SHADOW FOR HIGH LUMINOSITY COLOURS
            LUMINOSITY=$(magick xc:"${color}" -format "%[fx:0.2126*r + 0.7152*g + 0.0722*b]\n" info:)
            if (( $(bc -l <<< "$LUMINOSITY < 0.1") )); then
                magick "${COLORED_FILE}" -alpha on \( +clone -shadow 20x4+0+0 -alpha on -channel rgba -fill white -colorize 100 -repage 0x0 \) -gravity center -compose DstOver -composite "${COLORED_FILE}"
            else
                magick "${COLORED_FILE}" -alpha on \( +clone -shadow 50x4+0+0 -alpha on -channel rgba -fill black -colorize 100 -repage 0x0 \) -gravity center -compose DstOver -composite "${COLORED_FILE}"
            fi
            
            # CAST BACK TO DDS
            magick "${COLORED_FILE}" -define dds:compression=dxt5 -define dds:cluster-fit=true -define dds:weight-by-alpha=true "${DEST}/${dir_name}_colored_${color}/${base}_colored_${color}.dds"

            # CREATE A 24x24 IMAGE FOR THE small FOLDER AND REMOVE THE png FILE
            magick "${COLORED_FILE}" -define dds:compression=dxt5 -define dds:cluster-fit=true -define dds:weight-by-alpha=true -resize 24x24! "${DEST}/${dir_name}_colored_${color}/small/${base}_colored_${color}.dds" && rm "${COLORED_FILE}"
        done
    done

    # "MAP" FOLDER - JUST COPY VANILLA FILES
    for color in "${colors[@]}"; do
        for file in "${dir}map/"*.dds; do
            base=$(basename "${file}" .dds)
            cp "${file}" "${DEST}/${dir_name}_colored_${color}/map/${base}_colored_${color}.dds"
        done
    done

    # COPY usage.txt
    if [[ -f "${dir}usage.txt" ]]; then
        cp "${dir}usage.txt" "${DEST}/${dir_name}_colored_${color}/"
    fi

    # ADD LOCALISATIONS
    for color in "${colors[@]}"; do
        for language in "${languages[@]}"; do
            LOCALISATION_FILE="./localisation/colorful_vanilla_emblems_l_${language}.yml"
            category_name="$(format_color ${dir_name}) $(format_color ${color})"

            # CUT CATEGORY NAME TO 15 CHARS MAX TO AVOID DISPLAY ERRORS
            echo " FLAG_CATEGORY_${dir_name}_colored_${color}:0 \"${category_name:0:15}\"" >> "${LOCALISATION_FILE}"
        done
    done

    # REMOVE BASE FOLDER
    rm -r "${dir}"

    echo "Done converting [${dir_name}]!"
done

