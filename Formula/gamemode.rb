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
  end

  service do
    run [opt_bin/"gamemoded"]
    keep_alive true
  end

  def caveats
    <<~EOS
      gamemoded talks to your systemd user session, so it must run as your user,
      and it needs privileges Homebrew cannot grant. Create the gamemode group
      and add yourself to it:
        sudo groupadd -f gamemode
        sudo usermod -aG gamemode "$USER"
      The sysusers snippet Homebrew installed for you is at
        #{opt_prefix}/lib/sysusers.d/gamemode.conf
      Copy it to /etc/sysusers.d/ instead if you prefer systemd to create the group.
      Start the daemon as a user service:
        brew services start gamemode
      For the privileged parts (renicing, sysfs writes) to work, install the
      polkit action and PAM limits yourself:
        sudo cp #{opt_prefix}/share/polkit-1/actions/com.feralinteractive.GameMode.policy /usr/share/polkit-1/actions/
        sudo cp #{opt_prefix}/share/gamemode/example/gamemode.ini /etc/gamemode.ini
      then add a PAM limits file under /etc/security/limits.d/ as described in
      the GameMode README, and log out and back in.
    EOS
  end

  test do
    assert_match "gamemode", shell_output("#{bin}/gamemoderun --version 2>&1")
  end
end
