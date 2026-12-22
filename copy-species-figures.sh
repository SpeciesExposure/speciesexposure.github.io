#!/usr/bin/env sh
set -eu

source_dir="${SOURCE_DIR:-data/species_figs}"
target_dir="${TARGET_DIR:-_site/data/species_figs}"

if [ ! -d "$source_dir" ]; then
  exit 0
fi

if [ -L "$target_dir" ]; then
  rm "$target_dir"
fi

mkdir -p "$target_dir"

# Quarto copies data/species_figs into _site as a resource. A later hard-link
# sync must replace those copies (and any leftover dest files from a previous
# render). GNU cp -l fails with "File exists" unless -f is set; -u is not
# enough when the rebuilt source PNG is newer than the Quarto copy.
cp -alf "$source_dir/." "$target_dir/"
