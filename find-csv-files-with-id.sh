output="files_with_id.csv"
> "$output"  # clear or create output file

find datasets/ -type f -iname "*.csv" | while read -r file; do
    # read the first line (header) safely, lowercase it for uniform comparison
    header=$(head -n 1 "$file" | tr '[:upper:]' '[:lower:]')

    # check if 'id' exists as a standalone field (comma-separated)
    if echo "$header" | grep -qE '(^|,)\s*id\s*(,|$)'; then
        echo "$file" >> "$output"
    fi
done
