"""Identify the single signed export shared by GitHub artifacts and App Store Connect."""
import hashlib
import os
import plistlib
import re
import zipfile
from pathlib import Path


def verify(folder, options, preview, bundle_id, version, build):
    if preview not in ('true', 'false'):
        raise ValueError('Missing distribution mode')
    internal = preview == 'true'
    if (options.get('method') != 'app-store-connect'
            or options.get('testFlightInternalTestingOnly', False) is not internal):
        raise ValueError('ExportOptions does not match the requested distribution mode')

    ipas = list(folder.glob('*.ipa'))
    if len(ipas) != 1:
        raise ValueError(f'Expected one IPA, got {len(ipas)}')
    ipa = ipas[0]
    with zipfile.ZipFile(ipa) as archive:
        plists = [name for name in archive.namelist()
                  if re.fullmatch(r'Payload/[^/]+\.app/Info\.plist', name)]
        if len(plists) != 1:
            raise ValueError('Expected one application in the IPA')
        info = plistlib.loads(archive.read(plists[0]))
        for key, value in [('CFBundleIdentifier', bundle_id),
                           ('CFBundleShortVersionString', version),
                           ('CFBundleVersion', build)]:
            if info.get(key) != value:
                raise ValueError(f'Unexpected {key} in exported IPA')

    digest = hashlib.sha256()
    with ipa.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            digest.update(block)
    return ipa, digest.hexdigest()


if __name__ == '__main__':
    env = os.environ
    temp = Path(env['RUNNER_TEMP'])
    path, sha = verify(temp / 'export', plistlib.loads((temp / 'ExportOptions.plist').read_bytes()),
                       env['PREVIEW'], env['BUNDLE_ID'], env['VER'], env['BLD'])
    mode = 'internal-only' if env['PREVIEW'] == 'true' else 'testflight-appstore'
    with open(env['GITHUB_OUTPUT'], 'a', encoding='utf-8') as out:
        print(f'path={path}', file=out)
        print(f'sha256={sha}', file=out)
        print(f"name=CraneExam-v{env['VER']}-{env['BLD']}-{mode}-ipa", file=out)
