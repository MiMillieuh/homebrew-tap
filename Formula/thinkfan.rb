class Thinkfan < Formula
  desc "Minimalist fan control program"
  homepage "https://github.com/vmatare/thinkfan"
  url "https://github.com/vmatare/thinkfan/archive/refs/tags/2.0.0.tar.gz"
  sha256 "0fc94eb378dcba8c889e91f41dab3a8d6eebc7324a59a0704cc39aa66551987e"
  license "GPL-3.0-or-later"

  livecheck do
    url "https://github.com/vmatare/thinkfan/tags"
    regex(%r{archive/refs/tags/v?(\d+(?:\.\d+)+)\.t}i)
  end

  depends_on "cmake" => :build
  depends_on "pkgconf" => :build
  depends_on :linux
  depends_on "lm-sensors"
  depends_on "yaml-cpp"

  deny_network_access!

  def install
    system "cmake", "-S", ".", "-B", "build", *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  def caveats
    <<~EOS
      thinkfan needs a configuration file (default: /etc/thinkfan.yaml or
      the legacy /etc/thinkfan.conf) and root privileges to write fan
      control values. An example configuration is installed at:
        #{opt_prefix}/share/doc/thinkfan/thinkfan.yaml
      On ThinkPads, fan control may also need to be enabled in the kernel:
        echo "options thinkpad_acpi fan_control=1" |
          sudo tee /etc/modprobe.d/99-thinkfan.conf
      To run as a system service (starts at boot, runs as root):
        sudo brew services start thinkfan
      See also: man thinkfan(1), man thinkfan.conf(5)
    EOS
  end

  service do
    # `-n` keeps thinkfan in the foreground: brew's generated unit is
    # Type=simple. Root is required for the PID file (/run) and for
    # writing fan control values in sysfs.
    run [opt_sbin/"thinkfan", "-n"]
    keep_alive true
    require_root true
  end

  test do
    assert_predicate sbin/"thinkfan", :executable?
    assert_path_exists man1/"thinkfan.1"
    # thinkfan logs to syslog when stdout is not a tty, so `-h` produces no
    # captured output; assert on its exit status instead.
    shell_output("#{sbin}/thinkfan -h")
  end
end
