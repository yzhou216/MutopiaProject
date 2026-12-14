#!/usr/bin/env bash
# Usage: engrave-book.sh SOURCE OUTDIR LOG
#
# Engraves SOURCE, a LilyPond file under collections/ that brings the pieces
# of a collection together, and writes its PDFs into OUTDIR, replacing what
# was there:
#
#   NAME-a4.pdf, NAME-let.pdf   A4 and US letter, as for a piece
#   NAME.pdf                    paper size that SOURCE sets itself
#
# NAME is the name of SOURCE without .ly.  A file that declares a LilyPond
# version of an older series is converted with convert-ly in a scratch copy
# of its directory first, and the published source stays as it is in the
# repository.  The messages of LilyPond go to LOG.  The script fails when
# LilyPond does, since the description of the collection links to the PDFs.

set -o errexit -o nounset -o pipefail

if (($# != 3)); then
  printf 'Usage: engrave-book.sh SOURCE OUTDIR LOG\n' >&2
  exit 2
fi
source=$1
outdir=$2
log=$3
base=${source##*/}
name=${base%.ly}

series_of() {
  [[ $1 =~ ^[0-9]+\.[0-9]+ ]] && printf '%s\n' "${BASH_REMATCH[0]}"
}

series=$(series_of "${LILYPOND_VERSION:?is not set; run the script from make}")
version=$(sed --quiet --regexp-extended '/^[[:space:]]*\\version[[:space:]]*"[0-9.]+"/{s/.*"([0-9.]+)".*/\1/p;q}' "$source")

fail() {
  printf 'FAILED %s, see %s\n' "$source" "$log" >&2
  exit 1
}

work=$(mktemp --directory)
trap 'rm --recursive --force -- "$work"' EXIT
mkdir --parents -- "$work/out" "$(dirname -- "$log")"
cp --recursive -- "$(dirname -- "$source")" "$work/src"
: >"$log"

converted=false
if [[ -z $version ]]; then
  printf 'no \\version statement\n' >>"$log"
  fail
elif [[ $(series_of "$version") != "$series" ]]; then
  converted=true
  convert-ly --loglevel=WARN --edit "$work/src/$base" </dev/null 2>>"$log" || fail
fi

# A file that sets its paper size at the top level, such as the medley of
# hymnproject on 11x17 paper, gives one PDF in that size
if grep --quiet --extended-regexp '^[[:space:]]*#\(set-default-paper-size' "$work/src/$base"; then
  papers=(own)
else
  papers=(a4 letter)
fi

for paper in "${papers[@]}"; do
  case $paper in
  own) opts=() output=$name ;;
  a4) opts=(-dpaper-size=a4) output=$name-a4 ;;
  letter) opts=(-dpaper-size=letter) output=$name-let ;;
  esac
  (cd -- "$work/src" &&
    lilypond --loglevel=WARNING -dno-point-and-click "${opts[@]}" \
      --output="$work/out/$output" "$base" </dev/null) 2>>"$log" || fail
  [[ -f $work/out/$output.pdf ]] || {
    printf 'LilyPond wrote no %s.pdf\n' "$output" >>"$log"
    fail
  }
  mkdir --parents -- "$work/pdf"
  mv -- "$work/out/$output.pdf" "$work/pdf/"
done

mkdir --parents -- "$(dirname -- "$outdir")"
rm --recursive --force -- "$outdir"
mv -- "$work/pdf" "$outdir"
printf 'engraved %s%s\n' "$source" "$([[ $converted == true ]] && printf ' (converted from %s)' "$version")"
