#!/usr/bin/env bash
#
# Prints the CI matrix as GitHub Actions outputs: every Laravel version that
# still gets security fixes, on every released PHP version it supports.

set -euo pipefail

fetch() {
    curl -fsSL --retry 5 --retry-all-errors "https://endoflife.date/api/v1/products/$1/"
}

laravel=$(fetch laravel)
php=$(fetch php)

matrix=$(jq -nc --argjson laravel "$laravel" --argjson php "$php" '
    def version: split(".") | map(tonumber);
    (now | strftime("%Y-%m-%d")) as $today
    | [
        $laravel.result.releases[]
        | select(.isEol == false and .releaseDate <= $today)
        | (.name | tonumber) as $major
        | (.custom.supportedPhpVersions | split(" - ") | map(version)) as $range
        | $php.result.releases[]
        | select(.releaseDate <= $today)
        | select((.name | version) >= $range[0] and (.name | version) <= $range[-1])
        # Testbench majors trail Laravel majors by two.
        | {laravel: $major, php: .name, testbench: ($major - 2)}
    ]
    | if length == 0 then error("No supported Laravel versions found") else . end
')

echo "matrix=$matrix"
echo "php=$(jq -r 'max_by(.php | split(".") | map(tonumber)).php' <<< "$matrix")"
