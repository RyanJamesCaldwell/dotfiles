import os
from pathlib import Path
import subprocess
import tempfile
import unittest

INSTALL = Path(__file__).resolve().parents[1] / 'install.sh'


class InstallTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name) / 'home'
        self.home.mkdir()

    def shell(self, script, **env):
        return subprocess.run(
            ['bash', '-c', 'source "$1"\n' + script, 'test-install', str(INSTALL)],
            env=dict(os.environ, HOME=str(self.home), PNPM_HOME=str(self.home / 'pnpm'),
                     BASH_ENV='', **env),
            text=True, capture_output=True,
        )

    def test_existing_oh_my_zsh_data_is_preserved(self):
        target = self.home / '.oh-my-zsh'
        marker = target / 'custom/user.zsh'
        marker.parent.mkdir(parents=True)
        marker.write_text('keep')
        result = self.shell('''
git() {
  local dest
  for dest in "$@"; do :; done
  printf fixture > "$dest/oh-my-zsh.sh"
}
ensure_oh_my_zsh
''')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(marker.read_text(), 'keep')

    def test_oh_my_zsh_created_during_clone_is_preserved(self):
        result = self.shell('''
git() {
  local dest
  for dest in "$@"; do :; done
  mkdir -p "$HOME/.oh-my-zsh/custom"
  printf keep > "$HOME/.oh-my-zsh/custom/user.zsh"
  printf fixture > "$dest/oh-my-zsh.sh"
}
ensure_oh_my_zsh
''')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.home / '.oh-my-zsh/custom/user.zsh').read_text(), 'keep')

    def test_failed_apt_update_stops_install(self):
        result = self.shell('''
LINUX_PKG_MANAGER=apt
MINIMAL=1
LINUX_CORE_APT_PACKAGES=(synthetic-package)
apt_missing_packages() { printf '%s\\n' synthetic-package; }
apt_get() {
  if [[ "$1" == update ]]; then return 42; fi
  touch "$HOME/apt-install-ran"
}
rc=0
ensure_apt_packages || rc=$?
exit "$rc"
''')
        self.assertEqual(result.returncode, 42)
        self.assertFalse((self.home / 'apt-install-ran').exists())

    def test_apt_package_detection_uses_a_stable_locale(self):
        result = self.shell('''
apt-cache() {
  if [[ "$LC_ALL" == C ]]; then
    printf '%s\\n' 'available:' '  Candidate: 1.0' 'missing:' '  Candidate: (none)'
  else
    printf '%s\\n' 'available:' '  Candidat: 1.0'
  fi
}
apt_available_packages available missing
''', LC_ALL='', LANGUAGE='fr')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, 'available\n')

    def test_brew_bundle_applies_service_settings(self):
        for name in ('postgresql@14', 'starship', 'pnpm', 'nvm'):
            (self.home / 'brew/Cellar' / name).mkdir(parents=True)
        (self.home / 'Brewfile').write_text('brew "postgresql@14", restart_service: :changed\n')
        (self.home / '.oh-my-zsh').mkdir()
        (self.home / '.oh-my-zsh/oh-my-zsh.sh').write_text('')
        result = self.shell('''
BREWFILE="$HOME/Brewfile"
ensure_command_line_tools() { :; }
ensure_homebrew() { :; }
brew_prefix() { printf '%s\\n' "$HOME/brew"; }
ensure_fzf_shell_bindings() { :; }
brew() { printf '%s\\n' "$*" >> "$HOME/brew-log"; }
install_macos_packages
''')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('bundle install --no-upgrade --file', (self.home / 'brew-log').read_text())

    def test_macos_pnpm_setup_is_run(self):
        result = self.shell('''
OS_FAMILY=darwin
command_exists() { [[ "$1" == pnpm ]]; }
pnpm() { [[ "$1" == setup ]] && touch "$HOME/pnpm-setup-ran"; }
ensure_pnpm_setup
''')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue((self.home / 'pnpm-setup-ran').exists())

    def test_ensure_login_shell_switches_via_sudo_chsh(self):
        result = self.shell('''
OS_FAMILY=linux
SUDO=fake_sudo
USER=alice
command() {
  if [[ "$1" == -v && "$2" == zsh ]]; then printf '/usr/bin/zsh\n'; return 0; fi
  builtin command "$@"
}
command_exists() { [[ "$1" == getent || "$1" == chsh ]]; }
getent() { printf 'alice:x:1000:1000::/home/alice:/bin/bash\n'; }
id() { printf '1000\n'; }
fake_sudo() { printf '%s\n' "$*" > "$HOME/chsh-args"; }
ensure_login_shell
''')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / 'chsh-args').read_text().strip(), 'chsh -s /usr/bin/zsh alice')

    def test_ensure_login_shell_skips_when_already_zsh(self):
        result = self.shell('''
OS_FAMILY=linux
SUDO=fake_sudo
USER=alice
command() {
  if [[ "$1" == -v && "$2" == zsh ]]; then printf '/usr/bin/zsh\n'; return 0; fi
  builtin command "$@"
}
command_exists() { [[ "$1" == getent || "$1" == chsh ]]; }
getent() { printf 'alice:x:1000:1000::/home/alice:/usr/bin/zsh\n'; }
fake_sudo() { touch "$HOME/chsh-ran"; }
ensure_login_shell
''')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((self.home / 'chsh-ran').exists())

    def test_ensure_wsl_windows_nerd_font_skips_when_installed(self):
        fonts = self.home / 'win-fonts'
        fonts.mkdir()
        (fonts / 'JETBRAINSMONONERDFONTMONO-REGULAR.TTF').write_text('')
        result = self.shell(f'''
WSL_DISTRO_NAME=Ubuntu
command_exists() {{ [[ "$1" == wslpath || "$1" == cmd.exe || "$1" == winget.exe ]]; }}
wslpath() {{ printf '%s\\n' "{fonts}"; }}
winget.exe() {{ touch "$HOME/winget-ran"; }}
ensure_wsl_windows_nerd_font
''')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((self.home / 'winget-ran').exists())

    def test_ensure_wsl_windows_nerd_font_installs_when_missing(self):
        fonts = self.home / 'empty-fonts'
        fonts.mkdir()
        result = self.shell(f'''
WSL_DISTRO_NAME=Ubuntu
command_exists() {{ [[ "$1" == wslpath || "$1" == cmd.exe || "$1" == winget.exe ]]; }}
wslpath() {{ printf '%s\\n' "{fonts}"; }}
cmd.exe() {{ printf 'C:\\\\Users\\\\alice\\\\AppData\\\\Local\\r\\n'; }}
winget.exe() {{ printf '%s\\n' "$*" > "$HOME/winget-args"; }}
ensure_wsl_windows_nerd_font
''')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('DEVCOM.JetBrainsMonoNerdFont', (self.home / 'winget-args').read_text())


if __name__ == '__main__':
    unittest.main()
