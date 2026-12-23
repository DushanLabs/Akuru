#!/usr/bin/env python3
"""Opt-in Ubuntu Touch layout discovery. Run in Terminal as the device user."""
import ast
import hashlib
import tempfile
import os
from pathlib import Path
import pwd
import subprocess
import sys

APP = 'akuru.dushandev'
ROOT = Path('/opt/click.ubuntu.com')
SCHEMAS = ('com.lomiri.keyboard.maliit', 'com.canonical.keyboard.maliit')
STOCK = [Path('/usr/share/maliit/plugins/com') / name / 'lib'
         for name in ('ubuntu', 'lomiri')]


FONT_HASH = '9bd93e407a278075be403324063bc94a7e306c44de4df81214e932330c22eecf'


def usable_fonts(schema):
    # Xenial Terminal also reports XDG fonts that confined apps cannot read.
    roots = [Path.home() / '.fonts', Path('/usr/share/fonts'),
             Path('/usr/local/share/fonts'), Path('/custom/usr/share/fonts')]
    if schema == SCHEMAS[0]:
        roots.append(Path.home() / '.local/share/fonts')
    files = subprocess.check_output(['fc-list', '-f', '%{file}\n', ':lang=si'],
                                    universal_newlines=True)
    for name in files.splitlines():
        path = Path(name)
        if path.is_file() and any(root in path.resolve().parents for root in roots):
            yield name


def ensure_font(schema, package):
    found = next(usable_fonts(schema), None)
    if found:
        print('Existing Sinhala font:', found)
        return
    data = (package / 'assets/fonts/Noto.ttf').read_bytes()
    if hashlib.sha256(data).hexdigest() != FONT_HASH:
        raise ValueError('Unexpected bundled font checksum. No font installed')
    directory = Path.home() / ('.fonts' if schema == SCHEMAS[1] else '.local/share/fonts')
    directory.mkdir(parents=True, exist_ok=True)
    dest = directory / 'Akuru-NotoSansSinhala.ttf'
    if dest.is_symlink() or (dest.exists() and (not dest.is_file() or dest.read_bytes() != data)):
        raise ValueError('Existing font path is in use. No file overwritten: ' + str(dest))
    if not dest.exists():
        # Link only a fully written file. Never replace an existing user file.
        with tempfile.NamedTemporaryFile(dir=str(directory)) as tmp:
            tmp.write(data)
            tmp.flush()
            os.link(tmp.name, str(dest))
    subprocess.check_call(['fc-cache', '-f', str(directory)])
    if not next(usable_fonts(schema), None):
        raise ValueError('Font copied but not found by Fontconfig. Check fc-list :lang=si file')
    print('Verified Sinhala font:', dest)


def settings(*args):
    return subprocess.check_output(['gsettings'] + list(args),
                                   universal_newlines=True).strip()


def read(schema, key):
    raw = settings('get', schema, key)
    value = ast.literal_eval(raw[4:] if raw.startswith('@as ') else raw)
    if key in ('active-language', 'previous-language'):
        if isinstance(value, str):
            return value
    elif isinstance(value, list) and all(isinstance(s, str) for s in value):
        return value
    raise ValueError('Unexpected keyboard preference format')


