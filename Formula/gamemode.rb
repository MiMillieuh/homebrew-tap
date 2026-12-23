class Gamemode < Formula
  desc "Optimise Linux system performance on demand"
  homepage "https://github.com/FeralInteractive/gamemode"
  url "https://github.com/FeralInteractive/gamemode/releases/download/1.8.2/gamemode-1.8.2.tar.xz"
  sha256 "98cd1bcf6101c92fe87f974c7776af23c7e18f29ce6ecfe572b1c39dcde5c181"
  license "BSD-3-Clause"

  depends_on "meson" => :build
  depends_on "ninja" => :build
  depends_on "pkgconf" => :build
  depends_on "dbus"
  depends_on "inih"
  depends_on :linux
  depends_on "polkit"
  depends_on "systemd"

  deny_network_access!

  def install
    system "meson", "setup", "build", *std_meson_args,
           "-Dwith-sd-bus-provider=systemd",
           "-Dwith-util=true",
           "-Dwith-examples=false",
           "-Dwith-pam-renicing=false",
           "-Dwith-systemd-group-dir=#{lib}/sysusers.d",
           "-Dwith-systemd-user-unit-dir=#{lib}/systemd/user"
    system "meson", "compile", "-C", "build", "--verbose"
    system "meson", "install", "-C", "build"

    pkgshare.install "example/gamemode.ini"

    inreplace bin/"gamemoderun", "libgamemodeauto.so.0", lib/"libgamemodeauto.so.0"

    (bin/"gamemode-setup").write <<~SH
      #!/bin/sh
      set -e
      if [ "$(id -u)" -ne 0 ]; then
        echo "Run this with sudo: sudo #{bin}/gamemode-setup" >&2
        exit 1
      fi
      user="${SUDO_USER:-$USER}"
      prefix="$(cd "$(dirname "$0")/.." && pwd)"
      action="com.feralinteractive.GameMode.policy"
      if [ ! -e "/usr/share/polkit-1/actions/$action" ]; then
        install -Dm644 "$prefix/share/polkit-1/actions/$action" "/etc/polkit-1/actions/$action"
      fi
      rules="gamemode.rules"
      if [ ! -e "/usr/share/polkit-1/rules.d/$rules" ]; then
        install -Dm644 "$prefix/share/polkit-1/rules.d/$rules" "/etc/polkit-1/rules.d/$rules"
      fi
      groupadd -f gamemode
      usermod -aG gamemode "$user"
      home="$(getent passwd "$user" | cut -d: -f6)"
      install -Dm644 -o "$user" -g "$user" \\
        "$prefix/share/gamemode/gamemode.ini" "$home/.config/gamemode.ini"
      systemctl restart polkit 2>/dev/null || systemctl restart polkitd 2>/dev/null || true
      uid="$(id -u "$user")"
      brew_restart="#{HOMEBREW_PREFIX}/bin/brew services restart gamemode"
      restart_failed=""
      if command -v runuser >/dev/null 2>&1; then
        runuser -u "$user" -- env -u SUDO_USER \\
          XDG_RUNTIME_DIR="/run/user/$uid" \\
          DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \\
          $brew_restart || restart_failed=1
      else
        su -s /bin/sh "$user" -c "env -u SUDO_USER XDG_RUNTIME_DIR=/run/user/$uid DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$uid/bus $brew_restart" || restart_failed=1
      fi
      if [ -n "$restart_failed" ]; then
        echo "Could not restart the service now (no user session bus?). After logging back in, run: brew services restart gamemode"
      else
        echo "Done. Log out and back in so the gamemode group takes effect, then run: brew services restart gamemode"
      fi
    SH
    chmod 0755, bin/"gamemode-setup"
  end

  def caveats
    <<~EOS
      To enable the privileged optimisations, run once with sudo:
        sudo #{opt_bin}/gamemode-setup
    EOS
  end

  service do
    run [opt_bin/"gamemoded"]
    keep_alive true
  end

  test do
    assert_match "gamemode", shell_output("#{bin}/gamemoderun --version 2>&1")
    assert_predicate bin/"gamemode-setup", :executable?
  end
end
