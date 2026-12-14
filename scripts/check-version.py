"""Refuse publication when a GHCR version tag already exists; fail closed on API errors."""

import json
import os
import re
import sys
import urllib.error
import urllib.request


def main():
    owner = os.environ['GITHUB_REPOSITORY_OWNER']
    version = os.environ['IMAGE_VERSION']
    if not re.fullmatch(r'8\.5-trixie-r[1-9][0-9]*', version):
        raise ValueError('Version must follow 8.5-trixie-r1, r2, ...')
    page = 1
    while True:
        # This starter targets the IFRS organization, not a personal package namespace.
        url = f'https://api.github.com/orgs/{owner}/packages/container/php-fpm/versions?per_page=100&page={page}'
        request = urllib.request.Request(url, headers={
            'Authorization': 'Bearer ' + os.environ['GH_TOKEN'],
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2022-11-28',
        })
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                versions = json.load(response)
        except urllib.error.HTTPError as error:
            if error.code == 404 and page == 1:
                # First publication. If the package is private/inaccessible instead,
                # the same job token cannot push to it either.
                return
            raise ValueError('Cannot verify existing GHCR versions; publication blocked') from None
        if not isinstance(versions, list):
            raise ValueError('Invalid package inventory; publication blocked')
        if any(version in item.get('metadata', {}).get('container', {}).get('tags', []) for item in versions):
            raise ValueError('Version tag already exists; increment the revision instead of overwriting it')
        if len(versions) < 100:
            return
        page += 1


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, OSError) as error:
        # Never output HTTP bodies or authentication headers.
        print(str(error) if isinstance(error, ValueError) else 'Package version verification failed', file=sys.stderr)
        sys.exit(1)
