#!/bin/bash
set -euo pipefail

# ============================
# CONFIGURATION
# ============================
input_list="files_with_id.csv"
backup_dir="backup_csvs_$(date +%Y%m%d_%H%M%S)"
dry_run=false

# ============================
# ARGUMENT HANDLING
# ============================
if [[ "${1:-}" == "--dry-run" ]]; then
    dry_run=true
    echo "Running in DRY-RUN mode — no changes will be written."
else
    echo "Running in LIVE mode — files will be modified."
fi

# ============================
# BACKUP STEP
# ============================
if ! $dry_run; then
    echo "Creating backup at: $backup_dir"
    mkdir -p "$backup_dir"

    while read -r file; do
        if [[ -f "$file" ]]; then
            mkdir -p "$backup_dir/$(dirname "$file")"
            cp "$file" "$backup_dir/$file"
        fi
    done < "$input_list"

    echo "Backup complete."
else
    echo "Backup skipped in dry-run mode."
fi

# ============================
# DELIMITER DETECTION
# ============================
echo "Checking delimiters..."
declare -A delimiters
while read -r file; do
    if [[ -f "$file" ]]; then
        header=$(head -n 1 "$file")
        if [[ "$header" == *","* ]]; then
            delimiters[","]=$(( ${delimiters[","]:-0} + 1 ))
        elif [[ "$header" == *";"* ]]; then
            delimiters[";"]=$(( ${delimiters[";"]:-0} + 1 ))
        elif echo "$header" | grep -qP '\t'; then
            delimiters["TAB"]=$(( ${delimiters["TAB"]:-0} + 1 ))
        else
            delimiters["OTHER"]=$(( ${delimiters["OTHER"]:-0} + 1 ))
        fi
    fi
done < "$input_list"

echo "Delimiter summary:"
for d in "${!delimiters[@]}"; do
    echo "  $d : ${delimiters[$d]} files"
done

if (( ${#delimiters[@]} > 1 )); then
    echo "Multiple delimiters detected — please review before proceeding."
    exit 1
fi

if [[ ${delimiters[","]+_} ]]; then
    delim=","
elif [[ ${delimiters[";"]+_} ]]; then
    delim=";"
elif [[ ${delimiters["TAB"]+_} ]]; then
    delim=$'\t'
else
    echo "Unknown delimiter. Cannot proceed."
    exit 1
fi

echo "Using delimiter: '${delim//\\t/TAB}'"

# ============================
# HEADER TRANSFORMATION
# ============================
echo "Processing CSV headers..."

while read -r file; do
    [[ ! -f "$file" ]] && continue

    header=$(head -n 1 "$file")
    new_header=$(echo "$header" | awk -v FS="$delim" -v OFS="$delim" '{
        for (i=1; i<=NF; i++) {
            if (tolower($i) == "id") $i = "_id"
        }
        print
    }')

    if [[ "$header" != "$new_header" ]]; then
        if $dry_run; then
            echo "$file"
            echo "   OLD: $header"
            echo "   NEW: $new_header"
            echo
        else
            tmpfile=$(mktemp)
            {
                echo "$new_header"
                tail -n +2 "$file"
            } > "$tmpfile"
            mv "$tmpfile" "$file"
        fi
    fi
done < "$input_list"

if $dry_run; then
    echo "Dry-run complete — no files were changed."
else
    echo "Transformation complete. Backups are stored in: $backup_dir"
fi
