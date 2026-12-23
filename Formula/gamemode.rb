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

    inreplace bin/"gamemoderun", "libgamemodeauto.so.0", lib/"libgamemodeauto.so.0"

    (bin/"gamemode-setup").write <<~SH
      #!/bin/sh
      set -e
      if [ "$(id -u)" -ne 0 ]; then
        echo "Run this with sudo: sudo #{bin}/gamemode-setup" >&2
        exit 1
      fi
      prefix="$(cd "$(dirname "$0")/.." && pwd)"
      install -Dm644 "$prefix/share/polkit-1/actions/com.feralinteractive.GameMode.policy" \\
        /usr/share/polkit-1/actions/com.feralinteractive.GameMode.policy
      groupadd -f gamemode
      usermod -aG gamemode "${SUDO_USER:-$USER}"
      echo "Done. Log out and back in, then: brew services restart gamemode"
    SH
    chmod 0755, bin/"gamemode-setup"
  end

  service do
    run [opt_bin/"gamemoded"]
    keep_alive true
  end

  def caveats
    <<~EOS
      Start the daemon as a user service:
        brew services start gamemode
      To enable the privileged optimisations (CPU governor, renice, core
      parking, GPU clocking) run once, then log out and back in:
        sudo #{opt_bin}/gamemode-setup
      An example config you can copy to ~/.config/gamemode.ini:
        #{opt_prefix}/share/gamemode/example/gamemode.ini
    EOS
  end

  test do
    assert_match "gamemode", shell_output("#{bin}/gamemoderun --version 2>&1")
    assert_predicate bin/"gamemode-setup", :executable?
  end
end
