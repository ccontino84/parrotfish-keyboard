#!/bin/sh
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# The language packages are on the dictionaries' releases, not on the
# keyboard's: the newest languages-N of data/dictionaries.json, and the
# chinese-N of data/chinese.json for the Chinese one.
#
#   ci/language-packages.sh links         their links, for the release text
#   ci/language-packages.sh attach DIR    uploads DIR's *.noarch.rpm, each
#                                         unless its release has that package
#
# Needs GITHUB_REPOSITORY (owner/name); attach also gh and its GH_TOKEN.
set -eu

usage() { echo "Usage: $0 links | attach DIR" >&2; exit 1; }
case ${1-} in
links) ;;
attach) [ $# -eq 2 ] || usage; dir=$(cd "$2" && pwd) ;;
*) usage ;;
esac

cd "$(dirname "$0")/.."
languages=$(python3 -I tools/data/languages-release.py tag data/dictionaries.json)
chinese=$(python3 -I tools/data/chinese-release.py tag data/chinese.json)

case $1 in
links)
    url=https://github.com/$GITHUB_REPOSITORY/releases/tag
    echo "Languages are downloaded in the keyboard's settings. As packages:" \
        "[$languages]($url/$languages), Chinese: [$chinese]($url/$chinese)."
    ;;
attach)
    for rpm in "$dir"/*.noarch.rpm; do
        [ -f "$rpm" ] || { echo "No language packages in $dir" >&2; exit 1; }
        file=${rpm##*/}
        package=${file%-*-*}
        case $package in
            *-languages-chinese) release=$chinese ;;
            *) release=$languages ;;
        esac
        assets=$(gh release view "$release" --repo "$GITHUB_REPOSITORY" --json assets --jq '.assets[].name')
        if printf '%s\n' "$assets" | grep -q "^$package-[0-9].*\.rpm\$"; then
            echo "$release has $package"
        else
            gh release upload "$release" "$rpm" --repo "$GITHUB_REPOSITORY"
            echo "$release: added $file"
        fi
    done
    ;;
esac