def update(mode, folder):
    schemas = settings('list-schemas').splitlines()
    matches = [s for s in SCHEMAS if s in schemas]
    if len(matches) != 1:
        raise ValueError('Expected exactly one Ubuntu Touch keyboard schema')
    schema = matches[0]
    paths = read(schema, 'plugin-paths')
    # A prepare guess may differ from the link later created by Click.
    # Only replace paths belonging to this app, never third-party layouts.
    shared = ROOT / '.click' / 'users' / '@all' / APP / 'keyboard'
    owned = (str(folder), str(shared))
    if not folder.parent.is_symlink() and not folder.parent.exists():
        if shared.parent.exists() or (str(shared) in paths or
                (schema == SCHEMAS[0] and not folder.parent.parent.exists())):
            folder = shared
    enabled = read(schema, 'enabled-languages')
    active = read(schema, 'active-language')
    registered = str(folder) in paths
    present = (folder / 'si' / 'Keyboard_si.qml').is_file()
    print('Layout available: {}. Registered: {}. Enabled: {}. Active: {}.'
          .format(present, registered, 'si' in enabled, active))
    others = [p for p in paths if p not in owned]
    if mode == 'status':
        print('Schema:', schema)
        print('Sinhala font:', next(usable_fonts(schema), 'missing'))
        print('Expected layout folder:', folder)
        print('Akuru search paths:', [p for p in paths if p in owned])
        if not present:
            print('Check the installed version with: click list | grep akuru')
        elif not registered or 'si' not in enabled:
            print('Run the helper with enable to register and enable Sinhala.')
        return
    if mode == 'remove' and paths == others:
        return
    conflict = any((p / 'si').is_dir() for p in STOCK + [Path(x) for x in others])
    if mode in ('prepare', 'register', 'enable', 'setup'):
        if folder.parent.exists() and folder.parent.resolve().parent != ROOT / APP:
            raise ValueError('Unexpected Click directory. No settings changed')
        if mode != 'prepare' and not present:
            raise ValueError('Cannot find Keyboard_si.qml in {}. Check click list | grep akuru'.format(folder))
        if conflict or (paths == others and ('si' in enabled or active == 'si')):
            raise ValueError('Another Sinhala layout exists. Keeping it unchanged')
        new = others + [str(folder)]
        if registered and len(paths) == len(new):
            new = paths
        if mode in ('enable', 'setup') and not any(lang not in ('si', 'emoji') for lang in enabled):
            raise ValueError('Enable another text keyboard first as a fallback')
        if mode == 'setup':
            ensure_font(schema, folder.parent)
    else:
        new = others
        if not conflict:
            # Keep the directory registered until a normal keyboard is usable.
            remaining = [lang for lang in enabled if lang != 'si']
            fallback = next((lang for lang in remaining if lang != 'emoji'), None)
            if not fallback and ('si' in enabled or active == 'si'):
                raise ValueError('Enable another text keyboard before removing Sinhala')
            if active == 'si':
                settings('set', schema, 'active-language', repr(fallback))
                if read(schema, 'active-language') != fallback:
                    raise ValueError('Switch away from Sinhala first')
            if 'si' in enabled:
                if read(schema, 'enabled-languages') != enabled:
                    raise ValueError('Keyboard languages changed. Please try again')
                settings('set', schema, 'enabled-languages', repr(remaining))
                if read(schema, 'enabled-languages') != remaining:
                    raise ValueError('Untick Sinhala first')
            if read(schema, 'previous-language') == 'si':
                settings('set', schema, 'previous-language', "''")
            if read(schema, 'active-language') == 'si' or 'si' in read(schema, 'enabled-languages'):
                raise ValueError('Sinhala is still in use. Try again')
    if paths != read(schema, 'plugin-paths'):
        raise ValueError('Keyboard settings changed. Please try again')
    if paths != new:
        settings('set', schema, 'plugin-paths', repr(new))
    if read(schema, 'plugin-paths') != new:
        raise ValueError('Could not verify the new search path')
    if mode in ('enable', 'setup'):
        if 'si' not in enabled:
            if read(schema, 'enabled-languages') != enabled:
                raise ValueError('Keyboard languages changed. Please try again')
            settings('set', schema, 'enabled-languages', repr(enabled + ['si']))
        if read(schema, 'enabled-languages') != (enabled if 'si' in enabled else enabled + ['si']):
            raise ValueError('Could not verify Sinhala. Check Keyboard layouts manually')
        if mode == 'setup':
            if read(schema, 'active-language') != 'si':
                settings('set', schema, 'active-language', 'si')
            if read(schema, 'active-language') != 'si':
                raise ValueError('Sinhala enabled. Hold the globe and select Si')
            print('Sinhala enabled and active. Reopen Notes and your browser.')
        else:
            print('Sinhala enabled. Hold the globe in a text field to choose Si.')
    print('Reopen System Settings > Language & Text > Keyboard layouts.')


if __name__ == '__main__':
    if len(sys.argv) != 2 or sys.argv[1] not in ('prepare', 'register', 'enable', 'setup', 'remove', 'status'):
        sys.exit('Usage: python3 akuru-keyboard.py setup|prepare|register|enable|status|remove')
    if os.geteuid() == 0:
        sys.exit('Run in the tablet Terminal without sudo')
    user = pwd.getpwuid(os.getuid()).pw_name
    try:
        update(sys.argv[1], ROOT / '.click' / 'users' / user / APP / 'keyboard')
    except (ValueError, SyntaxError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
